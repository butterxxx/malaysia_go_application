import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PostDetailController {
  final SupabaseClient supabase =
      Supabase.instance.client;

  // =========================================================
  // CURRENT USER
  // =========================================================

  String? get currentUserId =>
      supabase.auth.currentUser?.id;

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
  // GET CURRENT USER PROFILE
  // =========================================================

  Future<Map<String, dynamic>>
  getCurrentUserProfile() async {
    final userId =
    _requireUserId();

    final response =
    await supabase
        .from('profiles')
        .select(
      '''
          id,
          full_name,
          avatar_url,
          preferred_language
          ''',
    )
        .eq(
      'id',
      userId,
    )
        .single();

    return Map<String, dynamic>.from(
      response,
    );
  }

  // =========================================================
  // GET POST DETAIL
  // =========================================================

  Future<Map<String, dynamic>>
  getPostById(
      String postId,
      ) async {
    final userId =
    _requireUserId();

    // ---------------------------------------------------------
    // GET POST
    // ---------------------------------------------------------

    final response =
    await supabase
        .from('posts')
        .select(
      '''
          id,
          user_id,
          content,
          visibility,
          status,
          created_at,
          updated_at,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            post_id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
          ''',
    )
        .eq(
      'id',
      postId,
    )
        .single();

    final post =
    Map<String, dynamic>.from(
      response,
    );

    // ---------------------------------------------------------
    // CHECK CURRENT USER LIKE STATUS
    // ---------------------------------------------------------

    final existingLike =
    await supabase
        .from('post_likes')
        .select(
      'id',
    )
        .eq(
      'post_id',
      postId,
    )
        .eq(
      'user_id',
      userId,
    )
        .maybeSingle();

    post['is_liked_by_me'] =
        existingLike != null;

    // ---------------------------------------------------------
    // SORT MEDIA
    // ---------------------------------------------------------

    final media =
    post['post_media'];

    if (media is List) {
      media.sort(
            (
            a,
            b,
            ) {
          final aDate =
              DateTime.tryParse(
                a['created_at']
                    ?.toString() ??
                    '',
              ) ??
                  DateTime.now();

          final bDate =
              DateTime.tryParse(
                b['created_at']
                    ?.toString() ??
                    '',
              ) ??
                  DateTime.now();

          return aDate.compareTo(
            bDate,
          );
        },
      );
    }

    return post;
  }

  // =========================================================
  // GET COMMENTS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getComments(
      String postId,
      ) async {
    _requireUserId();

    // ---------------------------------------------------------
    // LOAD COMMENTS
    // ---------------------------------------------------------

    final response =
    await supabase
        .from('comments')
        .select(
      '''
          id,
          post_id,
          user_id,
          content,
          created_at,
          updated_at
          ''',
    )
        .eq(
      'post_id',
      postId,
    )
        .order(
      'created_at',
      ascending: true,
    );

    final comments =
    List<Map<String, dynamic>>.from(
      response,
    );

    if (comments.isEmpty) {
      return [];
    }

    // ---------------------------------------------------------
    // GET USER IDS
    // ---------------------------------------------------------

    final userIds =
    comments
        .map(
          (
          comment,
          ) =>
          comment[
          'user_id']
              ?.toString(),
    )
        .whereType<String>()
        .where(
          (
          id,
          ) =>
      id.isNotEmpty,
    )
        .toSet()
        .toList();

    if (userIds.isEmpty) {
      return comments;
    }

    // ---------------------------------------------------------
    // LOAD COMMENT AUTHORS
    // ---------------------------------------------------------

    final profileResponse =
    await supabase
        .from('profiles')
        .select(
      '''
          id,
          full_name,
          avatar_url
          ''',
    )
        .inFilter(
      'id',
      userIds,
    );

    final profiles =
    List<Map<String, dynamic>>.from(
      profileResponse,
    );

    // ---------------------------------------------------------
    // CREATE PROFILE MAP
    // ---------------------------------------------------------

    final Map<
        String,
        Map<String, dynamic>>
    profileMap = {};

    for (final profile
    in profiles) {
      final id =
      profile['id']
          ?.toString();

      if (id != null) {
        profileMap[id] =
            profile;
      }
    }

    // ---------------------------------------------------------
    // ATTACH PROFILE TO EACH COMMENT
    // ---------------------------------------------------------

    for (final comment
    in comments) {
      final commentUserId =
      comment['user_id']
          ?.toString();

      comment['profiles'] =
          profileMap[
          commentUserId] ??
              {
                'full_name':
                'Tourist',
                'avatar_url':
                null,
              };
    }

    return comments;
  }

  // =========================================================
  // ADD COMMENT
  // =========================================================

  Future<void> addComment({
    required String postId,
    required String content,
  }) async {
    final userId =
    _requireUserId();

    final comment =
    content.trim();

    if (comment.isEmpty) {
      throw Exception(
        'Comment cannot be empty.',
      );
    }

    // ---------------------------------------------------------
    // CHECK WHETHER POST ALLOWS COMMENTS
    // ---------------------------------------------------------

    final post =
    await supabase
        .from('posts')
        .select(
      '''
          id,
          user_id,
          title,
          allow_comments,
          status,
          is_deleted
          ''',
    )
        .eq(
      'id',
      postId,
    )
        .eq(
      'is_deleted',
      false,
    )
        .single();

    final status =
        post['status']
            ?.toString() ??
            'published';

    if (status !=
        'published') {
      throw Exception(
        'This post is no longer available.',
      );
    }

    final allowComments =
    post['allow_comments'];

    if (allowComments ==
        false) {
      throw Exception(
        'Comments are disabled for this post.',
      );
    }

    // ---------------------------------------------------------
    // INSERT COMMENT
    // ---------------------------------------------------------

    await supabase
        .from('comments')
        .insert(
      {
        'post_id':
        postId,
        'user_id':
        userId,
        'content':
        comment,
      },
    );

    // ---------------------------------------------------------
    // CREATE NOTIFICATION FOR POST OWNER
    // ---------------------------------------------------------

    final postOwnerId =
    post['user_id']
        ?.toString();

    if (postOwnerId != null &&
        postOwnerId.isNotEmpty &&
        postOwnerId != userId) {
      final commenterName =
      await _getUserDisplayName(
        userId,
      );

      final postTitle =
      post['title']
          ?.toString()
          .trim();

      final notificationMessage =
      postTitle != null &&
          postTitle.isNotEmpty
          ? '$commenterName commented on your post "$postTitle".'
          : '$commenterName commented on your post.';

      await _createNotification(
        recipientUserId:
        postOwnerId,
        actorUserId:
        userId,
        notificationType:
        'post_comment',
        title:
        'New Comment',
        message:
        notificationMessage,
        referenceId:
        postId,
      );
    }
  }

  // =========================================================
  // DELETE COMMENT
  // =========================================================

  Future<void> deleteComment(
      String commentId,
      ) async {
    final userId =
    _requireUserId();

    // Only own comment can be deleted
    await supabase
        .from('comments')
        .delete()
        .eq(
      'id',
      commentId,
    )
        .eq(
      'user_id',
      userId,
    );
  }

  // =========================================================
  // TOGGLE LIKE
  // =========================================================

  Future<bool> toggleLike(
      String postId,
      ) async {
    final userId =
    _requireUserId();

    // ---------------------------------------------------------
    // CHECK EXISTING LIKE
    // ---------------------------------------------------------

    final existing =
    await supabase
        .from('post_likes')
        .select(
      'id',
    )
        .eq(
      'post_id',
      postId,
    )
        .eq(
      'user_id',
      userId,
    )
        .maybeSingle();

    // ---------------------------------------------------------
    // UNLIKE
    // No notification is created or removed.
    // ---------------------------------------------------------

    if (existing != null) {
      await supabase
          .from('post_likes')
          .delete()
          .eq(
        'id',
        existing['id'],
      );

      return false;
    }

    // ---------------------------------------------------------
    // GET POST OWNER / TITLE
    // ---------------------------------------------------------

    final post =
    await supabase
        .from('posts')
        .select(
      '''
          id,
          user_id,
          title,
          status,
          is_deleted
          ''',
    )
        .eq(
      'id',
      postId,
    )
        .eq(
      'is_deleted',
      false,
    )
        .single();

    final status =
        post['status']
            ?.toString() ??
            'published';

    if (status !=
        'published') {
      throw Exception(
        'This post is no longer available.',
      );
    }

    final postOwnerId =
    post['user_id']
        ?.toString();

    // ---------------------------------------------------------
    // ADD LIKE
    // ---------------------------------------------------------

    await supabase
        .from('post_likes')
        .insert(
      {
        'post_id':
        postId,
        'user_id':
        userId,
      },
    );

    // ---------------------------------------------------------
    // CREATE LIKE NOTIFICATION
    //
    // Rules:
    // - no notification for liking own post
    // - unlike does not notify
    // - like -> unlike -> like again does not create duplicate
    // ---------------------------------------------------------

    if (postOwnerId != null &&
        postOwnerId.isNotEmpty &&
        postOwnerId != userId) {
      final existingNotification =
      await supabase
          .from('notifications')
          .select(
        'id',
      )
          .eq(
        'recipient_user_id',
        postOwnerId,
      )
          .eq(
        'actor_user_id',
        userId,
      )
          .eq(
        'notification_type',
        'post_like',
      )
          .eq(
        'reference_id',
        postId,
      )
          .maybeSingle();

      if (existingNotification ==
          null) {
        final likerName =
        await _getUserDisplayName(
          userId,
        );

        final postTitle =
        post['title']
            ?.toString()
            .trim();

        final message =
        postTitle != null &&
            postTitle.isNotEmpty
            ? '$likerName liked your post "$postTitle".'
            : '$likerName liked your post.';

        await _createNotification(
          recipientUserId:
          postOwnerId,

          actorUserId:
          userId,

          notificationType:
          'post_like',

          title:
          'New Like',

          message:
          message,

          referenceId:
          postId,
        );
      }
    }

    return true;
  }

  // =========================================================
  // GET LIKE COUNT
  // =========================================================

  Future<int> getLikeCount(
      String postId,
      ) async {
    final response =
    await supabase
        .from('post_likes')
        .select(
      'id',
    )
        .eq(
      'post_id',
      postId,
    );

    return response.length;
  }

  // =========================================================
  // GET COMMENT COUNT
  // =========================================================

  Future<int> getCommentCount(
      String postId,
      ) async {
    final response =
    await supabase
        .from('comments')
        .select(
      'id',
    )
        .eq(
      'post_id',
      postId,
    );

    return response.length;
  }

  // =========================================================
  // GET PREFERRED LANGUAGE
  // =========================================================

  Future<String>
  getPreferredLanguage() async {
    final userId =
    _requireUserId();

    final response =
    await supabase
        .from('profiles')
        .select(
      'preferred_language',
    )
        .eq(
      'id',
      userId,
    )
        .single();

    final language =
    response[
    'preferred_language']
        ?.toString();

    if (language == null ||
        language.isEmpty) {
      return 'en';
    }

    return language;
  }

  // =========================================================
  // TRANSLATE TEXT
  // =========================================================

  Future<String> translateText(
      String text, {
        String? targetLanguage,
      }) async {
    final value =
    text.trim();

    if (value.isEmpty) {
      throw Exception(
        'There is no text to translate.',
      );
    }

    // ---------------------------------------------------------
    // GET USER PREFERRED LANGUAGE
    // ---------------------------------------------------------

    final resolvedTargetLanguage =
        targetLanguage ??
            await getPreferredLanguage();

    // ---------------------------------------------------------
    // CALL SUPABASE EDGE FUNCTION
    // ---------------------------------------------------------

    final response =
    await supabase.functions.invoke(
      'translate-text',
      body: {
        'text':
        value,
        'target':
        resolvedTargetLanguage,
      },
    );

    final dynamic rawData =
        response.data;

    if (rawData == null) {
      throw Exception(
        'Translation service returned no response.',
      );
    }

    // ---------------------------------------------------------
    // CONVERT RESPONSE
    // ---------------------------------------------------------

    Map<String, dynamic>
    data;

    if (rawData is Map) {
      data =
      Map<String, dynamic>.from(
        rawData,
      );
    } else {
      throw Exception(
        'Invalid translation response.',
      );
    }

    // ---------------------------------------------------------
    // HANDLE ERROR
    // ---------------------------------------------------------

    if (data['error'] !=
        null) {
      throw Exception(
        data['error']
            .toString(),
      );
    }

    // ---------------------------------------------------------
    // GET RESULT
    // ---------------------------------------------------------

    final translatedText =
    data['translatedText']
        ?.toString()
        .trim();

    if (translatedText ==
        null ||
        translatedText
            .isEmpty) {
      throw Exception(
        'Unable to translate text.',
      );
    }

    return translatedText;
  }

  // =========================================================
  // SHARE POST
  // =========================================================

  Future<void> sharePost(
      Map<String, dynamic> post,
      ) async {
    final postId =
    post['id']
        ?.toString();

    final content =
        post['content']
            ?.toString() ??
            '';

    if (postId == null ||
        postId.isEmpty) {
      throw Exception(
        'Invalid post.',
      );
    }

    // ---------------------------------------------------------
    // CHECK SHARE SETTING
    // ---------------------------------------------------------

    final allowSharing =
    post['allow_sharing'];

    if (allowSharing ==
        false) {
      throw Exception(
        'Sharing is disabled for this post.',
      );
    }

    final shareText =
        'Check out this travel post on Malaysia GO!\n\n'
        '$content\n\n'
        'malaysiago://post/$postId';

    // ---------------------------------------------------------
    // OPEN NATIVE SHARE SHEET
    // ---------------------------------------------------------

    await SharePlus.instance.share(
      ShareParams(
        title:
        'Malaysia GO Travel Post',
        text:
        shareText,
      ),
    );
  }

  // =========================================================
  // CHECK OWN COMMENT
  // =========================================================

  bool isOwnComment(
      Map<String, dynamic> comment,
      ) {
    final userId =
        currentUserId;

    if (userId == null) {
      return false;
    }

    return comment[
    'user_id']
        ?.toString() ==
        userId;
  }

  // =========================================================
  // CHECK OWN POST
  // =========================================================

  bool isOwnPost(
      Map<String, dynamic> post,
      ) {
    final userId =
        currentUserId;

    if (userId == null) {
      return false;
    }

    return post[
    'user_id']
        ?.toString() ==
        userId;
  }

  // =========================================================
  // GET COUNT FROM SUPABASE COUNT RESPONSE
  // =========================================================

  int getCount(
      dynamic value,
      ) {
    if (value is List &&
        value.isNotEmpty) {
      final first =
          value.first;

      if (first is Map) {
        final count =
        first['count'];

        if (count is int) {
          return count;
        }

        return int.tryParse(
          count?.toString() ??
              '0',
        ) ??
            0;
      }
    }

    return 0;
  }
}