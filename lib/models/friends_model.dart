class FriendUser {
  final String userId;
  final String fullName;
  final String? avatarUrl;

  // 暂时 hardcode / UI-only
  final String location;
  final String preference;

  // Recommendation-only fields
  final List<String> matchedPreferences;
  final double preferenceMatchScore;
  final int preferenceMatchPercent;

  FriendUser({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.location = 'Penang, Malaysia',
    this.preference =
    'Exploring Malaysia & discovering new places ✨',
    this.matchedPreferences = const [],
    this.preferenceMatchScore = 0,
    this.preferenceMatchPercent = 0,
  });

  factory FriendUser.fromJson(
      Map<String, dynamic> json, {
        List<String> matchedPreferences = const [],
        double preferenceMatchScore = 0,
        int preferenceMatchPercent = 0,
      }) {
    return FriendUser(
      userId: json['id'].toString(),
      fullName:
      json['full_name']?.toString() ??
          'Tourist',
      avatarUrl:
      json['avatar_url']?.toString(),

      // 以后 DB 有 location / preference 再换
      location: 'Penang, Malaysia',
      preference:
      'Exploring Malaysia & discovering new places ✨',

      matchedPreferences:
      matchedPreferences,
      preferenceMatchScore:
      preferenceMatchScore,
      preferenceMatchPercent:
      preferenceMatchPercent,
    );
  }
}

class FriendRequest {
  final String requestId;
  final String senderId;
  final String receiverId;
  final String status;
  final DateTime createdAt;
  final DateTime? respondedAt;

  final FriendUser sender;

  FriendRequest({
    required this.requestId,
    required this.senderId,
    required this.receiverId,
    required this.status,
    required this.createdAt,
    this.respondedAt,
    required this.sender,
  });

  factory FriendRequest.fromJson(
      Map<String, dynamic> json,
      ) {
    final profile =
    json['sender_profile'] is Map
        ? Map<String, dynamic>.from(
      json['sender_profile'],
    )
        : <String, dynamic>{};

    return FriendRequest(
      requestId:
      json['id'].toString(),

      senderId:
      json['sender_id'].toString(),

      receiverId:
      json['receiver_id'].toString(),

      status:
      json['status']?.toString() ??
          'pending',

      createdAt:
      DateTime.parse(
        json['created_at'].toString(),
      ),

      respondedAt:
      json['responded_at'] != null
          ? DateTime.parse(
        json['responded_at']
            .toString(),
      )
          : null,

      sender:
      FriendUser.fromJson(
        profile,
      ),
    );
  }
}