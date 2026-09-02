class PostMedia {
  final String mediaId;
  final String postId;
  final String mediaUrl;
  final String mediaType;
  final DateTime? createdAt;

  PostMedia({
    required this.mediaId,
    required this.postId,
    required this.mediaUrl,
    required this.mediaType,
    this.createdAt,
  });

  factory PostMedia.fromJson(
      Map<String, dynamic> json,
      ) {
    return PostMedia(
      mediaId:
      json['id']?.toString() ?? '',
      postId:
      json['post_id']?.toString() ?? '',
      mediaUrl:
      json['media_url']?.toString() ?? '',
      mediaType:
      json['media_type']?.toString() ?? '',
      createdAt:
      json['created_at'] != null
          ? DateTime.parse(
        json['created_at'].toString(),
      )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': mediaId,
      'post_id': postId,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'created_at':
      createdAt?.toIso8601String(),
    };
  }
}

class Post {
  final String? postId;
  final String userId;
  final String content;
  final String? attractionId;
  final String visibility;
  final String status;
  final bool allowComments;
  final bool allowSharing;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final List<PostMedia> media;

  final int likeCount;
  final int commentCount;

  Post({
    this.postId,
    required this.userId,
    required this.content,
    this.attractionId,
    required this.visibility,
    required this.status,
    this.allowComments = true,
    this.allowSharing = true,
    this.createdAt,
    this.updatedAt,
    this.media = const [],
    this.likeCount = 0,
    this.commentCount = 0,
  });

  factory Post.fromJson(
      Map<String, dynamic> json,
      ) {
    // =======================================================
    // MEDIA
    // =======================================================

    final List<PostMedia> mediaList = [];

    final rawMedia =
    json['post_media'];

    if (rawMedia is List) {
      for (final item in rawMedia) {
        if (item is Map) {
          mediaList.add(
            PostMedia.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }

    // =======================================================
    // COUNTS
    // Supabase nested count:
    // post_likes: [{count: 5}]
    // =======================================================

    int getCount(dynamic value) {
      if (value is List &&
          value.isNotEmpty &&
          value.first is Map) {
        return (value.first['count']
        as num?)
            ?.toInt() ??
            0;
      }

      return 0;
    }

    return Post(
      postId:
      json['id']?.toString(),

      userId:
      json['user_id']?.toString() ?? '',

      content:
      json['content']?.toString() ?? '',

      attractionId:
      json['attraction_id']?.toString(),

      visibility:
      json['visibility']?.toString() ??
          'public',

      status:
      json['status']?.toString() ??
          'published',

      allowComments:
      json['allow_comments'] as bool? ??
          true,

      allowSharing:
      json['allow_sharing'] as bool? ??
          true,

      createdAt:
      json['created_at'] != null
          ? DateTime.parse(
        json['created_at'].toString(),
      )
          : null,

      updatedAt:
      json['updated_at'] != null
          ? DateTime.parse(
        json['updated_at'].toString(),
      )
          : null,

      media: mediaList,

      likeCount:
      getCount(
        json['post_likes'],
      ),

      commentCount:
      getCount(
        json['comments'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': postId,
      'user_id': userId,
      'content': content,
      'attraction_id': attractionId,
      'visibility': visibility,
      'status': status,
      'allow_comments': allowComments,
      'allow_sharing': allowSharing,
      'created_at':
      createdAt?.toIso8601String(),
      'updated_at':
      updatedAt?.toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'user_id': userId,
      'content': content,
      'attraction_id': attractionId,
      'visibility': visibility,
      'status': status,
      'allow_comments': allowComments,
      'allow_sharing': allowSharing,
    };
  }

  // =========================================================
  // HELPERS
  // =========================================================

  bool get hasPhotos {
    return media.any(
          (item) =>
      item.mediaType.toLowerCase() ==
          'image',
    );
  }

  bool get hasVideo {
    return media.any(
          (item) =>
      item.mediaType.toLowerCase() ==
          'video',
    );
  }

  List<PostMedia> get photos {
    return media
        .where(
          (item) =>
      item.mediaType.toLowerCase() ==
          'image',
    )
        .toList();
  }

  PostMedia? get video {
    for (final item in media) {
      if (item.mediaType.toLowerCase() ==
          'video') {
        return item;
      }
    }

    return null;
  }
}