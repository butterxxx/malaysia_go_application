import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../controllers/post_detail_controller.dart';
import 'edit_post_page.dart';

class PostDetailPage extends StatefulWidget {
  final String postId;

  const PostDetailPage({
    super.key,
    required this.postId,
  });

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color textGrey = Color(0xFF75809D);

  final PostDetailController controller = PostDetailController();
  final TextEditingController commentController = TextEditingController();
  final FocusNode commentFocusNode = FocusNode();

  Map<String, dynamic>? post;
  List<Map<String, dynamic>> comments = [];
  Map<String, dynamic>? currentUserProfile;

  bool isLoading = true;
  bool isSubmittingComment = false;
  bool isLikeLoading = false;
  bool isSharing = false;
  bool isPostTranslating = false;

  String? translatedPost;
  String? translatedPostLanguage;
  final Map<String, String> translatedComments = {};
  final Map<String, String> translatedCommentLanguages = {};
  final Set<String> translatingCommentIds = {};

  String preferredLanguage = 'en';

  RealtimeChannel? commentsChannel;
  RealtimeChannel? likesChannel;

  @override
  void initState() {
    super.initState();
    _loadPage();
    _setupRealtime();
  }

  @override
  void dispose() {
    commentController.dispose();
    commentFocusNode.dispose();

    if (commentsChannel != null) {
      Supabase.instance.client.removeChannel(commentsChannel!);
    }

    if (likesChannel != null) {
      Supabase.instance.client.removeChannel(likesChannel!);
    }

    super.dispose();
  }

  // =========================================================
  // LOAD PAGE
  // =========================================================

