import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/friends_model.dart';
import '../services/preference_service.dart';

class FriendsController {
  final SupabaseClient supabase =
      Supabase.instance.client;

  String? get currentUserId =>
      supabase.auth.currentUser?.id;

  // =========================================================
  // CURRENT USER
  // =========================================================

  String _requireUserId() {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    return user.id;
  }

  // =========================================================
  // NOTIFICATION HELPER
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

  Future<void> _createNotification({
    required String recipientUserId,
    required String actorUserId,
    required String notificationType,
    required String title,
    required String message,
    String? referenceId,
  }) async {
    if (recipientUserId ==
        actorUserId) {
      return;
    }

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
  }

  // =========================================================
  // GET MY FRIENDS
  // =========================================================

  Future<List<FriendUser>> getMyFriends() async {
    final userId =
    _requireUserId();

    final rows1 = await supabase
        .from('friendships')
        .select('''
          user_id_2,
          profile_2:profiles!friendship_user_id_2_fkey(
            id,
            full_name,
            avatar_url
          )
        ''')
        .eq(
      'user_id_1',
      userId,
    );

    final rows2 = await supabase
        .from('friendships')
        .select('''
          user_id_1,
          profile_1:profiles!friendship_user_id_1_fkey(
            id,
            full_name,
            avatar_url
          )
        ''')
        .eq(
      'user_id_2',
      userId,
    );

    final List<FriendUser> friends = [];

    for (final raw in rows1) {
      final row =
      Map<String, dynamic>.from(raw);

      final profile =
      row['profile_2'];

      if (profile is Map) {
        friends.add(
          FriendUser.fromJson(
            Map<String, dynamic>.from(
              profile,
            ),
          ),
        );
      }
    }

    for (final raw in rows2) {
      final row =
      Map<String, dynamic>.from(raw);

      final profile =
      row['profile_1'];

      if (profile is Map) {
        friends.add(
          FriendUser.fromJson(
            Map<String, dynamic>.from(
              profile,
            ),
          ),
        );
      }
    }

    friends.sort(
          (a, b) => a.fullName
          .toLowerCase()
          .compareTo(
        b.fullName.toLowerCase(),
      ),
    );

    return friends;
  }

  // =========================================================
  // GET RECEIVED FRIEND REQUESTS
  // =========================================================

  Future<List<FriendRequest>>
  getReceivedFriendRequests() async {
    final userId =
    _requireUserId();

    final response = await supabase
        .from('friend_requests')
        .select('''
          id,
          sender_id,
          receiver_id,
          status,
          created_at,
          responded_at,
          sender_profile:profiles!friend_request_sender_id_fkey(
            id,
            full_name,
            avatar_url
          )
        ''')
        .eq(
      'receiver_id',
      userId,
    )
        .eq(
      'status',
      'pending',
    )
        .order(
      'created_at',
      ascending: false,
    );

    return (response as List)
        .map(
          (item) =>
          FriendRequest.fromJson(
            Map<String, dynamic>.from(
              item,
            ),
          ),
    )
        .toList();
  }

  // =========================================================
  // ACCEPT FRIEND REQUEST
  // =========================================================

  Future<void> acceptFriendRequest({
    required String requestId,
    required String senderId,
  }) async {
    final currentUserId =
    _requireUserId();

    final alreadyFriend =
    await isFriend(
      senderId,
    );

    if (!alreadyFriend) {
      await supabase
          .from('friendships')
          .insert({
        'user_id_1': senderId,
        'user_id_2': currentUserId,
      });
    }

    await supabase
        .from('friend_requests')
        .update({
      'status': 'accepted',
      'responded_at':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    })
        .eq(
      'id',
      requestId,
    )
        .eq(
      'receiver_id',
      currentUserId,
    );

    final accepterName =
    await _getUserDisplayName(
      currentUserId,
    );

    await _createNotification(
      recipientUserId:
      senderId,
      actorUserId:
      currentUserId,
      notificationType:
      'friend_accepted',
      title:
      'Friend Request Accepted',
      message:
      '$accepterName accepted your friend request.',
      referenceId:
      requestId,
    );
  }

  // =========================================================
  // REJECT FRIEND REQUEST
  // =========================================================

  Future<void> rejectFriendRequest({
    required String requestId,
  }) async {
    final currentUserId =
    _requireUserId();

    await supabase
        .from('friend_requests')
        .update({
      'status': 'rejected',
      'responded_at':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    })
        .eq(
      'id',
      requestId,
    )
        .eq(
      'receiver_id',
      currentUserId,
    );
  }

