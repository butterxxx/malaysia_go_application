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
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw StateError('Please login first.');
    }

    return user;
  }

  // IMPORTANT:
  // The trip owner is stored in trips.user_id.
  // Do NOT insert the owner into trip_members.
  Future<Map<String, dynamic>>
  getOrCreateInviteCode(
      String tripId,
      ) async {
    final user = _user;

    final existing = await supabase
        .from('trip_invites')
        .select()
        .eq('trip_id', tripId)
        .eq('status', 'active')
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
        final inserted = await supabase
            .from('trip_invites')
            .insert({
          'trip_id': tripId,
          'inviter_user_id': user.id,
          'invite_code': _generateCode(),
          'status': 'active',
          'expires_at': DateTime.now()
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

  Future<String> joinByInviteCode(
      String rawCode,
      ) async {
    _user;

    final String code =
    rawCode.trim().toUpperCase();

    if (code.isEmpty) {
      throw StateError(
        'Please enter an invite code.',
      );
    }

    final result = await supabase.rpc(
      'accept_trip_invite',
      params: {
        'p_code': code,
      },
    );

    return result?.toString() ?? '';
  }

  Future<List<TripInviteFriend>>
  loadFriendsForTrip(
      String tripId,
      ) async {
    _user;

    final rows = await supabase.rpc(
      'get_trip_friend_invites',
      params: {
        'p_trip_id': tripId,
      },
    );

    final raw =
    rows is List ? rows : const [];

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
    _user;

    await supabase.rpc(
      'invite_friend_to_trip',
      params: {
        'p_trip_id': tripId,
        'p_friend_user_id': friendUserId,
        'p_role': role,
      },
    );
  }

  Future<void> inviteFriends({
    required String tripId,
    required Iterable<String>
    friendUserIds,
    String role = 'editor',
  }) async {
    for (final userId in friendUserIds) {
      await inviteFriend(
        tripId: tripId,
        friendUserId: userId,
        role: role,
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
    rows is List ? rows : const [];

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
    _user;

    final result = await supabase.rpc(
      'respond_to_trip_friend_invite',
      params: {
        'p_invite_id': inviteId,
        'p_accept': accept,
      },
    );

    return result?.toString() ?? '';
  }

  String _generateCode() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    final random = Random.secure();

    return List.generate(
      6,
          (_) => chars[
      random.nextInt(
        chars.length,
      )],
    ).join();
  }
}
