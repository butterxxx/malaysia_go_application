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

  // =========================================================
  // UC1.18 - FRIEND RECENT TOURISM ACTIVITIES
  // =========================================================

  Future<DateTime?> getFriendshipStartedAt(String friendUserId) async {
    final currentUserId = _requireUserId();
    if (!await isFriend(friendUserId)) return null;

    final List<DateTime> acceptedTimes = [];

    Future<void> collect({required String senderId, required String receiverId}) async {
      final rows = await supabase
          .from('friend_requests')
          .select('responded_at, created_at')
          .eq('sender_id', senderId)
          .eq('receiver_id', receiverId)
          .eq('status', 'accepted')
          .order('responded_at', ascending: false);

      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final value = row['responded_at'] ?? row['created_at'];
        final parsed = DateTime.tryParse(value?.toString() ?? '');
        if (parsed != null) acceptedTimes.add(parsed);
      }
    }

    await Future.wait([
      collect(senderId: currentUserId, receiverId: friendUserId),
      collect(senderId: friendUserId, receiverId: currentUserId),
    ]);

    // If users removed each other and became friends again, use the latest acceptance.
    if (acceptedTimes.isNotEmpty) {
      acceptedTimes.sort((a, b) => b.compareTo(a));
      return acceptedTimes.first;
    }

    // Legacy/direct friendship fallback. If created_at does not exist,
    // do not expose old activities because the friendship start is unknown.
    try {
      final first = await supabase
          .from('friendships')
          .select('created_at')
          .eq('user_id_1', currentUserId)
          .eq('user_id_2', friendUserId)
          .maybeSingle();

      final row = first ?? await supabase
          .from('friendships')
          .select('created_at')
          .eq('user_id_1', friendUserId)
          .eq('user_id_2', currentUserId)
          .maybeSingle();

      return DateTime.tryParse(row?['created_at']?.toString() ?? '');
    } on PostgrestException {
      return null;
    }
  }

  Future<List<FriendTourismActivity>> getFriendRecentTourismActivities(
      String friendUserId, {
        int limit = 6,
      }) async {
    final currentUserId = _requireUserId();
    if (currentUserId == friendUserId) return [];

    final since = await getFriendshipStartedAt(friendUserId);
    if (since == null) return [];

    final sinceIso = since.toUtc().toIso8601String();
    final activities = <FriendTourismActivity>[];

    await Future.wait([
      _loadFriendTripCheckins(friendUserId, sinceIso, activities),
      _loadFriendEventAttendance(friendUserId, sinceIso, activities),
      _loadFriendNfcProgress(friendUserId, sinceIso, activities),
    ]);

    activities.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return limit <= 0 ? activities : activities.take(limit).toList();
  }

  Future<void> _loadFriendTripCheckins(
      String friendUserId,
      String sinceIso,
      List<FriendTourismActivity> output,
      ) async {
    final rows = await supabase
        .from('trip_checkins')
        .select('id, trip_id, place_id, itinerary_item_id, checked_in_at, photo_url, photo_path, verification_method, is_verified, notes, xp_awarded, points_awarded')
        .eq('user_id', friendUserId)
        .gte('checked_in_at', sinceIso)
        .order('checked_in_at', ascending: false)
        .limit(20);

    final checkins = (rows as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (checkins.isEmpty) return;

    final placeIds = checkins
        .map((r) => r['place_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final tripIds = checkins
        .map((r) => r['trip_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final places = <String, Map<String, dynamic>>{};
    final trips = <String, Map<String, dynamic>>{};

    if (placeIds.isNotEmpty) {
      final placeRows = await supabase.from('places').select().inFilter('id', placeIds);
      for (final raw in placeRows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) places[id] = row;
      }
    }

    if (tripIds.isNotEmpty) {
      final tripRows = await supabase.from('trips').select().inFilter('id', tripIds);
      for (final raw in tripRows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) trips[id] = row;
      }
    }

    for (final row in checkins) {
      final occurredAt = DateTime.tryParse(row['checked_in_at']?.toString() ?? '');
      if (occurredAt == null) continue;

      final placeId = row['place_id']?.toString() ?? '';
      final tripId = row['trip_id']?.toString() ?? '';
      final place = places[placeId] ?? <String, dynamic>{};
      final trip = trips[tripId] ?? <String, dynamic>{};

      final placeName = _firstNonEmpty([
        place['name'], place['place_name'], place['title']
      ], fallback: 'a tourism place');
      final tripName = _firstNonEmpty([
        trip['trip_name'], trip['name'], trip['title']
      ]);
      final category = _firstNonEmpty([
        place['place_type'], place['category']
      ], fallback: 'Trip Check-in');
      final image = _firstNonEmpty([
        row['photo_url'], place['image_url'], place['image_path'], row['photo_path']
      ]);

      output.add(FriendTourismActivity(
        id: row['id'].toString(),
        type: FriendTourismActivityType.tripCheckIn,
        title: 'Visited $placeName',
        subtitle: tripName.isNotEmpty ? '$category · $tripName' : category,
        occurredAt: occurredAt,
        imageUrl: image.isEmpty ? null : image,
        referenceId: placeId.isNotEmpty ? placeId : tripId,
        placeId: placeId.isEmpty ? null : placeId,
        tripId: tripId.isEmpty ? null : tripId,
        description: _nullableFirstNonEmpty([row['notes'], place['description']]),
        metadata: {
          'Activity': 'Trip Check-in',
          if (tripName.isNotEmpty) 'Trip': tripName,
          'Category': category,
          'Verification': _prettyValue(row['verification_method'], fallback: 'Location'),
          'Verified': row['is_verified'] == true ? 'Yes' : 'No',
          if (_intValue(row['xp_awarded']) > 0) 'XP Earned': '${_intValue(row['xp_awarded'])}',
          if (_intValue(row['points_awarded']) > 0) 'Points Earned': '${_intValue(row['points_awarded'])}',
        },
      ));
    }
  }

  Future<void> _loadFriendEventAttendance(
      String friendUserId,
      String sinceIso,
      List<FriendTourismActivity> output,
      ) async {
    final rows = await supabase
        .from('event_attendance')
        .select('id, event_id, checked_in_at, distance_meters, status')
        .eq('user_id', friendUserId)
        .eq('status', 'successful')
        .gte('checked_in_at', sinceIso)
        .order('checked_in_at', ascending: false)
        .limit(20);

    final attendance = (rows as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (attendance.isEmpty) return;

    final eventIds = attendance
        .map((r) => r['event_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final events = <String, Map<String, dynamic>>{};

    if (eventIds.isNotEmpty) {
      final eventRows = await supabase.from('events').select().inFilter('id', eventIds);
      for (final raw in eventRows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) events[id] = row;
      }
    }

    for (final row in attendance) {
      final occurredAt = DateTime.tryParse(row['checked_in_at']?.toString() ?? '');
      if (occurredAt == null) continue;
      final eventId = row['event_id']?.toString() ?? '';
      final event = events[eventId] ?? <String, dynamic>{};

      final eventName = _firstNonEmpty([
        event['title'], event['name'], event['event_name']
      ], fallback: 'Tourism Event');
      final category = _firstNonEmpty([
        event['category'], event['event_category'], event['type']
      ], fallback: 'Event');
      final location = _firstNonEmpty([
        event['location_name'], event['venue'], event['location'], event['address']
      ]);
      final image = _firstNonEmpty([
        event['image_url'], event['image_path'], event['banner_url'], event['cover_image']
      ]);

      output.add(FriendTourismActivity(
        id: row['id'].toString(),
        type: FriendTourismActivityType.eventAttendance,
        title: 'Attended $eventName',
        subtitle: location.isNotEmpty ? '$category · $location' : category,
        occurredAt: occurredAt,
        imageUrl: image.isEmpty ? null : image,
        referenceId: eventId,
        eventId: eventId.isEmpty ? null : eventId,
        description: _nullableFirstNonEmpty([
          event['description'], event['short_description'], event['summary']
        ]),
        metadata: {
          'Activity': 'Event Attendance',
          'Category': category,
          if (location.isNotEmpty) 'Location': location,
          if (row['distance_meters'] != null) 'Check-in Distance': '${row['distance_meters']} m',
        },
      ));
    }
  }

  Future<void> _loadFriendNfcProgress(
      String friendUserId,
      String sinceIso,
      List<FriendTourismActivity> output,
      ) async {
    final rows = await supabase
        .from('user_nfc_progress')
        .select('id, checkpoint_id, completed, completed_at, points_earned')
        .eq('user_id', friendUserId)
        .eq('completed', true)
        .gte('completed_at', sinceIso)
        .order('completed_at', ascending: false)
        .limit(20);

    final progress = (rows as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (progress.isEmpty) return;

    final checkpointIds = progress
        .map((r) => r['checkpoint_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final checkpoints = <String, Map<String, dynamic>>{};

    if (checkpointIds.isNotEmpty) {
      final rows = await supabase.from('nfc_checkpoints').select().inFilter('id', checkpointIds);
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) checkpoints[id] = row;
      }
    }

    final placeIds = checkpoints.values
        .map((r) => r['place_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final places = <String, Map<String, dynamic>>{};

    if (placeIds.isNotEmpty) {
      final rows = await supabase.from('places').select().inFilter('id', placeIds);
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) places[id] = row;
      }
    }

    for (final row in progress) {
      final occurredAt = DateTime.tryParse(row['completed_at']?.toString() ?? '');
      if (occurredAt == null) continue;

      final checkpointId = row['checkpoint_id']?.toString() ?? '';
      final checkpoint = checkpoints[checkpointId] ?? <String, dynamic>{};
      final placeId = checkpoint['place_id']?.toString() ?? '';
      final place = places[placeId] ?? <String, dynamic>{};

      final placeName = _firstNonEmpty([
        place['name'], place['place_name'], place['title'],
        checkpoint['name'], checkpoint['title'], checkpoint['checkpoint_name']
      ], fallback: 'a cultural checkpoint');
      final category = _firstNonEmpty([
        place['place_type'], place['category'], checkpoint['category']
      ], fallback: 'NFC Discovery');
      final image = _firstNonEmpty([
        place['image_url'], place['image_path'], checkpoint['image_url'], checkpoint['image_path']
      ]);

      output.add(FriendTourismActivity(
        id: row['id'].toString(),
        type: FriendTourismActivityType.nfcDiscovery,
        title: 'Explored $placeName',
        subtitle: category,
        occurredAt: occurredAt,
        imageUrl: image.isEmpty ? null : image,
        referenceId: placeId.isNotEmpty ? placeId : checkpointId,
        placeId: placeId.isEmpty ? null : placeId,
        checkpointId: checkpointId.isEmpty ? null : checkpointId,
        description: _nullableFirstNonEmpty([place['description'], checkpoint['description']]),
        metadata: {
          'Activity': 'NFC Discovery',
          'Category': category,
          if (_intValue(row['points_earned']) > 0) 'Points Earned': '${_intValue(row['points_earned'])}',
        },
      ));
    }
  }

  String _firstNonEmpty(List<dynamic> values, {String fallback = ''}) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
    }
    return fallback;
  }

  String? _nullableFirstNonEmpty(List<dynamic> values) {
    final value = _firstNonEmpty(values);
    return value.isEmpty ? null : value;
  }

  String _prettyValue(dynamic value, {String fallback = ''}) {
    final raw = value?.toString().trim() ?? '';
    if (raw.isEmpty) return fallback;
    return raw
        .replaceAll('_', ' ')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  int _intValue(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

}