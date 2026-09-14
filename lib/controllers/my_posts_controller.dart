import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/post_model.dart';

enum MyPostsFilter {
  all,
  photos,
  videos,
}

class MyPostsController {
  final SupabaseClient supabase =
      Supabase.instance.client;

  Future<List<Post>> getMyPosts({
    MyPostsFilter filter =
        MyPostsFilter.all,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final response =
    await supabase
        .from('posts')
        .select("""
              id,
              user_id,
              title,
              content,
              visibility,
              status,
              allow_comments,
              allow_sharing,
              latitude,
              longitude,
              location_name,
              created_at,
              updated_at,
              is_deleted,
              deleted_at,
              post_media(
                id,
                post_id,
                media_url,
                media_type,
                created_at
              ),
              post_likes(count),
              comments(count)
            """)
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'status',
      'published',
    )
        .eq(
      'is_deleted',
      false,
    )
        .order(
      'created_at',
      ascending: false,
    );

    final List<Post> allPosts =
    (response as List)
        .map(
          (item) =>
          Post.fromJson(
            Map<String, dynamic>.from(
              item,
            ),
          ),
    )
        .toList();

    switch (filter) {
      case MyPostsFilter.photos:
        return allPosts
            .where(
              (post) =>
          post.hasPhotos,
        )
            .toList();

      case MyPostsFilter.videos:
        return allPosts
            .where(
              (post) =>
          post.hasVideo,
        )
            .toList();

      case MyPostsFilter.all:
        return allPosts;
    }
  }

  Future<void> deletePost(
      String postId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final now =
    DateTime.now()
        .toUtc()
        .toIso8601String();

    await supabase
        .from('posts')
        .update({
      'is_deleted': true,
      'deleted_at': now,
      'updated_at': now,
    })
        .eq(
      'id',
      postId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'is_deleted',
      false,
    );
  }
}