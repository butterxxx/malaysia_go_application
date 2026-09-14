import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

class TripInviteFriend {
  final String userId;
  final String displayName;
  final String username;
  final String avatarUrl;
  final String status;
  final String role;

  const TripInviteFriend({
    required this.userId,
    required this.displayName,
    required this.username,
    required this.avatarUrl,
    required this.status,
    required this.role,
  });

  bool get isJoined => status == 'joined';
  bool get isPending => status == 'pending';

  factory TripInviteFriend.fromMap(
      Map<String, dynamic> map,
      ) {
    return TripInviteFriend(
      userId:
      map['friend_user_id']?.toString() ?? '',
      displayName:
      map['display_name']?.toString() ?? 'Friend',
      username:
      map['username']?.toString() ?? '',
      avatarUrl:
      map['avatar_url']?.toString() ?? '',
      status:
      map['relation_status']?.toString() ?? 'none',
      role:
      map['invite_role']?.toString() ?? 'editor',
    );
  }
}

class PendingTripFriendInvite {
  final String inviteId;
  final String tripId;
  final String tripName;
  final String destinationCity;
  final String inviterName;
  final String role;

  const PendingTripFriendInvite({
    required this.inviteId,
    required this.tripId,
    required this.tripName,
    required this.destinationCity,
    required this.inviterName,
    required this.role,
  });

  factory PendingTripFriendInvite.fromMap(
      Map<String, dynamic> map,
      ) {
    return PendingTripFriendInvite(
      inviteId:
      map['invite_id']?.toString() ?? '',
      tripId:
      map['trip_id']?.toString() ?? '',
      tripName:
      map['trip_name']?.toString() ?? 'Trip',
      destinationCity:
      map['destination_city']?.toString() ?? '',
      inviterName:
      map['inviter_name']?.toString() ?? 'Friend',
      role:
      map['role']?.toString() ?? 'editor',
    );
  }
}

class TripCollaborationService {
  TripCollaborationService({
    SupabaseClient? client,
  }) : supabase =
      client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  User get _user {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw StateError(
        'Please login first.',
      );
    }

