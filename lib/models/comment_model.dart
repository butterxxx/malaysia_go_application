class Comment {
  final String commentId;
  final String postId;
  final String userId;
  final String content;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final String fullName;
  final String? avatarUrl;

  const Comment({
    required this.commentId,
    required this.postId,
    required this.userId,
    required this.content,
    this.createdAt,
    this.updatedAt,
    this.fullName = 'Tourist',
    this.avatarUrl,
  });

  factory Comment.fromJson(
      Map<String, dynamic> json,
      ) {
    final rawProfile = json['profiles'];

    Map<String, dynamic> profile = {};

    if (rawProfile is Map) {
      profile =
      Map<String, dynamic>.from(rawProfile);
    }

    return Comment(
      commentId:
      json['id']?.toString() ?? '',
      postId:
      json['post_id']?.toString() ?? '',
      userId:
      json['user_id']?.toString() ?? '',
      content:
      json['content']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(
        json['created_at'].toString(),
      )
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(
        json['updated_at'].toString(),
      )
          : null,
      fullName:
      profile['full_name']?.toString() ??
          'Tourist',
      avatarUrl:
      profile['avatar_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': commentId,
      'post_id': postId,
      'user_id': userId,
      'content': content,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  bool isOwnedBy(String? currentUserId) {
    return currentUserId != null &&
        userId == currentUserId;
  }

  bool get wasEdited {
    return updatedAt != null;
  }
}
