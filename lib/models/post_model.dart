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
          ? DateTime.tryParse(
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

  // New required post title
  final String title;

  final String content;
  final String visibility;
  final String status;
  final bool allowComments;
  final bool allowSharing;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final bool isDeleted;
  final DateTime? deletedAt;

  final String authorName;
  final String? authorAvatarUrl;
  final List<PostMedia> media;
  final int likeCount;
  final int commentCount;
  final bool isLikedByMe;

  Post({
    this.postId,
    required this.userId,
    required this.title,
    required this.content,
    required this.visibility,
    required this.status,
    this.allowComments = true,
    this.allowSharing = true,
    this.latitude,
    this.longitude,
    this.locationName,
    this.createdAt,
    this.updatedAt,
    this.isDeleted = false,
    this.deletedAt,
    this.authorName = 'Tourist',
    this.authorAvatarUrl,
    this.media = const [],
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLikedByMe = false,
  });

  factory Post.fromJson(
      Map<String, dynamic> json,
      ) {
    final List<PostMedia> mediaList = [];

    final rawMedia =
    json['post_media'];

    if (rawMedia is List) {
      for (final item in rawMedia) {
        if (item is Map) {
          mediaList.add(
            PostMedia.fromJson(
              Map<String, dynamic>.from(
                item,
              ),
            ),
          );
        }
      }
    }

    mediaList.sort(
          (a, b) {
        final aDate =
            a.createdAt ??
                DateTime
                    .fromMillisecondsSinceEpoch(
                  0,
                );

        final bDate =
            b.createdAt ??
                DateTime
                    .fromMillisecondsSinceEpoch(
                  0,
                );

        return aDate.compareTo(
          bDate,
        );
      },
    );

    final rawProfile =
    json['profiles'];

    Map<String, dynamic> profile =
    {};

    if (rawProfile is Map) {
      profile =
      Map<String, dynamic>.from(
        rawProfile,
      );
    }

    int getCount(
        dynamic value,
        ) {
      if (value is List &&
          value.isNotEmpty &&
          value.first is Map) {
        final count =
        value.first['count'];

        if (count is int) {
          return count;
        }

        return int.tryParse(
          count?.toString() ??
              '0',
        ) ??
            0;
      }

      return 0;
    }

    return Post(
      postId:
      json['id']?.toString(),
      userId:
      json['user_id']?.toString() ?? '',
      title:
      json['title']?.toString() ?? '',
      content:
      json['content']?.toString() ?? '',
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
      latitude:
      (json['latitude'] as num?)
          ?.toDouble(),
      longitude:
      (json['longitude'] as num?)
          ?.toDouble(),
      locationName:
      json['location_name']
          ?.toString(),
      createdAt:
      json['created_at'] != null
          ? DateTime.tryParse(
        json['created_at'].toString(),
      )
          : null,
      updatedAt:
      json['updated_at'] != null
          ? DateTime.tryParse(
        json['updated_at'].toString(),
      )
          : null,
      isDeleted:
      json['is_deleted'] == true,
      deletedAt:
      json['deleted_at'] != null
          ? DateTime.tryParse(
        json['deleted_at'].toString(),
      )
          : null,
      authorName:
      profile['full_name']
          ?.toString() ??
          'Tourist',
      authorAvatarUrl:
      profile['avatar_url']
          ?.toString(),
      media:
      mediaList,
      likeCount:
      getCount(
        json['post_likes'],
      ),
      commentCount:
      getCount(
        json['comments'],
      ),
      isLikedByMe:
      json['is_liked_by_me'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': postId,
      'user_id': userId,
      'title': title,
      'content': content,
      'visibility': visibility,
      'status': status,
      'allow_comments': allowComments,
      'allow_sharing': allowSharing,
      'latitude': latitude,
      'longitude': longitude,
      'location_name': locationName,
      'created_at':
      createdAt?.toIso8601String(),
      'updated_at':
      updatedAt?.toIso8601String(),
      'is_deleted': isDeleted,
      'deleted_at':
      deletedAt?.toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'user_id': userId,
      'title': title,
      'content': content,
      'visibility': visibility,
      'status': status,
      'allow_comments': allowComments,
      'allow_sharing': allowSharing,
      'latitude': latitude,
      'longitude': longitude,
      'location_name': locationName,
      'is_deleted': false,
      'deleted_at': null,
    };
  }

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

  Post copyWith({
    String? title,
    String? content,
    int? likeCount,
    int? commentCount,
    bool? isLikedByMe,
    bool? isDeleted,
    DateTime? deletedAt,
  }) {
    return Post(
      postId: postId,
      userId: userId,
      title: title ?? this.title,
      content: content ?? this.content,
      visibility: visibility,
      status: status,
      allowComments: allowComments,
      allowSharing: allowSharing,
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted:
      isDeleted ?? this.isDeleted,
      deletedAt:
      deletedAt ?? this.deletedAt,
      authorName: authorName,
      authorAvatarUrl:
      authorAvatarUrl,
      media: media,
      likeCount:
      likeCount ?? this.likeCount,
      commentCount:
      commentCount ?? this.commentCount,
      isLikedByMe:
      isLikedByMe ??
          this.isLikedByMe,
    );
  }
}