  // =========================================================
  // SEARCH TOURISTS
  // =========================================================

  Future<List<FriendUser>> searchTourists(
      String keyword,
      ) async {
    final currentUserId =
    _requireUserId();

    if (keyword.trim().isEmpty) {
      return [];
    }

    final response = await supabase
        .from('profiles')
        .select('''
          id,
          full_name,
          avatar_url
        ''')
        .neq(
      'id',
      currentUserId,
    )
        .eq(
      'is_active',
      true,
    )
        .ilike(
      'full_name',
      '%${keyword.trim()}%',
    )
        .order(
      'full_name',
    );

    return (response as List)
        .map(
          (item) =>
          FriendUser.fromJson(
            Map<String, dynamic>.from(
              item,
            ),
          ),
    )
        .toList();
  }

  // =========================================================
  // RECOMMENDED TOURISTS
  //
  // IMPORTANT:
  // - PreferenceService.dart is NOT modified.
  // - Current user's preference comes directly from
  //   PreferenceService.getCurrentUserPreference().
  // - For other tourists, this controller only checks whether
  //   their existing Event/NFC history contains categories that
  //   match the CURRENT user's ranked categories.
  // - PreferenceService's public normalisation methods are reused.
  // =========================================================

  Future<List<FriendUser>> getRecommendedTourists({
    int limit = 5,
  }) async {
    final currentUserId =
    _requireUserId();

    // ---------------------------------------------------------
    // 1. CURRENT USER PREFERENCE
    // ---------------------------------------------------------

    final UserPreferenceProfile myProfile =
    await PreferenceService
        .getCurrentUserPreference();

    if (!myProfile.hasHistory) {
      return [];
    }

    final List<String> myCategories =
        myProfile.rankedCategories;

    final double totalMyScore =
    myProfile.scores.values.fold(
      0.0,
          (sum, value) => sum + value,
    );

    // ---------------------------------------------------------
    // 2. EXCLUDE SELF / FRIENDS / PENDING REQUESTS
    // ---------------------------------------------------------

    final Set<String> excludedIds = {
      currentUserId,
    };

    final friends1 = await supabase
        .from('friendships')
        .select('user_id_2')
        .eq(
      'user_id_1',
      currentUserId,
    );

    for (final raw in friends1) {
      final id =
      raw['user_id_2']?.toString();

      if (id != null && id.isNotEmpty) {
        excludedIds.add(id);
      }
    }

    final friends2 = await supabase
        .from('friendships')
        .select('user_id_1')
        .eq(
      'user_id_2',
      currentUserId,
    );

    for (final raw in friends2) {
      final id =
      raw['user_id_1']?.toString();

      if (id != null && id.isNotEmpty) {
        excludedIds.add(id);
      }
    }

    final sentRequests = await supabase
        .from('friend_requests')
        .select('receiver_id')
        .eq(
      'sender_id',
      currentUserId,
    )
        .eq(
      'status',
      'pending',
    );

    for (final raw in sentRequests) {
      final id =
      raw['receiver_id']?.toString();

      if (id != null && id.isNotEmpty) {
        excludedIds.add(id);
      }
    }

    final receivedRequests = await supabase
        .from('friend_requests')
        .select('sender_id')
        .eq(
      'receiver_id',
      currentUserId,
    )
        .eq(
      'status',
      'pending',
    );

    for (final raw in receivedRequests) {
      final id =
      raw['sender_id']?.toString();

      if (id != null && id.isNotEmpty) {
        excludedIds.add(id);
      }
    }

    // ---------------------------------------------------------
    // 3. GET ACTIVE TOURISTS
    // ---------------------------------------------------------

    final profileRows = await supabase
        .from('profiles')
        .select('''
          id,
          full_name,
          avatar_url
        ''')
        .eq(
      'is_active',
      true,
    )
        .limit(100);

    final List<Map<String, dynamic>>
    candidates = [];

    for (final raw in profileRows) {
      final row =
      Map<String, dynamic>.from(raw);

      final id =
      row['id']?.toString();

      if (id == null ||
          id.isEmpty ||
          excludedIds.contains(id)) {
        continue;
      }

      candidates.add(row);
    }

    if (candidates.isEmpty) {
      return [];
    }

    final List<String> candidateIds =
    candidates
        .map(
          (row) =>
          row['id'].toString(),
    )
        .toList();

    // ---------------------------------------------------------
    // 4. BUILD EACH TOURIST'S CATEGORY SET
    //
    // We are not changing PreferenceService.
    // We only reuse its public normalisation methods.
    // ---------------------------------------------------------

    final Map<String, Set<String>>
    touristCategories = {
      for (final id in candidateIds)
        id: <String>{},
    };

    // ------------------ EVENT HISTORY ------------------------

    final eventRows = await supabase
        .from('event_attendance')
        .select('''
          user_id,
          events (
            category
          )
        ''')
        .inFilter(
      'user_id',
      candidateIds,
    )
        .eq(
      'status',
      'successful',
    );

    for (final raw in eventRows) {
      final row =
      Map<String, dynamic>.from(raw);

      final userId =
      row['user_id']?.toString();

      final rawEvent =
      row['events'];

      if (userId == null ||
          rawEvent is! Map ||
          !touristCategories.containsKey(
            userId,
          )) {
        continue;
      }

      final event =
      Map<String, dynamic>.from(
        rawEvent,
      );

      final rawCategory =
      event['category']
          ?.toString()
          .trim();

      if (rawCategory == null ||
          rawCategory.isEmpty) {
        continue;
      }

      final category =
      PreferenceService
          .normalizeEventCategory(
        rawCategory,
      );

      touristCategories[userId]!
          .add(category);
    }

    // ------------------- NFC HISTORY -------------------------

    final progressRows = await supabase
        .from('user_nfc_progress')
        .select('''
          user_id,
          nfc_checkpoints (
            place_id
          )
        ''')
        .inFilter(
      'user_id',
      candidateIds,
    )
        .eq(
      'completed',
      true,
    );

    final Set<String> placeIds = {};

    final List<Map<String, dynamic>>
    validProgressRows = [];

    for (final raw in progressRows) {
      final row =
      Map<String, dynamic>.from(raw);

      validProgressRows.add(row);

      final checkpoint =
      row['nfc_checkpoints'];

      if (checkpoint is! Map) {
        continue;
      }

      final placeId =
      checkpoint['place_id']
          ?.toString();

      if (placeId != null &&
          placeId.isNotEmpty) {
        placeIds.add(placeId);
      }
    }

    final Map<String, String> placeTypes =
    {};

    if (placeIds.isNotEmpty) {
      final placeRows = await supabase
          .from('places')
          .select(
        'id, place_type',
      )
          .inFilter(
        'id',
        placeIds.toList(),
      );

      for (final raw in placeRows) {
        final row =
        Map<String, dynamic>.from(raw);

        final id =
        row['id']?.toString();

        final type =
        row['place_type']
            ?.toString()
            .trim();

        if (id != null &&
            type != null &&
            type.isNotEmpty) {
          placeTypes[id] = type;
        }
      }
    }

    for (final row in validProgressRows) {
      final userId =
      row['user_id']?.toString();

      if (userId == null ||
          !touristCategories.containsKey(
            userId,
          )) {
        continue;
      }

      final checkpoint =
      row['nfc_checkpoints'];

      // Same fallback concept used by PreferenceService.
      String category = 'Heritage';

      if (checkpoint is Map) {
        final placeId =
        checkpoint['place_id']
            ?.toString();

        final placeType =
        placeId == null
            ? null
            : placeTypes[placeId];

        if (placeType != null) {
          category =
              PreferenceService
                  .normalizePlaceType(
                placeType,
              );
        }
      }

      touristCategories[userId]!
          .add(category);
    }

    // ---------------------------------------------------------
    // 5. COMPARE WITH CURRENT USER PREFERENCE
    // ---------------------------------------------------------

    final List<FriendUser>
    recommendations = [];

    for (final row in candidates) {
      final String touristId =
      row['id'].toString();

      final Set<String> categories =
          touristCategories[touristId] ??
              <String>{};

      final List<String> matched =
      myCategories
          .where(
            (category) =>
            categories.contains(
              category,
            ),
      )
          .toList();

      if (matched.isEmpty) {
        continue;
      }

      double matchedScore = 0.0;

      for (final category in matched) {
        matchedScore +=
            myProfile.scores[category] ??
                0.0;
      }

      final int matchPercent =
      totalMyScore <= 0
          ? 0
          : ((matchedScore /
          totalMyScore) *
          100)
          .round();

      recommendations.add(
        FriendUser.fromJson(
          row,
          matchedPreferences:
          matched,
          preferenceMatchScore:
          matchedScore,
          preferenceMatchPercent:
          matchPercent,
        ),
      );
    }

    // ---------------------------------------------------------
    // 6. HIGHER PREFERENCE MATCH FIRST
    // ---------------------------------------------------------

    recommendations.sort(
          (a, b) {
        final scoreCompare =
        b.preferenceMatchScore
            .compareTo(
          a.preferenceMatchScore,
        );

        if (scoreCompare != 0) {
          return scoreCompare;
        }

        final categoryCompare =
        b.matchedPreferences.length
            .compareTo(
          a.matchedPreferences.length,
        );

        if (categoryCompare != 0) {
          return categoryCompare;
        }

        return a.fullName
            .toLowerCase()
            .compareTo(
          b.fullName.toLowerCase(),
        );
      },
    );

    return recommendations
        .take(limit)
        .toList();
  }

