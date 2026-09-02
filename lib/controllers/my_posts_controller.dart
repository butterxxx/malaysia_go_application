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

  // =========================================================
  // GET CURRENT USER POSTS
  // =========================================================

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
        .select('''
              id,
              user_id,
              content,
              attraction_id,
              visibility,
              status,
              allow_comments,
              allow_sharing,
              created_at,
              updated_at,

              post_media(
                id,
                post_id,
                media_url,
                media_type,
                created_at
              ),

              post_likes(count),
              comments(count)
            ''')
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'status',
      'published',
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

    // =======================================================
    // FILTER
    // =======================================================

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

  // =========================================================
  // DELETE
  // 后面 My Post Detail / Edit 可以继续用
  // =========================================================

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

    await supabase
        .from('posts')
        .delete()
        .eq(
      'id',
      postId,
    )
        .eq(
      'user_id',
      user.id,
    );
  }
}