  Future<void> _loadPage({
    bool showLoader = true,
  }) async {
    if (showLoader && mounted) {
      setState(() {
        isLoading = true;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        controller.getPostById(widget.postId),
        controller.getComments(widget.postId),
        controller.getPreferredLanguage(),
        controller.getCurrentUserProfile(),
      ]);

      if (!mounted) return;

      setState(() {
        post = Map<String, dynamic>.from(
          results[0] as Map,
        );

        comments = List<Map<String, dynamic>>.from(
          results[1] as List,
        );

        preferredLanguage = results[2].toString();

        currentUserProfile = Map<String, dynamic>.from(
          results[3] as Map,
        );

        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    }
  }

  // =========================================================
  // REALTIME
  // =========================================================

  void _setupRealtime() {
    commentsChannel = Supabase.instance.client
        .channel(
      'post-detail-comments-${widget.postId}',
    )
        .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'comments',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'post_id',
        value: widget.postId,
      ),
      callback: (_) async {
        await _refreshComments();
      },
    )
        .subscribe();

    likesChannel = Supabase.instance.client
        .channel(
      'post-detail-likes-${widget.postId}',
    )
        .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'post_likes',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'post_id',
        value: widget.postId,
      ),
      callback: (_) async {
        await _refreshPost();
      },
    )
        .subscribe();
  }

  Future<void> _refreshPost() async {
    try {
      final updated =
      await controller.getPostById(widget.postId);

      if (!mounted) return;

      setState(() {
        post = updated;
      });
    } catch (_) {}
  }

  Future<void> _refreshComments() async {
    try {
      final updated =
      await controller.getComments(widget.postId);

      if (!mounted) return;

      setState(() {
        comments = updated;
      });

      await _refreshPost();
    } catch (_) {}
  }

  // =========================================================
  // LIKE
  // =========================================================

  Future<void> _toggleLike() async {
    if (post == null || isLikeLoading) {
      return;
    }

    setState(() {
      isLikeLoading = true;
    });

    try {
      final liked =
      await controller.toggleLike(widget.postId);

      if (!mounted) return;

      final oldCount =
      controller.getCount(post?['post_likes']);

      setState(() {
        post?['is_liked_by_me'] = liked;

        post?['post_likes'] = [
          {
            'count': liked
                ? oldCount + 1
                : (oldCount > 0 ? oldCount - 1 : 0),
          },
        ];
      });

      await _refreshPost();
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isLikeLoading = false;
        });
      }
    }
  }

  // =========================================================
  // COMMENT
  // =========================================================

  Future<void> _submitComment() async {
    if (isSubmittingComment) {
      return;
    }

    final text =
    commentController.text.trim();

    if (text.isEmpty) {
      return;
    }

    setState(() {
      isSubmittingComment = true;
    });

    try {
      await controller.addComment(
        postId: widget.postId,
        content: text,
      );

      commentController.clear();
      commentFocusNode.unfocus();

      await _refreshComments();
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isSubmittingComment = false;
        });
      }
    }
  }

  Future<void> _confirmDeleteComment(
      Map<String, dynamic> comment,
      ) async {
    final commentId =
    comment['id']?.toString();

    if (commentId == null ||
        commentId.isEmpty) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete Comment?',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          content: const Text(
            'Are you sure you want to delete this comment?',
            style: TextStyle(
              color: textGrey,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: textGrey,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor:
                const Color(0xFFFF4057),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Delete',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) {
      return;
    }

    try {
      await controller.deleteComment(
        commentId,
      );

      translatedComments.remove(
        commentId,
      );

      await _refreshComments();
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    }
  }

  // =========================================================
  // TRANSLATION
  // =========================================================

  Future<void> _translatePostTo(
      String targetLanguage,
      ) async {
    final content =
        post?['content']?.toString() ?? '';

    if (content.trim().isEmpty ||
        isPostTranslating) {
      return;
    }

    setState(() {
      isPostTranslating = true;
    });

    try {
      final translated =
      await controller.translateText(
        content,
        targetLanguage: targetLanguage,
      );

      if (!mounted) return;

      setState(() {
        translatedPost = translated;
        translatedPostLanguage =
            targetLanguage;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isPostTranslating = false;
        });
      }
    }
  }

  Future<void> _translateCommentTo(
      Map<String, dynamic> comment,
      String targetLanguage,
      ) async {
    final commentId =
    comment['id']?.toString();

    if (commentId == null ||
        commentId.isEmpty) {
      return;
    }

    final content =
        comment['content']?.toString() ?? '';

    if (content.trim().isEmpty ||
        translatingCommentIds.contains(
          commentId,
        )) {
      return;
    }

    setState(() {
      translatingCommentIds.add(
        commentId,
      );
    });

    try {
      final translated =
      await controller.translateText(
        content,
        targetLanguage: targetLanguage,
      );

      if (!mounted) return;

      setState(() {
        translatedComments[commentId] =
            translated;

        translatedCommentLanguages[
        commentId] =
            targetLanguage;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          translatingCommentIds.remove(
            commentId,
          );
        });
      }
    }
  }


  // =========================================================
  // EDIT / DELETE OWN POST
  // =========================================================

  bool get _isOwnPost {
    final currentUserId =
        Supabase.instance.client.auth.currentUser?.id;

    final postOwnerId =
    post?['user_id']?.toString();

    return currentUserId != null &&
        postOwnerId != null &&
        currentUserId == postOwnerId;
  }

  Future<void> _editOwnPost() async {
    if (!_isOwnPost) return;

    final bool? updated =
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditPostPage(
          postId: widget.postId,
        ),
      ),
    );

    if (!mounted) return;

    if (updated == true) {
      await _loadPage(
        showLoader: false,
      );

      if (!mounted) return;

      _showMessage(
        'Post updated successfully.',
      );
    }
  }

  Future<void> _deleteOwnPost() async {
    if (!_isOwnPost) return;

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete Post',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          content: const Text(
            'Are you sure you want to delete this post?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style:
              ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor:
                const Color(
                  0xFFE53935,
                ),
                foregroundColor:
                Colors.white,
              ),
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      final currentUserId =
          Supabase.instance.client
              .auth.currentUser?.id;

      if (currentUserId == null) {
        return;
      }

      await Supabase.instance.client
          .from('posts')
          .update({
        'is_deleted': true,
        'deleted_at':
        DateTime.now()
            .toUtc()
            .toIso8601String(),
      })
          .eq(
        'id',
        widget.postId,
      )
          .eq(
        'user_id',
        currentUserId,
      );

      if (!mounted) return;

      Navigator.pop(
        context,
        true,
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    }
  }

  // =========================================================
  // SHARE
  // =========================================================

  Future<void> _sharePost() async {
    if (post == null || isSharing) {
      return;
    }

    setState(() {
      isSharing = true;
    });

    try {
      await controller.sharePost(
        post!,
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        _cleanError(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isSharing = false;
        });
      }
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFF8FAFF),
      body: SafeArea(
        child: isLoading
            ? const Center(
          child:
          CircularProgressIndicator(
            color: primaryBlue,
          ),
        )
            : post == null
            ? _buildPostUnavailable()
            : Column(
          children: [
            _buildHeader(),
            Expanded(
              child:
              RefreshIndicator(
                color: primaryBlue,
                onRefresh: () =>
                    _loadPage(
                      showLoader:
                      false,
                    ),
                child:
                SingleChildScrollView(
                  physics:
                  const AlwaysScrollableScrollPhysics(),
                  padding:
                  const EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      _buildPostCard(),
                      const SizedBox(
                        height: 15,
                      ),
                      _buildCommentsHeader(),
                      const SizedBox(
                        height: 10,
                      ),
                      _buildComments(),
                    ],
                  ),
                ),
              ),
            ),
            if (_commentsAllowed)
              _buildCommentComposer(),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 90,
      width: double.infinity,
      child: Stack(
        children: [
          const Align(
            alignment: Alignment.center,
            child: Text(
              'Post Detail',
              style: TextStyle(
                color: navy,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          Positioned(
            left: 16,
            top: 22,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.07,
                    ),
                    blurRadius: 10,
                    offset: const Offset(
                      0,
                      4,
                    ),
                  ),
                ],
              ),
              child: IconButton(
                onPressed: () {
                  Navigator.maybePop(
                    context,
                  );
                },
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: deepBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // POST CARD
  // =========================================================

  Widget _buildPostCard() {
    final item = post!;

    final profile =
        item['profiles']
        as Map<String, dynamic>? ??
            {};

    final fullName =
        profile['full_name']?.toString() ??
            'Tourist';

    final avatar =
    profile['avatar_url']?.toString();

    final visibility =
        item['visibility']?.toString() ??
            'public';

    final createdAt =
        DateTime.tryParse(
          item['created_at']?.toString() ??
              '',
        ) ??
            DateTime.now();

    final title =
        item['title']?.toString() ?? '';

    final content =
        item['content']?.toString() ?? '';

    final media =
    List<dynamic>.from(
      item['post_media'] as List? ?? [],
    );

    final likeCount =
    controller.getCount(
      item['post_likes'],
    );

    final commentCount =
    controller.getCount(
      item['comments'],
    );

    final isLiked =
        item['is_liked_by_me'] == true;

    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildAvatar(
                avatarUrl: avatar,
                radius: 22,
              ),
              const SizedBox(
                width: 10,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 13,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                    const SizedBox(
                      height: 3,
                    ),
                    Row(
                      children: [
                        Text(
                          '${_formatPostDate(createdAt)} · ',
                          style:
                          const TextStyle(
                            color:
                            textGrey,
                            fontSize:
                            9.5,
                          ),
                        ),
                        Icon(
                          visibility ==
                              'friends'
                              ? Icons
                              .group_rounded
                              : Icons
                              .public_rounded,
                          size: 12,
                          color:
                          textGrey,
                        ),
                        const SizedBox(
                          width: 3,
                        ),
                        Text(
                          visibility ==
                              'friends'
                              ? 'Friends'
                              : 'Public',
                          style:
                          const TextStyle(
                            color:
                            textGrey,
                            fontSize:
                            9.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (_isOwnPost)
                PopupMenuButton<String>(
                  tooltip: 'Post options',
                  color: Colors.white,
                  surfaceTintColor:
                  Colors.white,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: navy,
                    size: 22,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _editOwnPost();
                    } else if (value ==
                        'delete') {
                      _deleteOwnPost();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: navy,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Text(
                            'Edit Post',
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons
                                .delete_outline_rounded,
                            size: 18,
                            color: Colors.red,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Text(
                            'Delete Post',
                            style: TextStyle(
                              color:
                              Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(
            height: 14,
          ),
          if (title.trim().isNotEmpty)
            Text(
              title.trim(),
              style: const TextStyle(
                color: navy,
                fontSize: 19,
                height: 1.35,
                fontWeight:
                FontWeight.w800,
              ),
            ),

          if (title.trim().isNotEmpty)
            const SizedBox(
              height: 8,
            ),

          Text(
            content,
            style: const TextStyle(
              color: Color(0xFF162052),
              fontSize: 13,
              height: 1.55,
            ),
          ),

          if (translatedPost != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                12,
                10,
                12,
                10,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F8FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFDCE8FB),
                ),
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.translate_rounded,
                        size: 14,
                        color: primaryBlue,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Translated to ${_languageName(translatedPostLanguage ?? preferredLanguage)}',
                        style: const TextStyle(
                          color: primaryBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    translatedPost!,
                    style: const TextStyle(
                      color: Color(0xFF162052),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (content.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                top: 8,
              ),
              child: PopupMenuButton<String>(
                enabled: !isPostTranslating,
                tooltip: 'Translate post',
                onSelected: (languageCode) {
                  _translatePostTo(
                    languageCode,
                  );
                },
                itemBuilder: (context) => [
                  _translationMenuItem(
                    'en',
                    'English',
                  ),
                  _translationMenuItem(
                    'ms',
                    'Bahasa Melayu',
                  ),
                  _translationMenuItem(
                    'zh-CN',
                    '简体中文',
                  ),
                  _translationMenuItem(
                    'ta',
                    'Tamil',
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 2,
                  ),
                  child: Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      if (isPostTranslating)
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: primaryBlue,
                          ),
                        )
                      else
                        const Icon(
                          Icons.translate_rounded,
                          size: 15,
                          color: primaryBlue,
                        ),
                      const SizedBox(width: 5),
                      Text(
                        isPostTranslating
                            ? 'Translating...'
                            : 'Translate',
                        style: const TextStyle(
                          color: primaryBlue,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      if (!isPostTranslating)
                        const Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: primaryBlue,
                        ),
                    ],
                  ),
                ),
              ),
            ),

          if (media.isNotEmpty) ...[
            const SizedBox(
              height: 12,
            ),
            _PostDetailMedia(
              media: media,
            ),
          ],
          const SizedBox(
            height: 14,
          ),
          const Divider(
            height: 1,
            color: Color(0xFFE8ECF2),
          ),
          const SizedBox(
            height: 12,
          ),
          Row(
            children: [
              InkWell(
                onTap: isLikeLoading
                    ? null
                    : _toggleLike,
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                child: Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 4,
                    horizontal: 3,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isLiked
                            ? Icons
                            .favorite_rounded
                            : Icons
                            .favorite_border_rounded,
                        size: 19,
                        color: isLiked
                            ? const Color(
                          0xFFFF4057,
                        )
                            : const Color(
                          0xFF66728D,
                        ),
                      ),
                      const SizedBox(
                        width: 5,
                      ),
                      Text(
                        '$likeCount',
                        style:
                        const TextStyle(
                          fontSize: 10,
                          color: navy,
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(
                width: 27,
              ),
              InkWell(
                onTap: _commentsAllowed
                    ? () {
                  commentFocusNode
                      .requestFocus();
                }
                    : null,
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                child: Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 4,
                    horizontal: 3,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons
                            .chat_bubble_outline_rounded,
                        size: 18,
                        color:
                        _commentsAllowed
                            ? const Color(
                          0xFF66728D,
                        )
                            : const Color(
                          0xFFC5CBD8,
                        ),
                      ),
                      const SizedBox(
                        width: 5,
                      ),
                      Text(
                        '$commentCount',
                        style:
                        TextStyle(
                          fontSize: 10,
                          color:
                          _commentsAllowed
                              ? navy
                              : const Color(
                            0xFFC5CBD8,
                          ),
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap:
                !_sharingAllowed ||
                    isSharing
                    ? null
                    : _sharePost,
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                child: Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 4,
                    horizontal: 3,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons
                            .reply_outlined,
                        size: 19,
                        color:
                        _sharingAllowed
                            ? const Color(
                          0xFF66728D,
                        )
                            : const Color(
                          0xFFC5CBD8,
                        ),
                      ),
                      const SizedBox(
                        width: 4,
                      ),
                      Text(
                        isSharing
                            ? 'Sharing...'
                            : 'Share',
                        style:
                        TextStyle(
                          fontSize:
                          10,
                          color:
                          _sharingAllowed
                              ? navy
                              : const Color(
                            0xFFC5CBD8,
                          ),
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!_commentsAllowed)
            const Padding(
              padding:
              EdgeInsets.only(
                top: 11,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons
                        .comments_disabled_outlined,
                    size: 15,
                    color:
                    textGrey,
                  ),
                  SizedBox(
                    width: 5,
                  ),
                  Text(
                    'Comments are disabled for this post.',
                    style:
                    TextStyle(
                      color:
                      textGrey,
                      fontSize:
                      10.5,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // COMMENTS HEADER
  // =========================================================

  Widget _buildCommentsHeader() {
    return Row(
      children: [
        const Text(
          'Comments',
          style: TextStyle(
            color: navy,
            fontSize: 16,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        const SizedBox(
          width: 7,
        ),
        Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color:
            const Color(0xFFE9F1FF),
            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
          child: Text(
            '${comments.length}',
            style: const TextStyle(
              color: primaryBlue,
              fontSize: 10,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // COMMENTS
  // =========================================================

  Widget _buildComments() {
    if (comments.isEmpty) {
      return Container(
        width: double.infinity,
        padding:
        const EdgeInsets.symmetric(
          vertical: 30,
          horizontal: 20,
        ),
        decoration:
        _cardDecoration(),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration:
              const BoxDecoration(
                color:
                Color(0xFFE9F1FF),
                shape:
                BoxShape.circle,
              ),
              child: const Icon(
                Icons
                    .chat_bubble_outline_rounded,
                color: primaryBlue,
                size: 25,
              ),
            ),
            const SizedBox(
              height: 10,
            ),
            const Text(
              'No comments yet',
              style: TextStyle(
                color: navy,
                fontSize: 13,
                fontWeight:
                FontWeight.w700,
              ),
            ),
            const SizedBox(
              height: 4,
            ),
            Text(
              _commentsAllowed
                  ? 'Be the first to leave a comment.'
                  : 'Comments are disabled for this post.',
              textAlign:
              TextAlign.center,
              style: const TextStyle(
                color: textGrey,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: comments
          .map(
            (comment) =>
            _buildCommentCard(
              comment,
            ),
      )
          .toList(),
    );
  }

  Widget _buildCommentCard(
      Map<String, dynamic> comment,
      ) {
    final profile =
        comment['profiles']
        as Map<String, dynamic>? ??
            {};

    final name =
        profile['full_name']?.toString() ??
            'Tourist';

    final avatar =
    profile['avatar_url']?.toString();

    final originalContent =
        comment['content']?.toString() ??
            '';

    final commentId =
        comment['id']?.toString() ?? '';

    final translated =
    translatedComments[commentId];

    final createdAt =
        DateTime.tryParse(
          comment['created_at']
              ?.toString() ??
              '',
        ) ??
            DateTime.now();

    final isOwn =
    controller.isOwnComment(
      comment,
    );

    final isTranslating =
    translatingCommentIds.contains(
      commentId,
    );

    return Container(
      width: double.infinity,
      margin:
      const EdgeInsets.only(
        bottom: 10,
      ),
      padding:
      const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          _buildAvatar(
            avatarUrl: avatar,
            radius: 18,
          ),
          const SizedBox(
            width: 9,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          color: navy,
                          fontSize: 11.5,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                    Text(
                      _formatTimeAgo(
                        createdAt,
                      ),
                      style:
                      const TextStyle(
                        color: textGrey,
                        fontSize: 8.5,
                      ),
                    ),
                    if (isOwn) ...[
                      const SizedBox(
                        width: 3,
                      ),
                      PopupMenuButton<String>(
                        padding:
                        EdgeInsets.zero,
                        constraints:
                        const BoxConstraints(),
                        icon: const Icon(
                          Icons
                              .more_horiz_rounded,
                          color:
                          textGrey,
                          size: 18,
                        ),
                        onSelected:
                            (value) {
                          if (value ==
                              'delete') {
                            _confirmDeleteComment(
                              comment,
                            );
                          }
                        },
                        itemBuilder:
                            (context) => [
                          const PopupMenuItem(
                            value:
                            'delete',
                            child:
                            Row(
                              children: [
                                Icon(
                                  Icons
                                      .delete_outline_rounded,
                                  color:
                                  Color(
                                    0xFFFF4057,
                                  ),
                                  size:
                                  18,
                                ),
                                SizedBox(
                                  width:
                                  8,
                                ),
                                Text(
                                  'Delete Comment',
                                  style:
                                  TextStyle(
                                    color:
                                    Color(
                                      0xFFFF4057,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(
                  height: 5,
                ),
                Text(
                  originalContent,
                  style:
                  const TextStyle(
                    color:
                    Color(
                      0xFF162052,
                    ),
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),

                if (translated != null) ...[
                  const SizedBox(
                    height: 8,
                  ),
                  Container(
                    width:
                    double.infinity,
                    padding:
                    const EdgeInsets
                        .fromLTRB(
                      10,
                      8,
                      10,
                      8,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFF4F8FF,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        10,
                      ),
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFFDCE8FB,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons
                                  .translate_rounded,
                              size: 12,
                              color:
                              primaryBlue,
                            ),
                            const SizedBox(
                              width: 4,
                            ),
                            Text(
                              'Translated to ${_languageName(
                                translatedCommentLanguages[
                                commentId] ??
                                    preferredLanguage,
                              )}',
                              style:
                              const TextStyle(
                                color:
                                primaryBlue,
                                fontSize:
                                9.5,
                                fontWeight:
                                FontWeight
                                    .w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: 6,
                        ),
                        Text(
                          translated,
                          style:
                          const TextStyle(
                            color:
                            Color(
                              0xFF162052,
                            ),
                            fontSize:
                            10.8,
                            height:
                            1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(
                  height: 5,
                ),

                PopupMenuButton<String>(
                  enabled:
                  !isTranslating,
                  tooltip:
                  'Translate comment',
                  onSelected:
                      (languageCode) {
                    _translateCommentTo(
                      comment,
                      languageCode,
                    );
                  },
                  itemBuilder:
                      (context) => [
                    _translationMenuItem(
                      'en',
                      'English',
                    ),
                    _translationMenuItem(
                      'ms',
                      'Bahasa Melayu',
                    ),
                    _translationMenuItem(
                      'zh-CN',
                      '简体中文',
                    ),
                    _translationMenuItem(
                      'ta',
                      'Tamil',
                    ),
                  ],
                  child: Padding(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      vertical: 3,
                      horizontal: 1,
                    ),
                    child: Row(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        if (isTranslating)
                          const SizedBox(
                            width: 11,
                            height: 11,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              1.8,
                              color:
                              primaryBlue,
                            ),
                          )
                        else
                          const Icon(
                            Icons
                                .translate_rounded,
                            size: 13,
                            color:
                            primaryBlue,
                          ),
                        const SizedBox(
                          width: 4,
                        ),
                        Text(
                          isTranslating
                              ? 'Translating...'
                              : 'Translate',
                          style:
                          const TextStyle(
                            color:
                            primaryBlue,
                            fontSize:
                            9.5,
                            fontWeight:
                            FontWeight
                                .w600,
                          ),
                        ),
                        if (!isTranslating) ...[
                          const SizedBox(
                            width: 2,
                          ),
                          const Icon(
                            Icons
                                .arrow_drop_down_rounded,
                            size: 16,
                            color:
                            primaryBlue,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // COMMENT COMPOSER
  // =========================================================

  Widget _buildCommentComposer() {
    final avatar =
    currentUserProfile?[
    'avatar_url']
        ?.toString();

    return Container(
      padding:
      EdgeInsets.fromLTRB(
        14,
        10,
        14,
        10 +
            MediaQuery.of(context)
                .padding
                .bottom,
      ),
      decoration:
      const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color:
            Color(0xFFE8ECF2),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.end,
        children: [
          Padding(
            padding:
            const EdgeInsets.only(
              bottom: 3,
            ),
            child: _buildAvatar(
              avatarUrl: avatar,
              radius: 18,
            ),
          ),
          const SizedBox(
            width: 9,
          ),
          Expanded(
            child: Container(
              constraints:
              const BoxConstraints(
                minHeight: 42,
                maxHeight: 110,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFF4F7FC,
                ),
                borderRadius:
                BorderRadius.circular(
                  20,
                ),
                border: Border.all(
                  color:
                  const Color(
                    0xFFE4E9F2,
                  ),
                ),
              ),
              child: TextField(
                controller:
                commentController,
                focusNode:
                commentFocusNode,
                minLines: 1,
                maxLines: 4,
                textInputAction:
                TextInputAction
                    .newline,
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 12,
                ),
                decoration:
                const InputDecoration(
                  hintText:
                  'Write a comment...',
                  hintStyle:
                  TextStyle(
                    color:
                    Color(
                      0xFF9AA2B8,
                    ),
                    fontSize:
                    11.5,
                  ),
                  border:
                  InputBorder.none,
                  contentPadding:
                  EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(
            width: 8,
          ),
          Material(
            color: isSubmittingComment
                ? const Color(
              0xFF8AB2F8,
            )
                : primaryBlue,
            shape:
            const CircleBorder(),
            child: InkWell(
              onTap:
              isSubmittingComment
                  ? null
                  : _submitComment,
              customBorder:
              const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(
                  child:
                  isSubmittingComment
                      ? const SizedBox(
                    width:
                    17,
                    height:
                    17,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons
                        .send_rounded,
                    color:
                    Colors.white,
                    size: 19,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // HELPERS
  // =========================================================

  bool get _commentsAllowed {
    return post?['allow_comments'] !=
        false;
  }

  bool get _sharingAllowed {
    return post?['allow_sharing'] !=
        false;
  }

  Widget _buildAvatar({
    required String? avatarUrl,
    required double radius,
  }) {
    final hasAvatar =
        avatarUrl != null &&
            avatarUrl.trim().isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor:
      const Color(0xFFEAF3FF),
      backgroundImage: hasAvatar
          ? NetworkImage(
        avatarUrl!,
      )
          : const AssetImage(
        'assets/images/glossy_tiger_explorer_mascot.png',
      ) as ImageProvider,
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(
        18,
      ),
      border: Border.all(
        color:
        const Color(
          0xFFE8ECF2,
        ),
      ),
      boxShadow:
      const [
        BoxShadow(
          color:
          Color(
            0x0D000000,
          ),
          blurRadius: 10,
          offset:
          Offset(
            0,
            3,
          ),
        ),
      ],
    );
  }

  Widget _buildPostUnavailable() {
    return Column(
      children: [
        _buildHeader(),
        const Expanded(
          child: Center(
            child: Padding(
              padding:
              EdgeInsets.all(
                30,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  Icon(
                    Icons
                        .article_outlined,
                    size: 54,
                    color:
                    Color(
                      0xFFB3BCD0,
                    ),
                  ),
                  SizedBox(
                    height: 12,
                  ),
                  Text(
                    'Post is unavailable',
                    style:
                    TextStyle(
                      color: navy,
                      fontSize:
                      16,
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
                  ),
                  SizedBox(
                    height: 5,
                  ),
                  Text(
                    'This post may have been removed or is no longer available.',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      color:
                      textGrey,
                      fontSize:
                      11.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  PopupMenuItem<String> _translationMenuItem(
      String code,
      String label,
      ) {
    final isPreferred =
        preferredLanguage == code;

    return PopupMenuItem<String>(
      value: code,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: navy,
                fontSize: 12,
              ),
            ),
          ),
          if (isPreferred)
            const Icon(
              Icons.check_rounded,
              size: 17,
              color: primaryBlue,
            ),
        ],
      ),
    );
  }

  String _languageName(
      String code,
      ) {
    switch (code) {
      case 'ms':
        return 'Bahasa Melayu';
      case 'zh-CN':
        return '简体中文';
      case 'ta':
        return 'Tamil';
      case 'en':
      default:
        return 'English';
    }
  }

  String _formatPostDate(
      DateTime dateTime,
      ) {
    final local = dateTime.toLocal();

    String twoDigits(int value) =>
        value.toString().padLeft(2, '0');

    return '${local.year}-'
        '${twoDigits(local.month)}-'
        '${twoDigits(local.day)} '
        '${twoDigits(local.hour)}:'
        '${twoDigits(local.minute)}';
  }

  String _formatTimeAgo(
      DateTime dateTime,
      ) {
    final difference =
    DateTime.now().difference(
      dateTime,
    );

    if (difference.inSeconds <
        60) {
      return 'Just now';
    }

    if (difference.inMinutes <
        60) {
      return '${difference.inMinutes}m ago';
    }

    if (difference.inHours <
        24) {
      return '${difference.inHours}h ago';
    }

    if (difference.inDays <
        7) {
      return '${difference.inDays}d ago';
    }

    if (difference.inDays <
        30) {
      return '${difference.inDays ~/ 7}w ago';
    }

    if (difference.inDays <
        365) {
      return '${difference.inDays ~/ 30}mo ago';
    }

    return '${difference.inDays ~/ 365}y ago';
  }

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
          ),
          backgroundColor: isError
              ? const Color(
            0xFFE53935,
          )
              : primaryBlue,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  String _cleanError(
      Object error,
      ) {
    return error
        .toString()
        .replaceFirst(
      'Exception: ',
      '',
    );
  }
}

// ===========================================================
// POST DETAIL MEDIA
// ===========================================================

class _PostDetailMedia
    extends StatelessWidget {
  final List<dynamic> media;

  const _PostDetailMedia({
    required this.media,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    final videos = media
        .where(
          (item) =>
      item['media_type']
          ?.toString()
          .toLowerCase() ==
          'video',
    )
        .toList();

    if (videos.isNotEmpty) {
      return _PostDetailVideo(
        videoUrl:
        videos.first['media_url']
            .toString(),
      );
    }

    final images = media
        .where(
          (item) =>
      item['media_type']
          ?.toString()
          .toLowerCase() ==
          'image',
    )
        .map(
          (item) =>
          item['media_url']
              .toString(),
    )
        .where(
          (url) =>
      url.trim().isNotEmpty,
    )
        .toList();

    if (images.isEmpty) {
      return const SizedBox.shrink();
    }

    if (images.length == 1) {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  _PostDetailPhotoViewer(
                    imageUrls: images,
                    initialIndex: 0,
                  ),
            ),
          );
        },
        child: ClipRRect(
          borderRadius:
          BorderRadius.circular(
            12,
          ),
          child: Image.network(
            images.first,
            width: double.infinity,
            height: 250,
            fit: BoxFit.cover,
            errorBuilder:
                (_, __, ___) {
              return Container(
                height: 220,
                color:
                const Color(
                  0xFFE9EDF5,
                ),
                alignment:
                Alignment.center,
                child:
                const Icon(
                  Icons
                      .broken_image_outlined,
                  size: 38,
                  color:
                  Color(
                    0xFF7D879F,
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics:
      const NeverScrollableScrollPhysics(),
      itemCount: images.length,
      gridDelegate:
      const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1,
      ),
      itemBuilder:
          (context, index) {
        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    _PostDetailPhotoViewer(
                      imageUrls: images,
                      initialIndex:
                      index,
                    ),
              ),
            );
          },
          child: ClipRRect(
            borderRadius:
            BorderRadius.circular(
              9,
            ),
            child:
            Image.network(
              images[index],
              fit: BoxFit.cover,
              errorBuilder:
                  (_, __, ___) {
                return Container(
                  color:
                  const Color(
                    0xFFE9EDF5,
                  ),
                  alignment:
                  Alignment.center,
                  child:
                  const Icon(
                    Icons
                        .broken_image_outlined,
                    color:
                    Color(
                      0xFF7D879F,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

// ===========================================================
// VIDEO
// ===========================================================

class _PostDetailVideo
    extends StatefulWidget {
  final String videoUrl;

  const _PostDetailVideo({
    required this.videoUrl,
  });

  @override
  State<_PostDetailVideo>
  createState() =>
      _PostDetailVideoState();
}

class _PostDetailVideoState
    extends State<_PostDetailVideo> {
  VideoPlayerController? videoController;

  bool initialized = false;
  bool hasError = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final controller =
      VideoPlayerController.networkUrl(
        Uri.parse(
          widget.videoUrl,
        ),
      );

      videoController = controller;

      await controller.initialize();
      await controller.setLooping(
        true,
      );

      if (!mounted) return;

      setState(() {
        initialized = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        hasError = true;
      });
    }
  }

  @override
  void dispose() {
    videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    final controller =
        videoController;

    if (hasError) {
      return Container(
        height: 220,
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFE9EDF5,
          ),
          borderRadius:
          BorderRadius.circular(
            12,
          ),
        ),
        alignment:
        Alignment.center,
        child: const Text(
          'Unable to load video',
        ),
      );
    }

    if (!initialized ||
        controller == null) {
      return Container(
        height: 220,
        decoration:
        BoxDecoration(
          color: Colors.black,
          borderRadius:
          BorderRadius.circular(
            12,
          ),
        ),
        alignment:
        Alignment.center,
        child:
        const CircularProgressIndicator(
          color: Colors.white,
        ),
      );
    }

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        12,
      ),
      child: Container(
        color: Colors.black,
        child: Stack(
          alignment:
          Alignment.center,
          children: [
            AspectRatio(
              aspectRatio:
              controller
                  .value
                  .aspectRatio,
              child: VideoPlayer(
                controller,
              ),
            ),
            Material(
              color:
              const Color(
                0x99000000,
              ),
              shape:
              const CircleBorder(),
              child: InkWell(
                onTap: () async {
                  if (controller
                      .value
                      .isPlaying) {
                    await controller
                        .pause();
                  } else {
                    await controller
                        .play();
                  }

                  if (mounted) {
                    setState(() {});
                  }
                },
                customBorder:
                const CircleBorder(),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: Icon(
                    controller
                        .value
                        .isPlaying
                        ? Icons
                        .pause_rounded
                        : Icons
                        .play_arrow_rounded,
                    color:
                    Colors.white,
                    size: 38,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child:
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          _PostDetailVideoFullscreen(
                            videoUrl:
                            widget
                                .videoUrl,
                          ),
                    ),
                  );
                },
                icon:
                const Icon(
                  Icons
                      .fullscreen_rounded,
                  color:
                  Colors.white,
                  size: 25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostDetailVideoFullscreen
    extends StatefulWidget {
  final String videoUrl;

  const _PostDetailVideoFullscreen({
    required this.videoUrl,
  });

  @override
  State<_PostDetailVideoFullscreen>
  createState() =>
      _PostDetailVideoFullscreenState();
}

class _PostDetailVideoFullscreenState
    extends State<
        _PostDetailVideoFullscreen> {
  VideoPlayerController? controller;
  bool initialized = false;
  bool hasError = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final value =
      VideoPlayerController.networkUrl(
        Uri.parse(
          widget.videoUrl,
        ),
      );

      controller = value;

      await value.initialize();
      await value.setLooping(
        true,
      );
      await value.play();

      if (!mounted) return;

      setState(() {
        initialized = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        hasError = true;
      });
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: hasError
                  ? const Text(
                'Unable to load video',
                style: TextStyle(
                  color:
                  Colors.white,
                ),
              )
                  : !initialized ||
                  controller ==
                      null
                  ? const CircularProgressIndicator(
                color:
                Colors.white,
              )
                  : GestureDetector(
                onTap:
                    () async {
                  final value =
                  controller!;

                  if (value
                      .value
                      .isPlaying) {
                    await value
                        .pause();
                  } else {
                    await value
                        .play();
                  }

                  if (mounted) {
                    setState(
                          () {},
                    );
                  }
                },
                child:
                AspectRatio(
                  aspectRatio:
                  controller!
                      .value
                      .aspectRatio,
                  child:
                  VideoPlayer(
                    controller!,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child:
              IconButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                  );
                },
                icon:
                const Icon(
                  Icons.close_rounded,
                  color:
                  Colors.white,
                  size: 30,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================
// PHOTO VIEWER
// ===========================================================

class _PostDetailPhotoViewer
    extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  const _PostDetailPhotoViewer({
    required this.imageUrls,
    required this.initialIndex,
  });

  @override
  State<_PostDetailPhotoViewer>
  createState() =>
      _PostDetailPhotoViewerState();
}

class _PostDetailPhotoViewerState
    extends State<
        _PostDetailPhotoViewer> {
  late final PageController
  pageController;

  late int currentIndex;

  @override
  void initState() {
    super.initState();

    currentIndex =
        widget.initialIndex;

    pageController =
        PageController(
          initialPage:
          widget.initialIndex,
        );
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller:
              pageController,
              itemCount:
              widget
                  .imageUrls
                  .length,
              onPageChanged:
                  (index) {
                setState(() {
                  currentIndex =
                      index;
                });
              },
              itemBuilder:
                  (context, index) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child:
                    Image.network(
                      widget.imageUrls[
                      index],
                      width:
                      double.infinity,
                      fit:
                      BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 8,
              left: 8,
              child:
              IconButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                  );
                },
                icon:
                const Icon(
                  Icons.close_rounded,
                  color:
                  Colors.white,
                  size: 30,
                ),
              ),
            ),
            Positioned(
              top: 18,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  '${currentIndex + 1} / ${widget.imageUrls.length}',
                  style:
                  const TextStyle(
                    color:
                    Colors.white,
                    fontWeight:
                    FontWeight
                        .w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}