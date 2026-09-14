class FriendUser {
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final String location;
  final String preference;
  final List<String> matchedPreferences;
  final double preferenceMatchScore;
  final int preferenceMatchPercent;

  FriendUser({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.location = 'Penang, Malaysia',
    this.preference = 'Exploring Malaysia & discovering new places ✨',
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
      fullName: json['full_name']?.toString() ?? 'Tourist',
      avatarUrl: json['avatar_url']?.toString(),
      location: 'Penang, Malaysia',
      preference: 'Exploring Malaysia & discovering new places ✨',
      matchedPreferences: matchedPreferences,
      preferenceMatchScore: preferenceMatchScore,
      preferenceMatchPercent: preferenceMatchPercent,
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

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    final profile = json['sender_profile'] is Map
        ? Map<String, dynamic>.from(json['sender_profile'])
        : <String, dynamic>{};

    return FriendRequest(
      requestId: json['id'].toString(),
      senderId: json['sender_id'].toString(),
      receiverId: json['receiver_id'].toString(),
      status: json['status']?.toString() ?? 'pending',
      createdAt: DateTime.parse(json['created_at'].toString()),
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'].toString())
          : null,
      sender: FriendUser.fromJson(profile),
    );
  }
}

enum FriendTourismActivityType {
  tripCheckIn,
  eventAttendance,
  nfcDiscovery,
}

class FriendTourismActivity {
  final String id;
  final FriendTourismActivityType type;
  final String title;
  final String subtitle;
  final DateTime occurredAt;
  final String? imageUrl;
  final String? description;
  final String? referenceId;
  final String? placeId;
  final String? tripId;
  final String? eventId;
  final String? checkpointId;
  final Map<String, String> metadata;

  const FriendTourismActivity({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.occurredAt,
    this.imageUrl,
    this.description,
    this.referenceId,
    this.placeId,
    this.tripId,
    this.eventId,
    this.checkpointId,
    this.metadata = const {},
  });

  String get typeLabel {
    switch (type) {
      case FriendTourismActivityType.tripCheckIn:
        return 'Trip Check-in';
      case FriendTourismActivityType.eventAttendance:
        return 'Event Attendance';
      case FriendTourismActivityType.nfcDiscovery:
        return 'NFC Discovery';
    }
  }
}