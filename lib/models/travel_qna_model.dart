class TravelQuestion {
  final String questionId;
  final String userId;
  final String content;

  /// Stored in DB as a comma-separated string, e.g.
  /// "Food, Transport"
  final String category;

  final String status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  // Soft delete
  final bool isDeleted;
  final DateTime? deletedAt;

  final String? fullName;
  final String? avatarUrl;

  /// Human answers only.
  final int answerCount;

  TravelQuestion({
    required this.questionId,
    required this.userId,
    required this.content,
    required this.category,
    required this.status,
    required this.createdAt,
    this.updatedAt,
    this.isDeleted = false,
    this.deletedAt,
    this.fullName,
    this.avatarUrl,
    this.answerCount = 0,
  });

  /// Convenient list for the UI.
  List<String> get categories {
    return category
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  bool belongsToCategory(String value) {
    final target = value.trim().toLowerCase();

    return categories.any(
          (item) => item.toLowerCase() == target,
    );
  }

  factory TravelQuestion.fromJson(
      Map<String, dynamic> json,
      ) {
    int answerCount = 0;

    final answers = json['travel_answers'];

    if (answers is List &&
        answers.isNotEmpty &&
        answers.first is Map) {
      answerCount =
          (answers.first['count'] as num?)?.toInt() ?? 0;
    }

    final profile = json['profiles'] is Map
        ? Map<String, dynamic>.from(
      json['profiles'],
    )
        : <String, dynamic>{};

    return TravelQuestion(
      questionId: json['id'].toString(),
      userId: json['user_id'].toString(),
      content: json['content']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Other',
      status: json['status']?.toString() ?? 'open',
      createdAt: DateTime.parse(
        json['created_at'].toString(),
      ),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(
        json['updated_at'].toString(),
      )
          : null,
      isDeleted: json['is_deleted'] == true,
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(
        json['deleted_at'].toString(),
      )
          : null,
      fullName: profile['full_name']?.toString(),
      avatarUrl: profile['avatar_url']?.toString(),
      answerCount: answerCount,
    );
  }
}

class TravelAnswer {
  final String answerId;
  final String questionId;
  final String userId;
  final String content;
  final DateTime createdAt;
  final DateTime? updatedAt;

  final String? fullName;
  final String? avatarUrl;

  final int helpfulCount;
  final bool isHelpfulByMe;

  TravelAnswer({
    required this.answerId,
    required this.questionId,
    required this.userId,
    required this.content,
    required this.createdAt,
    this.updatedAt,
    this.fullName,
    this.avatarUrl,
    this.helpfulCount = 0,
    this.isHelpfulByMe = false,
  });

  factory TravelAnswer.fromJson(
      Map<String, dynamic> json, {
        String? currentUserId,
      }) {
    final profile = json['profiles'] is Map
        ? Map<String, dynamic>.from(
      json['profiles'],
    )
        : <String, dynamic>{};

    final likes = json['travel_answer_likes'] is List
        ? List<dynamic>.from(
      json['travel_answer_likes'],
    )
        : <dynamic>[];

    final bool likedByMe =
        currentUserId != null &&
            likes.any(
                  (item) =>
              item is Map &&
                  item['user_id']?.toString() ==
                      currentUserId,
            );

    return TravelAnswer(
      answerId: json['id'].toString(),
      questionId: json['question_id'].toString(),
      userId: json['user_id'].toString(),
      content: json['content']?.toString() ?? '',
      createdAt: DateTime.parse(
        json['created_at'].toString(),
      ),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(
        json['updated_at'].toString(),
      )
          : null,
      fullName: profile['full_name']?.toString(),
      avatarUrl: profile['avatar_url']?.toString(),
      helpfulCount: likes.length,
      isHelpfulByMe: likedByMe,
    );
  }
}

/// Separate model for an AI-generated reply.
/// This does NOT count as a human TravelAnswer.
class TravelAiAnswer {
  final String aiAnswerId;
  final String questionId;
  final String content;
  final DateTime createdAt;

  const TravelAiAnswer({
    required this.aiAnswerId,
    required this.questionId,
    required this.content,
    required this.createdAt,
  });

  factory TravelAiAnswer.fromJson(
      Map<String, dynamic> json,
      ) {
    return TravelAiAnswer(
      aiAnswerId: json['id'].toString(),
      questionId: json['question_id'].toString(),
      content: json['content']?.toString() ?? '',
      createdAt: DateTime.parse(
        json['created_at'].toString(),
      ),
    );
  }
}