  // =========================================================
  // GET TOURIST PROFILE
  // =========================================================

  Future<FriendUser> getTouristById(
      String userId,
      ) async {
    final response = await supabase
        .from('profiles')
        .select('''
          id,
          full_name,
          avatar_url
        ''')
        .eq(
      'id',
      userId,
    )
        .single();

    return FriendUser.fromJson(
      response,
    );
  }

  // =========================================================
  // CHECK FRIENDSHIP
  // =========================================================

  Future<bool> isFriend(
      String otherUserId,
      ) async {
    final currentUserId =
    _requireUserId();

    final first = await supabase
        .from('friendships')
        .select('id')
        .eq(
      'user_id_1',
      currentUserId,
    )
        .eq(
      'user_id_2',
      otherUserId,
    )
        .maybeSingle();

    if (first != null) {
      return true;
    }

    final second = await supabase
        .from('friendships')
        .select('id')
        .eq(
      'user_id_1',
      otherUserId,
    )
        .eq(
      'user_id_2',
      currentUserId,
    )
        .maybeSingle();

    return second != null;
  }

  // =========================================================
  // GET FRIEND REQUEST STATUS
  // =========================================================

  Future<String?> getFriendRequestStatus(
      String otherUserId,
      ) async {
    final currentUserId =
    _requireUserId();

    final sent = await supabase
        .from('friend_requests')
        .select('status')
        .eq(
      'sender_id',
      currentUserId,
    )
        .eq(
      'receiver_id',
      otherUserId,
    )
        .eq(
      'status',
      'pending',
    )
        .maybeSingle();

    if (sent != null) {
      return 'sent';
    }

    final received = await supabase
        .from('friend_requests')
        .select('status')
        .eq(
      'sender_id',
      otherUserId,
    )
        .eq(
      'receiver_id',
      currentUserId,
    )
        .eq(
      'status',
      'pending',
    )
        .maybeSingle();

    if (received != null) {
      return 'received';
    }

    return null;
  }

