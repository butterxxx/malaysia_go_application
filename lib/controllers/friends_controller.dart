import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/friends_model.dart';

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

    // Safety check:
    // Make sure friendship does not already exist.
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

    // Mark friend request as accepted.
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

    await supabase
        .from('friend_requests')
        .insert({
      'sender_id': senderId,
      'receiver_id': receiverId,
      'status': 'pending',
    });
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