    return user;
  }

  // =========================================================
  // NOTIFICATION HELPERS
  // =========================================================

  Future<String> _getUserDisplayName(
      String userId,
      ) async {
    final profile =
    await supabase
        .from('profiles')
        .select(
      'full_name',
    )
        .eq(
      'id',
      userId,
    )
        .maybeSingle();

    final name =
    profile?['full_name']
        ?.toString()
        .trim();

    if (name == null ||
        name.isEmpty) {
      return 'A tourist';
    }

    return name;
  }

  String _tripDisplayNameFromMap(
      Map<String, dynamic> trip,
      ) {
    final values = [
      trip['trip_name'],
      trip['name'],
      trip['title'],
    ];

    for (final value in values) {
      final text =
      value?.toString().trim();

      if (text != null &&
          text.isNotEmpty) {
        return text;
      }
    }

    return 'the shared trip';
  }

  Future<Map<String, dynamic>?>
  _getTrip(
      String tripId,
      ) async {
    final row =
    await supabase
        .from('trips')
        .select()
        .eq(
      'id',
      tripId,
    )
        .maybeSingle();

    if (row == null) {
      return null;
    }

    return Map<String, dynamic>.from(
      row,
    );
  }

  Future<void> _createNotification({
    required String recipientUserId,
    required String actorUserId,
    required String notificationType,
    required String title,
    required String message,
    required String referenceId,
  }) async {
    if (recipientUserId ==
        actorUserId) {
      return;
    }

    try {
      await supabase
          .from('notifications')
          .insert({
        'recipient_user_id':
        recipientUserId,
        'actor_user_id':
        actorUserId,
        'notification_type':
        notificationType,
        'title':
        title,
        'message':
        message,
        'reference_id':
        referenceId,
        'is_read':
        false,
      });
    } on PostgrestException catch (e) {
      // 23505 = unique violation.
      //
      // post_like / trip_joined use partial unique indexes.
      // If an accidental repeated request reaches this point,
      // do not break the already successful trip action.
      if (e.code != '23505') {
        rethrow;
      }
    }
  }

  // IMPORTANT:
  // The trip owner is stored in trips.user_id.
  // Do NOT insert the owner into trip_members.
  Future<Map<String, dynamic>>
  getOrCreateInviteCode(
      String tripId,
      ) async {
    final user =
        _user;

    final existing =
    await supabase
        .from('trip_invites')
        .select()
        .eq(
      'trip_id',
      tripId,
    )
        .eq(
      'status',
      'active',
    )
        .gt(
      'expires_at',
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    )
        .order(
      'created_at',
      ascending: false,
    )
        .limit(1);

    if (existing.isNotEmpty) {
      return Map<String, dynamic>.from(
        existing.first,
      );
    }

    for (int attempt = 0;
    attempt < 5;
    attempt++) {
      try {
        final inserted =
        await supabase
            .from('trip_invites')
            .insert({
          'trip_id':
          tripId,
          'inviter_user_id':
          user.id,
          'invite_code':
          _generateCode(),
          'status':
          'active',
          'expires_at':
          DateTime.now()
              .toUtc()
              .add(
            const Duration(
              days: 14,
            ),
          )
              .toIso8601String(),
        })
            .select()
            .single();

        return Map<String, dynamic>.from(
          inserted,
        );
      } on PostgrestException catch (e) {
        if (e.code != '23505' ||
            attempt == 4) {
          rethrow;
        }
      }
    }

    throw StateError(
      'Unable to create invite code.',
    );
  }

  // =========================================================
  // JOIN BY INVITE CODE
  //
  // Flutter-side validation only:
  // 1. Validate code.
  // 2. Find active, non-expired invite.
  // 3. Prevent trip owner from joining own trip.
  // 4. Prevent an existing member from joining again.
  // 5. Only then call the existing Supabase RPC.
  //
  // This means the same validation automatically applies to:
  // - manually entered invite code
  // - camera QR scan
  // - QR scan from gallery
  // =========================================================

  Future<String> joinByInviteCode(
      String rawCode,
      ) async {
    final user =
        _user;

    final String code =
    rawCode
        .trim()
        .toUpperCase();

    if (code.isEmpty) {
      throw StateError(
        'Please enter an invite code.',
      );
    }

    // ---------------------------------------------------------
    // 1. FIND ACTIVE / NON-EXPIRED INVITE
    // ---------------------------------------------------------

    final invite =
    await supabase
        .from('trip_invites')
        .select(
      'trip_id, invite_code, status, expires_at',
    )
        .eq(
      'invite_code',
      code,
    )
        .eq(
      'status',
      'active',
    )
        .gt(
      'expires_at',
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    )
        .order(
      'created_at',
      ascending: false,
    )
        .limit(1)
        .maybeSingle();

    if (invite == null) {
      throw StateError(
        'This invite code is invalid or has expired.',
      );
    }

    final String tripId =
        invite['trip_id']
            ?.toString() ??
            '';

    if (tripId.isEmpty) {
      throw StateError(
        'Trip not found.',
      );
    }

    // ---------------------------------------------------------
    // 2. GET TRIP / CHECK OWNER
    // ---------------------------------------------------------

    final trip =
    await _getTrip(
      tripId,
    );

    if (trip == null) {
      throw StateError(
        'Trip not found.',
      );
    }

    final String ownerId =
        trip['user_id']
            ?.toString() ??
            '';

    if (ownerId.isEmpty) {
      throw StateError(
        'Trip owner not found.',
      );
    }

    if (ownerId == user.id) {
      throw StateError(
        'You are already the owner of this trip.',
      );
    }

    // ---------------------------------------------------------
    // 3. PREVENT AN EXISTING MEMBER FROM JOINING AGAIN
    // ---------------------------------------------------------

    final existingMember =
    await supabase
        .from('trip_members')
        .select(
      'trip_id, user_id',
    )
        .eq(
      'trip_id',
      tripId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .maybeSingle();

    if (existingMember != null) {
      throw StateError(
        'You have already joined this trip.',
      );
    }

    // ---------------------------------------------------------
    // 4. CALL EXISTING RPC
    //
    // This same method is used by:
    // - manually entered Trip Code
    // - camera QR
    // - QR image from Gallery
    // ---------------------------------------------------------

    final result =
    await supabase.rpc(
      'accept_trip_invite',
      params: {
        'p_code':
        code,
      },
    );

    // ---------------------------------------------------------
    // 5. NOTIFY TRIP OWNER
    // ---------------------------------------------------------

    final memberName =
    await _getUserDisplayName(
      user.id,
    );

    final tripName =
    _tripDisplayNameFromMap(
      trip,
    );

    await _createNotification(
      recipientUserId:
      ownerId,

      actorUserId:
      user.id,

      notificationType:
      'trip_joined',

      title:
      'New Trip Collaborator',

      message:
      '$memberName joined $tripName.',

      referenceId:
      tripId,
    );

    return result?.toString() ?? '';
  }

  Future<List<TripInviteFriend>>
  loadFriendsForTrip(
      String tripId,
      ) async {
    _user;

    final rows =
    await supabase.rpc(
      'get_trip_friend_invites',
      params: {
        'p_trip_id':
        tripId,
      },
    );

    final raw =
    rows is List
        ? rows
        : const [];

    return raw
        .whereType<Map>()
        .map(
          (row) =>
          TripInviteFriend.fromMap(
            Map<String, dynamic>.from(
              row,
            ),
          ),
    )
        .toList();
  }

  Future<void> inviteFriend({
    required String tripId,
    required String friendUserId,
    String role = 'editor',
  }) async {
    final user =
        _user;

    if (friendUserId ==
        user.id) {
      throw StateError(
        'You cannot invite yourself to your own trip.',
      );
    }

    // Existing RPC creates the pending invitation.
    await supabase.rpc(
      'invite_friend_to_trip',
      params: {
        'p_trip_id':
        tripId,
        'p_friend_user_id':
        friendUserId,
        'p_role':
        role,
      },
    );

    // ---------------------------------------------------------
    // NOTIFY INVITED FRIEND
    // ---------------------------------------------------------

    final ownerName =
    await _getUserDisplayName(
      user.id,
    );

    final trip =
    await _getTrip(
      tripId,
    );

    final tripName =
    trip == null
        ? 'the shared trip'
        : _tripDisplayNameFromMap(
      trip,
    );

    await _createNotification(
      recipientUserId:
      friendUserId,

      actorUserId:
      user.id,

      notificationType:
      'trip_invite',

      title:
      'Trip Invitation',

      message:
      '$ownerName invited you to collaborate on $tripName.',

      referenceId:
      tripId,
    );
  }

  Future<void> inviteFriends({
    required String tripId,
    required Iterable<String>
    friendUserIds,
    String role = 'editor',
  }) async {
    for (final userId
    in friendUserIds) {
      await inviteFriend(
        tripId:
        tripId,
        friendUserId:
        userId,
        role:
        role,
      );
    }
  }

  Future<List<PendingTripFriendInvite>>
  loadMyPendingInvites() async {
    _user;

    final rows =
    await supabase.rpc(
      'get_my_trip_invites',
    );

    final raw =
    rows is List
        ? rows
        : const [];

    return raw
        .whereType<Map>()
        .map(
          (row) =>
          PendingTripFriendInvite
              .fromMap(
            Map<String, dynamic>.from(
              row,
            ),
          ),
    )
        .toList();
  }

  Future<String> respondToInvite({
    required String inviteId,
    required bool accept,
  }) async {
    final user =
        _user;

    // We only need trip details when the invitation is accepted.
    PendingTripFriendInvite?
    pendingInvite;

    if (accept) {
      final pendingInvites =
      await loadMyPendingInvites();

      for (final item
      in pendingInvites) {
        if (item.inviteId ==
            inviteId) {
          pendingInvite =
              item;
          break;
        }
      }
    }

    final result =
    await supabase.rpc(
      'respond_to_trip_friend_invite',
      params: {
        'p_invite_id':
        inviteId,
        'p_accept':
        accept,
      },
    );

    // Decline does not create a notification.
    if (!accept ||
        pendingInvite == null) {
      return result?.toString() ?? '';
    }

    // ---------------------------------------------------------
    // INVITEE ACCEPTED -> NOTIFY TRIP OWNER
    // ---------------------------------------------------------

    final trip =
    await _getTrip(
      pendingInvite.tripId,
    );

    if (trip != null) {
      final ownerId =
          trip['user_id']
              ?.toString() ??
              '';

      if (ownerId.isNotEmpty &&
          ownerId != user.id) {
        final memberName =
        await _getUserDisplayName(
          user.id,
        );

        final tripName =
        pendingInvite.tripName
            .trim()
            .isNotEmpty
            ? pendingInvite.tripName
            : _tripDisplayNameFromMap(
          trip,
        );

        await _createNotification(
          recipientUserId:
          ownerId,

          actorUserId:
          user.id,

          notificationType:
          'trip_joined',

          title:
          'New Trip Collaborator',

          message:
          '$memberName accepted your invitation and joined $tripName.',

          referenceId:
          pendingInvite.tripId,
        );
      }
    }

    return result?.toString() ?? '';
  }

  String _generateCode() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    final random =
    Random.secure();

    return List.generate(
      6,
          (_) => chars[
      random.nextInt(
        chars.length,
      )],
    ).join();
  }
}