  // =========================================================
  // SEND FRIEND REQUEST
  // =========================================================

  Future<void> sendFriendRequest(
      String receiverId,
      ) async {
    final senderId =
    _requireUserId();

    if (senderId == receiverId) {
      throw Exception(
        'You cannot send a friend request to yourself.',
      );
    }

    if (await isFriend(
      receiverId,
    )) {
      throw Exception(
        'This tourist is already your friend.',
      );
    }

    final status =
    await getFriendRequestStatus(
      receiverId,
    );

    if (status == 'sent') {
      throw Exception(
        'Friend request already sent.',
      );
    }

    if (status == 'received') {
      throw Exception(
        'This tourist has already sent you a friend request.',
      );
    }

    final insertedRequest =
    await supabase
        .from('friend_requests')
        .insert({
      'sender_id':
      senderId,
      'receiver_id':
      receiverId,
      'status':
      'pending',
    })
        .select(
      'id',
    )
        .single();

    final senderName =
    await _getUserDisplayName(
      senderId,
    );

    await _createNotification(
      recipientUserId:
      receiverId,
      actorUserId:
      senderId,
      notificationType:
      'friend_request',
      title:
      'New Friend Request',
      message:
      '$senderName sent you a friend request.',
      referenceId:
      insertedRequest['id']
          ?.toString(),
    );
  }

  // =========================================================
  // REMOVE FRIEND
  // =========================================================

  Future<void> removeFriend(
      String otherUserId,
      ) async {
    final currentUserId =
    _requireUserId();

    await supabase
        .from('friendships')
        .delete()
        .eq(
      'user_id_1',
      currentUserId,
    )
        .eq(
      'user_id_2',
      otherUserId,
    );

    await supabase
        .from('friendships')
        .delete()
        .eq(
      'user_id_1',
      otherUserId,
    )
        .eq(
      'user_id_2',
      currentUserId,
    );
  }
}