import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../controllers/post_detail_controller.dart';
import '../services/preference_service.dart';

import '../widgets/bottom_navbar.dart';
import 'create_post_page.dart';
import 'my_posts_page.dart';
import 'travel_qna_page.dart';
import 'friends_page.dart';
import 'post_detail_page.dart';
import 'edit_post_page.dart';
import 'notifications_page.dart';
import 'travel_wishlist_page.dart';

class CommunityHomePage
    extends StatefulWidget {
  const CommunityHomePage({
    super.key,
  });

  @override
  State<CommunityHomePage>
  createState() =>
      _CommunityHomePageState();
}

class _CommunityHomePageState
    extends State<CommunityHomePage> {
  final SupabaseClient supabase =
      Supabase.instance.client;

  final PostDetailController postDetailController =
  PostDetailController();

  static const Color navy =
  Color(0xFF07156B);

  static const Color primaryBlue =
  Color(0xFF1267F4);

  static const Color textGrey =
  Color(0xFF6D7895);

  int selectedTab = 0;

  String selectedFilter = 'All';

  final List<String> filterOptions = [
    'All',
    'Most Like',
    'Latest',
  ];

  final List<String> feedTabs = [
    'For You',
    'Friends',
    'Nearby',
    'Liked Posts',
  ];

  late Future<
      List<Map<String, dynamic>>>
  _postsFuture;

  final TextEditingController
  _searchController =
  TextEditingController();

  final FocusNode
  _searchFocusNode =
  FocusNode();

  bool _isSearchingPosts = false;

  String _searchKeyword = '';

  Timer? _searchDebounce;

  late Future<
      List<Map<String, dynamic>>>
  _searchPostsFuture;

  int _unreadNotificationCount = 0;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _postsFuture =
        _loadPosts();

    _searchPostsFuture =
        Future.value(
          <Map<String, dynamic>>[],
        );

    _loadUnreadNotificationCount();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,

      resizeToAvoidBottomInset:
      false,

      extendBody: true,

      body: SafeArea(
        bottom: false,

        child: Stack(
          children: [
            Positioned.fill(
              child:
              RefreshIndicator(
                color:
                primaryBlue,

                onRefresh:
                _refreshPage,

                child:
                SingleChildScrollView(
                  physics:
                  const AlwaysScrollableScrollPhysics(),

                  padding:
                  const EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    120,
                  ),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,

                    children: [
                      _buildHeader(),

                      if (_isSearchingPosts) ...[
                        const SizedBox(
                          height: 2,
                        ),

                        _buildSearchPostFeed(),
                      ] else ...[
                        Transform.translate(
                          offset:
                          const Offset(
                            0,
                            -18,
                          ),

                          child:
                          _buildQuickActions(),
                        ),

                        Transform.translate(
                          offset:
                          const Offset(
                            0,
                            -8,
                          ),

                          child:
                          _buildCreatePostBox(),
                        ),

                        _buildFeedTabs(),

                        const SizedBox(
                          height: 5,
                        ),

                        _buildPostFeed(),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            const Align(
              alignment:
              Alignment.bottomCenter,

              child:
              MalaysiaGoBottomNavBar(
                currentIndex: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NOTIFICATION BADGE
  // =========================================================

  Future<void> _loadUnreadNotificationCount() async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() {
          _unreadNotificationCount = 0;
        });
      }

      return;
    }

    try {
      final rows =
      await supabase
          .from('notifications')
          .select(
        'id',
      )
          .eq(
        'recipient_user_id',
        user.id,
      )
          .eq(
        'is_read',
        false,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _unreadNotificationCount =
            rows.length;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _unreadNotificationCount = 0;
      });
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const NotificationsPage(),
      ),
    );

    if (!mounted) {
      return;
    }

    await _loadUnreadNotificationCount();
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> _refreshPage() async {
    final newFuture =
    _loadPosts();

    setState(() {
      _postsFuture =
          newFuture;
    });

    await newFuture;

    await _loadUnreadNotificationCount();
  }

  // =========================================================
  // OPEN POST DETAIL
  // =========================================================

  Future<void> _openPostDetail(
      String postId,
      ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PostDetailPage(
              postId: postId,
            ),
      ),
    );

    if (!mounted) return;

    await _refreshPage();
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showCommunityMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior:
          SnackBarBehavior.floating,
          backgroundColor:
          isError
              ? const Color(
            0xFFE53935,
          )
              : primaryBlue,
        ),
      );
  }

  // =========================================================
  // EDIT OWN POST
  // =========================================================

  Future<void> _editPost(
      Map<String, dynamic> post,
      ) async {
    final user = supabase.auth.currentUser;

    if (user == null ||
        post['user_id']?.toString() != user.id) {
      return;
    }

    final postId = post['id']?.toString();

    if (postId == null || postId.isEmpty) {
      return;
    }

    final bool? updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditPostPage(
          postId: postId,
        ),
      ),
    );

    if (!mounted) return;

    if (updated == true) {
      _showCommunityMessage(
        'Post updated successfully.',
      );

      await _refreshPage();
    }
  }

  // =========================================================
  // DELETE OWN POST
  // =========================================================

  Future<void> _deletePost(
      Map<String, dynamic> post,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null ||
        post['user_id']?.toString() !=
            user.id) {
      return;
    }

    final postId =
    post['id']?.toString();

    if (postId == null ||
        postId.isEmpty) {
      return;
    }

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor:
          Colors.white,
          surfaceTintColor:
          Colors.white,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
          title:
          const Text(
            'Delete Post',
            style:
            TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          content:
          const Text(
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
              child:
              const Text(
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
              child:
              const Text(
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
      final updatedRows =
      await supabase
          .from('posts')
          .update({
        'is_deleted': true,
        'deleted_at':
        DateTime.now()
            .toUtc()
            .toIso8601String(),
        'updated_at':
        DateTime.now()
            .toUtc()
            .toIso8601String(),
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
      )
          .select(
        'id',
      );

      if ((updatedRows as List).isEmpty) {
        throw Exception(
          'Unable to delete this post.',
        );
      }

      _showCommunityMessage(
        'Post deleted successfully.',
      );

      await _refreshPage();
    } catch (error) {
      _showCommunityMessage(
        error
            .toString()
            .replaceFirst(
          'Exception: ',
          '',
        ),
        isError: true,
      );
    }
  }

  // =========================================================
  // SHARE POST
  // =========================================================

  Future<void> _sharePost(
      Map<String, dynamic> post,
      ) async {
    try {
      await postDetailController
          .sharePost(
        post,
      );
    } catch (error) {
      _showCommunityMessage(
        error
            .toString()
            .replaceFirst(
          'Exception: ',
          '',
        ),
        isError: true,
      );
    }
  }

  // =========================================================
  // ATTACH LIKE STATE
  // =========================================================

  Future<void> _attachLikedState(
      List<Map<String, dynamic>> posts,
      String userId,
      ) async {
    if (posts.isEmpty) {
      return;
    }

    final postIds =
    posts
        .map(
          (post) =>
          post['id']
              ?.toString(),
    )
        .whereType<String>()
        .where(
          (id) =>
      id.isNotEmpty,
    )
        .toList();

    if (postIds.isEmpty) {
      return;
    }

    final rows =
    await supabase
        .from(
      'post_likes',
    )
        .select(
      'post_id',
    )
        .eq(
      'user_id',
      userId,
    )
        .inFilter(
      'post_id',
      postIds,
    );

    final likedIds =
    rows
        .map(
          (row) =>
          row['post_id']
              ?.toString(),
    )
        .whereType<String>()
        .toSet();

    for (final post
    in posts) {
      post[
      'is_liked_by_me'] =
          likedIds.contains(
            post['id']
                ?.toString(),
          );
    }
  }

  // =========================================================
  // OPEN CREATE POST
  // =========================================================

  Future<void>
  _openCreatePost() async {
    final bool? created =
    await Navigator.push<bool>(
      context,

      MaterialPageRoute(
        builder: (_) =>
        const CreatePostPage(),
      ),
    );

    if (!mounted) return;

    if (created == true) {
      await _refreshPage();
    }
  }

  // =========================================================
  // POST SEARCH
  // =========================================================

  void _openPostSearch() {
    setState(() {
      _isSearchingPosts = true;
    });

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) {
        if (!mounted) return;

        _searchFocusNode
            .requestFocus();
      },
    );
  }

  void _closePostSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();

    setState(() {
      _isSearchingPosts = false;
      _searchKeyword = '';

      _searchPostsFuture =
          Future.value(
            <Map<String, dynamic>>[],
          );
    });
  }

  void _clearPostSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();

    setState(() {
      _searchKeyword = '';

      _searchPostsFuture =
          Future.value(
            <Map<String, dynamic>>[],
          );
    });

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) {
        if (!mounted) return;

        _searchFocusNode
            .requestFocus();
      },
    );
  }

  void _onPostSearchChanged(
      String value,
      ) {
    _searchDebounce?.cancel();

    final keyword =
    value.trim();

    if (keyword.isEmpty) {
      setState(() {
        _searchKeyword = '';

        _searchPostsFuture =
            Future.value(
              <Map<String, dynamic>>[],
            );
      });

      return;
    }

    // Small delay so Supabase is not queried on every single keystroke.
    _searchDebounce =
        Timer(
          const Duration(
            milliseconds: 350,
          ),
              () {
            if (!mounted) return;

            final future =
            _searchPostsByTitle(
              keyword,
            );

            setState(() {
              _searchKeyword =
                  keyword;

              _searchPostsFuture =
                  future;
            });
          },
        );
  }

  Future<void> _performPostSearch(
      String rawKeyword,
      ) async {
    _searchDebounce?.cancel();

    final keyword =
    rawKeyword.trim();

    if (keyword.isEmpty) {
      _clearPostSearch();
      return;
    }

    final future =
    _searchPostsByTitle(
      keyword,
    );

    setState(() {
      _searchKeyword =
          keyword;

      _searchPostsFuture =
          future;
    });

    await future;
  }

  Future<List<Map<String, dynamic>>>
  _searchPostsByTitle(
      String keyword,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      return [];
    }

    final cleanKeyword =
    keyword.trim();

    if (cleanKeyword.isEmpty) {
      return [];
    }

    // ---------------------------------------------------------
    // LOAD FRIEND IDS
    // ---------------------------------------------------------

    final friendshipRows1 =
    await supabase
        .from('friendships')
        .select(
      'user_id_2',
    )
        .eq(
      'user_id_1',
      user.id,
    );

    final friendshipRows2 =
    await supabase
        .from('friendships')
        .select(
      'user_id_1',
    )
        .eq(
      'user_id_2',
      user.id,
    );

    final Set<String>
    friendIds = {};

    for (final row
    in friendshipRows1) {
      final id =
      row['user_id_2']
          ?.toString();

      if (id != null &&
          id.isNotEmpty) {
        friendIds.add(id);
      }
    }

    for (final row
    in friendshipRows2) {
      final id =
      row['user_id_1']
          ?.toString();

      if (id != null &&
          id.isNotEmpty) {
        friendIds.add(id);
      }
    }

    // ---------------------------------------------------------
    // SEARCH PUBLIC POSTS BY TITLE
    // ---------------------------------------------------------

    final publicResponse =
    await supabase
        .from('posts')
        .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          created_at,
          latitude,
          longitude,
          location_name,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
        ''')
        .eq(
      'status',
      'published',
    )
        .eq(
      'is_deleted',
      false,
    )
        .eq(
      'visibility',
      'public',
    )
        .ilike(
      'title',
      '%$cleanKeyword%',
    )
        .order(
      'created_at',
      ascending: false,
    );

    final List<Map<String, dynamic>>
    posts =
    List<Map<String, dynamic>>.from(
      publicResponse,
    );

    // ---------------------------------------------------------
    // SEARCH FRIEND-ONLY POSTS BY TITLE
    // ---------------------------------------------------------

    if (friendIds.isNotEmpty) {
      final friendsResponse =
      await supabase
          .from('posts')
          .select('''
            id,
            user_id,
            title,
            content,
            visibility,
            created_at,
            latitude,
            longitude,
            location_name,
            allow_comments,
            allow_sharing,
            profiles(
              full_name,
              avatar_url
            ),
            post_media(
              id,
              media_url,
              media_type,
              created_at
            ),
            post_likes(count),
            comments(count)
          ''')
          .eq(
        'status',
        'published',
      )
          .eq(
        'is_deleted',
        false,
      )
          .eq(
        'visibility',
        'friends',
      )
          .inFilter(
        'user_id',
        friendIds.toList(),
      )
          .ilike(
        'title',
        '%$cleanKeyword%',
      )
          .order(
        'created_at',
        ascending: false,
      );

      posts.addAll(
        List<Map<String, dynamic>>.from(
          friendsResponse,
        ),
      );
    }

    // ---------------------------------------------------------
    // INCLUDE CURRENT USER'S OWN FRIEND-ONLY POSTS
    // ---------------------------------------------------------

    final myFriendsOnlyResponse =
    await supabase
        .from('posts')
        .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          created_at,
          latitude,
          longitude,
          location_name,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
        ''')
        .eq(
      'status',
      'published',
    )
        .eq(
      'is_deleted',
      false,
    )
        .eq(
      'visibility',
      'friends',
    )
        .eq(
      'user_id',
      user.id,
    )
        .ilike(
      'title',
      '%$cleanKeyword%',
    )
        .order(
      'created_at',
      ascending: false,
    );

    posts.addAll(
      List<Map<String, dynamic>>.from(
        myFriendsOnlyResponse,
      ),
    );

    // ---------------------------------------------------------
    // REMOVE DUPLICATES
    // ---------------------------------------------------------

    final Map<String, Map<String, dynamic>>
    uniquePosts = {};

    for (final post in posts) {
      final id =
      post['id']
          ?.toString();

      if (id == null ||
          id.isEmpty) {
        continue;
      }

      uniquePosts[id] =
          post;
    }

    final result =
    uniquePosts.values.toList();

    // Search results are already matched by post title.
    // Rank the matched posts by engagement:
    // more likes first, then newer posts when likes are equal.
    result.sort(
          (a, b) {
        final int aLikes =
        _getPostLikeCount(
          a,
        );

        final int bLikes =
        _getPostLikeCount(
          b,
        );

        final int likeCompare =
        bLikes.compareTo(
          aLikes,
        );

        if (likeCompare != 0) {
          return likeCompare;
        }

        return _getPostCreatedAt(
          b,
        ).compareTo(
          _getPostCreatedAt(
            a,
          ),
        );
      },
    );

    await _attachLikedState(
      result,
      user.id,
    );

    return result;
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 165,

      child: Stack(
        clipBehavior:
        Clip.none,

        children: [
          // =====================================================
          // BACK / UP BUTTON
          // Same design used in Q&A and Friends pages.
          // =====================================================
          Positioned(
            left: 0,
            top: 0,

            child: Container(
              width: 46,
              height: 46,

              decoration:
              BoxDecoration(
                color:
                Colors.white,

                shape:
                BoxShape.circle,

                boxShadow: [
                  BoxShadow(
                    color:
                    Colors.black
                        .withValues(
                      alpha: 0.07,
                    ),

                    blurRadius:
                    10,

                    offset:
                    const Offset(
                      0,
                      4,
                    ),
                  ),
                ],
              ),

              child:
              IconButton(
                onPressed:
                    () =>
                    Navigator.maybePop(
                      context,
                    ),

                icon:
                const Icon(
                  Icons.arrow_back_rounded,

                  color:
                  Color(
                    0xFF064A86,
                  ),
                ),
              ),
            ),
          ),

          const Positioned(
            left: 7,
            top: 52,

            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,

              children: [
                Text(
                  'Community✨',

                  style:
                  TextStyle(
                    fontSize: 25,
                    fontWeight:
                    FontWeight
                        .w800,
                    color: navy,
                  ),
                ),

                SizedBox(
                  height: 7,
                ),

                Text(
                  'Share experiences, ask questions,\n'
                      'and discover with fellow explorers!',

                  style:
                  TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color:
                    textGrey,
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: -7,
            bottom: -4,

            child: Image.asset(
              'assets/images/tiger_community.png',

              width: 147,
              height: 130,

              fit:
              BoxFit.contain,

              errorBuilder:
                  (
                  _,
                  __,
                  ___,
                  ) {
                return const SizedBox
                    .shrink();
              },
            ),
          ),

          if (!_isSearchingPosts)
            Positioned(
              right: 51,
              top: 0,

              child:
              _circleHeaderButton(
                icon:
                Icons.search_rounded,

                onTap:
                _openPostSearch,
              ),
            ),

          if (_isSearchingPosts)
            Positioned(
              left: 58,
              right: 51,
              top: 0,

              child:
              AnimatedContainer(
                duration:
                const Duration(
                  milliseconds: 200,
                ),

                height: 46,

                decoration:
                BoxDecoration(
                  color:
                  Colors.white,

                  borderRadius:
                  BorderRadius.circular(
                    24,
                  ),

                  border:
                  Border.all(
                    color:
                    const Color(
                      0xFFE7EBF3,
                    ),
                  ),

                  boxShadow:
                  const [
                    BoxShadow(
                      color:
                      Color(
                        0x10000000,
                      ),

                      blurRadius:
                      10,

                      offset:
                      Offset(
                        0,
                        4,
                      ),
                    ),
                  ],
                ),

                child:
                TextField(
                  controller:
                  _searchController,

                  focusNode:
                  _searchFocusNode,

                  textInputAction:
                  TextInputAction.search,

                  onSubmitted:
                  _performPostSearch,

                  style:
                  const TextStyle(
                    color:
                    navy,

                    fontSize:
                    12,
                  ),

                  decoration:
                  InputDecoration(
                    hintText:
                    'Search posts...',

                    hintStyle:
                    const TextStyle(
                      color:
                      Color(
                        0xFF9AA4B8,
                      ),

                      fontSize:
                      11,
                    ),

                    border:
                    InputBorder.none,

                    isDense:
                    true,

                    contentPadding:
                    const EdgeInsets
                        .symmetric(
                      vertical:
                      14,
                    ),

                    prefixIcon:
                    const Icon(
                      Icons.search_rounded,

                      color:
                      primaryBlue,

                      size:
                      20,
                    ),

                    suffixIcon:
                    IconButton(
                      tooltip:
                      _searchController
                          .text
                          .trim()
                          .isEmpty
                          ? 'Close search'
                          : 'Clear search',

                      onPressed:
                          () {
                        if (_searchController
                            .text
                            .trim()
                            .isEmpty) {
                          _closePostSearch();
                        } else {
                          _clearPostSearch();
                        }
                      },

                      icon:
                      const Icon(
                        Icons.close_rounded,

                        color:
                        textGrey,

                        size:
                        19,
                      ),
                    ),
                  ),

                  onChanged:
                      (value) {
                    setState(() {});

                    _onPostSearchChanged(
                      value,
                    );
                  },
                ),
              ),
            ),

          Positioned(
            right: 0,
            top: 0,

            child: Stack(
              clipBehavior:
              Clip.none,

              children: [
                _circleHeaderButton(
                  icon:
                  Icons.notifications_none_rounded,

                  onTap:
                  _openNotifications,
                ),

                if (_unreadNotificationCount > 0)
                  Positioned(
                    right: -2,
                    top: -4,

                    child: Container(
                      constraints:
                      const BoxConstraints(
                        minWidth: 19,
                        minHeight: 19,
                      ),

                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 5,
                      ),

                      alignment:
                      Alignment.center,

                      decoration:
                      const BoxDecoration(
                        color:
                        Color(
                          0xFFFF4048,
                        ),

                        shape:
                        BoxShape.circle,
                      ),

                      child:
                      Text(
                        _unreadNotificationCount >
                            99
                            ? '99+'
                            : '$_unreadNotificationCount',

                        style:
                        const TextStyle(
                          color:
                          Colors.white,

                          fontSize: 9,

                          fontWeight:
                          FontWeight.w800,
                        ),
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

  Widget _circleHeaderButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 2,

      shape:
      const CircleBorder(),

      child: InkWell(
        onTap: onTap,

        customBorder:
        const CircleBorder(),

        child: SizedBox(
          width: 42,
          height: 42,

          child: Icon(
            icon,
            size: 22,
            color: navy,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // QUICK ACTIONS
  // =========================================================

  Widget _buildQuickActions() {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.symmetric(
        vertical: 16,
        horizontal: 4,
      ),

      decoration:
      _cardDecoration(),

      child: Row(
        children: [
          Expanded(
            child: _quickAction(
              title: 'Friends',

              icon:
              Icons.groups_rounded,

              iconColor:
              const Color(
                0xFF9B5DE5,
              ),

              background:
              const Color(
                0xFFF0E5FF,
              ),

              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                    const FriendsPage(),
                  ),
                );

                if (!mounted) return;

                await _refreshPage();
              },
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title: 'Q&A',

              icon: Icons.chat_bubble_rounded,

              iconColor: const Color(
                0xFF1689F8,
              ),

              background: const Color(
                0xFFE4F1FF,
              ),

              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TravelQnaPage(),
                  ),
                );

                if (!mounted) return;

                await _refreshPage();
              },
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title: 'My Posts',

              icon:
              Icons.article_rounded,

              iconColor:
              const Color(
                0xFFFFB000,
              ),

              background:
              const Color(
                0xFFFFF1C9,
              ),

              onTap: () async {
                await Navigator.push(
                  context,

                  MaterialPageRoute(
                    builder: (_) =>
                    const MyPostsPage(),
                  ),
                );

                if (!mounted) return;

                await _refreshPage();
              },
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title:
              'Travel Wishlist',

              icon:
              Icons.bookmark_rounded,

              iconColor:
              const Color(
                0xFF39C76B,
              ),

              background:
              const Color(
                0xFFE1F8E9,
              ),

              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TravelWishlistPage(),
                  ),
                );

                if (!mounted) return;

                await _refreshPage();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionDivider() {
    return Container(
      width: 1,
      height: 60,

      color:
      const Color(
        0xFFE7EBF3,
      ),
    );
  }

  Widget _quickAction({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Color background,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,

      borderRadius:
      BorderRadius.circular(
        16,
      ),

      child: Column(
        mainAxisSize:
        MainAxisSize.min,

        children: [
          Container(
            width: 47,
            height: 47,

            decoration:
            BoxDecoration(
              color: background,

              borderRadius:
              BorderRadius
                  .circular(
                15,
              ),
            ),

            child: Icon(
              icon,
              size: 27,
              color:
              iconColor,
            ),
          ),

          const SizedBox(
            height: 7,
          ),

          Text(
            title,

            maxLines: 1,

            overflow:
            TextOverflow
                .ellipsis,

            textAlign:
            TextAlign.center,

            style:
            const TextStyle(
              fontSize: 10,
              fontWeight:
              FontWeight
                  .w700,
              color: navy,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CREATE POST BOX
  // =========================================================

  Widget _buildCreatePostBox() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openCreatePost,
        borderRadius: BorderRadius.circular(
          20,
        ),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            16,
            15,
            14,
            15,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(
                  0xFFEAF3FF,
                ),
                Color(
                  0xFFF3F0FF,
                ),
              ],
            ),
            borderRadius: BorderRadius.circular(
              20,
            ),
            border: Border.all(
              color: const Color(
                0xFFDDE7F6,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: 0.035,
                ),
                blurRadius: 12,
                offset: const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(
                    15,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withValues(
                        alpha: 0.10,
                      ),
                      blurRadius: 10,
                      offset: const Offset(
                        0,
                        3,
                      ),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: primaryBlue,
                  size: 28,
                ),
              ),

              const SizedBox(
                width: 13,
              ),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Create New Post',
                      style: TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    SizedBox(
                      height: 4,
                    ),

                    Text(
                      'Share your travel moments with the community',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 10.5,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }


  // =========================================================
  // TABS
  // =========================================================

  Widget _buildFeedTabs() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.stretch,

      children: [
        Row(
          children:
          List.generate(
            feedTabs.length,

                (index) {
              final selected =
                  selectedTab ==
                      index;

              return Expanded(
                child: InkWell(
                  onTap: () async {
                    if (selectedTab ==
                        index) {
                      return;
                    }

                    setState(() {
                      selectedTab =
                          index;

                      _postsFuture =
                          _loadPosts();
                    });

                    await _postsFuture;
                  },

                  child: Column(
                    children: [
                      Padding(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          vertical:
                          9,
                        ),

                        child:
                        Text(
                          feedTabs[
                          index],

                          maxLines: 1,

                          overflow:
                          TextOverflow
                              .ellipsis,

                          style:
                          TextStyle(
                            fontSize:
                            10.2,

                            fontWeight:
                            selected
                                ? FontWeight.w700
                                : FontWeight.w500,

                            color:
                            selected
                                ? primaryBlue
                                : textGrey,
                          ),
                        ),
                      ),

                      Container(
                        height:
                        2.5,

                        decoration:
                        BoxDecoration(
                          color:
                          selected
                              ? primaryBlue
                              : Colors.transparent,

                          borderRadius:
                          BorderRadius.circular(
                            10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(
          height: 7,
        ),

        Align(
          alignment:
          Alignment.centerRight,

          child:
          PopupMenuButton<String>(
            initialValue:
            selectedFilter,

            color:
            Colors.white,

            surfaceTintColor:
            Colors.white,

            elevation: 6,

            constraints:
            const BoxConstraints(
              minWidth: 118,
              maxWidth: 138,
            ),

            shadowColor:
            const Color(
              0x22000000,
            ),

            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                18,
              ),

              side:
              const BorderSide(
                color:
                Color(
                  0xFFE7EBF3,
                ),
              ),
            ),

            onSelected:
                (value) async {
              if (selectedFilter ==
                  value) {
                return;
              }

              setState(() {
                selectedFilter =
                    value;

                _postsFuture =
                    _loadPosts();
              });

              await _postsFuture;
            },

            itemBuilder:
                (context) {
              return filterOptions
                  .map(
                    (filter) {
                  final bool
                  isSelected =
                      selectedFilter ==
                          filter;

                  return PopupMenuItem<String>(
                    value:
                    filter,

                    height:
                    38,

                    padding:
                    EdgeInsets.zero,

                    child:
                    Container(
                      width:
                      double.infinity,

                      height:
                      38,

                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal:
                        12,
                      ),

                      decoration:
                      BoxDecoration(
                        color:
                        isSelected
                            ? const Color(
                          0xFFDCEEFF,
                        )
                            : Colors.white,
                      ),

                      child:
                      Row(
                        children: [
                          Expanded(
                            child:
                            Text(
                              filter,

                              style:
                              TextStyle(
                                color:
                                isSelected
                                    ? const Color(
                                  0xFF1267F4,
                                )
                                    : navy,

                                fontSize:
                                12,

                                fontWeight:
                                isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),

                          if (isSelected)
                            const Icon(
                              Icons
                                  .check_rounded,

                              size:
                              15,

                              color:
                              primaryBlue,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              )
                  .toList();
            },

            child:
            Container(
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                10,
                vertical: 6,
              ),

              decoration:
              BoxDecoration(
                color:
                Colors.white,

                borderRadius:
                BorderRadius
                    .circular(
                  18,
                ),

                border:
                Border.all(
                  color:
                  const Color(
                    0xFFE7EBF3,
                  ),
                ),
              ),

              child:
              Row(
                mainAxisSize:
                MainAxisSize.min,

                children: [
                  const Icon(
                    Icons
                        .filter_alt_outlined,

                    size: 15,

                    color:
                    primaryBlue,
                  ),

                  const SizedBox(
                    width: 3,
                  ),

                  Text(
                    selectedFilter,

                    style:
                    const TextStyle(
                      fontSize:
                      10,

                      fontWeight:
                      FontWeight
                          .w600,

                      color:
                      navy,
                    ),
                  ),

                  const SizedBox(
                    width: 2,
                  ),

                  const Icon(
                    Icons
                        .arrow_drop_down_rounded,

                    size: 16,

                    color:
                    navy,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }


  // =========================================================
  // SEARCH POST FEED
  // =========================================================

  Widget _buildSearchPostFeed() {
    if (_searchKeyword.isEmpty) {
      return Padding(
        padding:
        const EdgeInsets.fromLTRB(
          12,
          18,
          12,
          40,
        ),

        child:
        Center(
          child:
          Column(
            mainAxisSize:
            MainAxisSize.min,

            children: [
              const Icon(
                Icons.search_rounded,

                size: 48,

                color:
                Color(
                  0xFFB6C1D4,
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              const Text(
                'Search Community Posts',

                textAlign:
                TextAlign.center,

                style:
                TextStyle(
                  color:
                  navy,

                  fontSize: 15,

                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 6,
              ),

              const Text(
                'Start typing a post title to see matching posts.',

                textAlign:
                TextAlign.center,

                style:
                TextStyle(
                  color:
                  textGrey,

                  fontSize: 10.5,

                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<
        List<Map<String, dynamic>>>(
      future:
      _searchPostsFuture,

      builder:
          (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Padding(
            padding:
            EdgeInsets.symmetric(
              vertical: 55,
            ),

            child:
            Center(
              child:
              CircularProgressIndicator(
                color:
                primaryBlue,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding:
            const EdgeInsets.symmetric(
              vertical: 45,
              horizontal: 18,
            ),

            child:
            Center(
              child:
              Text(
                'Unable to search posts.\n'
                    '${snapshot.error}',

                textAlign:
                TextAlign.center,

                style:
                const TextStyle(
                  color:
                  textGrey,

                  fontSize: 11,
                ),
              ),
            ),
          );
        }

        final posts =
            snapshot.data ??
                <Map<String, dynamic>>[];

        if (posts.isEmpty) {
          return Padding(
            padding:
            const EdgeInsets.fromLTRB(
              12,
              24,
              12,
              45,
            ),

            child:
            Center(
              child:
              Column(
                mainAxisSize:
                MainAxisSize.min,

                children: [
                  const Icon(
                    Icons.article_outlined,

                    size: 50,

                    color:
                    Color(
                      0xFFB6C1D4,
                    ),
                  ),

                  const SizedBox(
                    height: 12,
                  ),

                  Text(
                    'No posts found for '
                        '"$_searchKeyword".',

                    textAlign:
                    TextAlign.center,

                    style:
                    const TextStyle(
                      color:
                      navy,

                      fontSize: 13,

                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  const Text(
                    'Try another post title.',

                    textAlign:
                    TextAlign.center,

                    style:
                    TextStyle(
                      color:
                      textGrey,

                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Padding(
              padding:
              const EdgeInsets.fromLTRB(
                2,
                4,
                2,
                12,
              ),

              child:
              Row(
                children: [
                  const Text(
                    'Search Results',

                    style:
                    TextStyle(
                      color:
                      navy,

                      fontSize: 15,

                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),

                  const Spacer(),

                  Text(
                    '${posts.length} '
                        '${posts.length == 1 ? 'post' : 'posts'}',

                    style:
                    const TextStyle(
                      color:
                      textGrey,

                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            ListView.separated(
              shrinkWrap: true,

              physics:
              const NeverScrollableScrollPhysics(),

              itemCount:
              posts.length,

              separatorBuilder:
                  (_, __) =>
              const SizedBox(
                height: 12,
              ),

              itemBuilder:
                  (_, index) {
                final post =
                posts[index];

                final currentUserId =
                    supabase
                        .auth
                        .currentUser
                        ?.id;

                final bool isOwnPost =
                    currentUserId !=
                        null &&
                        post['user_id']
                            ?.toString() ==
                            currentUserId;

                final postId =
                post['id']
                    .toString();

                return _PostCard(
                  post: post,

                  isOwnPost:
                  isOwnPost,

                  onLike:
                      () async {
                    await _toggleLikeOptimistically(
                      post,
                      postId,
                    );
                  },

                  onTap:
                      () async {
                    await _openPostDetail(
                      postId,
                    );

                    if (!mounted ||
                        _searchKeyword
                            .isEmpty) {
                      return;
                    }

                    setState(() {
                      _searchPostsFuture =
                          _searchPostsByTitle(
                            _searchKeyword,
                          );
                    });
                  },

                  onComment:
                      () async {
                    await _openPostDetail(
                      postId,
                    );

                    if (!mounted ||
                        _searchKeyword
                            .isEmpty) {
                      return;
                    }

                    setState(() {
                      _searchPostsFuture =
                          _searchPostsByTitle(
                            _searchKeyword,
                          );
                    });
                  },

                  onShare:
                      () async {
                    await _sharePost(
                      post,
                    );
                  },

                  onEdit:
                      () async {
                    await _editPost(
                      post,
                    );

                    if (!mounted ||
                        _searchKeyword
                            .isEmpty) {
                      return;
                    }

                    setState(() {
                      _searchPostsFuture =
                          _searchPostsByTitle(
                            _searchKeyword,
                          );
                    });
                  },

                  onDelete:
                      () async {
                    await _deletePost(
                      post,
                    );

                    if (!mounted ||
                        _searchKeyword
                            .isEmpty) {
                      return;
                    }

                    setState(() {
                      _searchPostsFuture =
                          _searchPostsByTitle(
                            _searchKeyword,
                          );
                    });
                  },
                );
              },
            ),
          ],
        );
      },
    );
  }

  // =========================================================
  // POST FEED
  // =========================================================

  Widget _buildPostFeed() {
    return FutureBuilder<
        List<Map<String, dynamic>>>(
      future:
      _postsFuture,

      builder:
          (context, snapshot) {
        if (snapshot
            .connectionState ==
            ConnectionState
                .waiting) {
          return const Padding(
            padding:
            EdgeInsets.symmetric(
              vertical: 50,
            ),

            child: Center(
              child:
              CircularProgressIndicator(
                color:
                primaryBlue,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding:
            const EdgeInsets.symmetric(
              vertical: 35,
              horizontal: 15,
            ),

            child: Center(
              child: Text(
                'Unable to load posts\n${snapshot.error}',

                textAlign:
                TextAlign.center,

                style:
                const TextStyle(
                  color:
                  textGrey,
                  fontSize: 12,
                ),
              ),
            ),
          );
        }

        final posts =
            snapshot.data ??
                [];

        if (posts.isEmpty) {
          return const Padding(
            padding:
            EdgeInsets.symmetric(
              vertical: 45,
            ),

            child: Center(
              child: Text(
                'No posts available yet.',

                style:
                TextStyle(
                  color:
                  textGrey,
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,

          physics:
          const NeverScrollableScrollPhysics(),

          itemCount:
          posts.length,

          separatorBuilder:
              (_, __) =>
          const SizedBox(
            height: 12,
          ),

          itemBuilder:
              (_, index) {
            final post =
            posts[index];

            final currentUserId =
                supabase
                    .auth
                    .currentUser
                    ?.id;

            final bool isOwnPost =
                currentUserId != null &&
                    post['user_id']
                        ?.toString() ==
                        currentUserId;

            final postId =
            post['id']
                .toString();

            return _PostCard(
              post: post,
              isOwnPost:
              isOwnPost,

              onLike: () async {
                await _toggleLikeOptimistically(
                  post,
                  postId,
                );
              },

              onTap: () async {
                await _openPostDetail(
                  postId,
                );
              },

              onComment: () async {
                await _openPostDetail(
                  postId,
                );
              },

              onShare: () async {
                await _sharePost(
                  post,
                );
              },

              onEdit: () async {
                await _editPost(
                  post,
                );
              },

              onDelete: () async {
                await _deletePost(
                  post,
                );
              },
            );
          },
        );
      },
    );
  }

  // =========================================================
  // LOAD POSTS
  // =========================================================

  Future<List<Map<String, dynamic>>> _loadPosts() async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      return [];
    }

    // =========================================================
    // FOR YOU
    // =========================================================
    if (selectedTab == 0) {
      final response = await supabase
          .from('posts')
          .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          created_at,
          latitude,
          longitude,
          location_name,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
        ''')
          .eq(
        'status',
        'published',
      )
          .eq(
        'is_deleted',
        false,
      )
          .eq(
        'visibility',
        'public',
      )
          .order(
        'created_at',
        ascending: false,
      );

      final posts =
      List<Map<String, dynamic>>.from(
        response,
      );

      await _attachLikedState(
        posts,
        user.id,
      );

      // Personalise the For You feed using the current user's
      // existing PreferenceService profile. No post category column
      // is required: we score each post from its title, content and
      // location name using the same six preference categories.
      final UserPreferenceProfile preferenceProfile =
      await PreferenceService.getCurrentUserPreference();

      if (preferenceProfile.hasHistory) {
        _sortForYouPostsByPreference(
          posts,
          preferenceProfile,
        );
      } else {
        // New user / no preference history:
        // keep the normal public feed instead of showing an empty feed.
        _sortPostsBySelectedFilter(
          posts,
        );
      }

      return posts;
    }

    // =========================================================
    // FRIENDS
    // =========================================================
    if (selectedTab == 1) {
      final friendshipRows1 =
      await supabase
          .from('friendships')
          .select(
        'user_id_2',
      )
          .eq(
        'user_id_1',
        user.id,
      );

      final friendshipRows2 =
      await supabase
          .from('friendships')
          .select(
        'user_id_1',
      )
          .eq(
        'user_id_2',
        user.id,
      );

      final List<String>
      friendIds = [];

      for (final row
      in friendshipRows1) {
        final id =
        row['user_id_2']
            ?.toString();

        if (id != null &&
            id.isNotEmpty) {
          friendIds.add(
            id,
          );
        }
      }

      for (final row
      in friendshipRows2) {
        final id =
        row['user_id_1']
            ?.toString();

        if (id != null &&
            id.isNotEmpty) {
          friendIds.add(
            id,
          );
        }
      }

      if (friendIds.isEmpty) {
        return [];
      }

      final response = await supabase
          .from('posts')
          .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          created_at,
          latitude,
          longitude,
          location_name,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
        ''')
          .eq(
        'status',
        'published',
      )
          .eq(
        'is_deleted',
        false,
      )
          .eq(
        'visibility',
        'friends',
      )
          .inFilter(
        'user_id',
        friendIds,
      )
          .order(
        'created_at',
        ascending: false,
      );

      final posts =
      List<Map<String, dynamic>>.from(
        response,
      );

      await _attachLikedState(
        posts,
        user.id,
      );

      _sortPostsBySelectedFilter(
        posts,
      );

      return posts;
    }

    // =========================================================
    // NEARBY - WITHIN 2 KM
    // =========================================================
    if (selectedTab == 2) {
      final Position
      currentPosition =
      await _getCurrentPositionForNearby();

      final response = await supabase
          .from('posts')
          .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          created_at,
          latitude,
          longitude,
          location_name,
          allow_comments,
          allow_sharing,
          profiles(
            full_name,
            avatar_url
          ),
          post_media(
            id,
            media_url,
            media_type,
            created_at
          ),
          post_likes(count),
          comments(count)
        ''')
          .eq(
        'status',
        'published',
      )
          .eq(
        'is_deleted',
        false,
      )
          .eq(
        'visibility',
        'public',
      )
          .not(
        'latitude',
        'is',
        null,
      )
          .not(
        'longitude',
        'is',
        null,
      )
          .order(
        'created_at',
        ascending: false,
      );

      final List<
          Map<String, dynamic>>
      nearbyPosts = [];

      for (final rawPost
      in response) {
        final post =
        Map<String, dynamic>.from(
          rawPost,
        );

        final double? latitude =
        (post['latitude']
        as num?)
            ?.toDouble();

        final double? longitude =
        (post['longitude']
        as num?)
            ?.toDouble();

        if (latitude == null ||
            longitude == null) {
          continue;
        }

        final double
        distanceMeters =
        Geolocator.distanceBetween(
          currentPosition.latitude,
          currentPosition.longitude,
          latitude,
          longitude,
        );

        if (distanceMeters <=
            2000) {
          post[
          '_distance_meters'] =
              distanceMeters;

          nearbyPosts.add(
            post,
          );
        }
      }

      await _attachLikedState(
        nearbyPosts,
        user.id,
      );

      _sortPostsBySelectedFilter(
        nearbyPosts,
      );

      return nearbyPosts;
    }

    // =========================================================
    // LIKED POSTS
    // =========================================================
    final likedRows =
    await supabase
        .from('post_likes')
        .select(
      'post_id',
    )
        .eq(
      'user_id',
      user.id,
    );

    final List<String>
    likedPostIds = [];

    for (final row in likedRows) {
      final String? postId =
      row['post_id']
          ?.toString();

      if (postId != null &&
          postId.isNotEmpty) {
        likedPostIds.add(
          postId,
        );
      }
    }

    if (likedPostIds.isEmpty) {
      return [];
    }

    final response = await supabase
        .from('posts')
        .select('''
        id,
        user_id,
        title,
        content,
        visibility,
        created_at,
        latitude,
        longitude,
        location_name,
          allow_comments,
          allow_sharing,
        profiles(
          full_name,
          avatar_url
        ),
        post_media(
          id,
          media_url,
          media_type,
          created_at
        ),
        post_likes(count),
        comments(count)
      ''')
        .eq(
      'status',
      'published',
    )
        .eq(
      'is_deleted',
      false,
    )
        .inFilter(
      'id',
      likedPostIds,
    )
        .order(
      'created_at',
      ascending: false,
    );

    final posts =
    List<Map<String, dynamic>>.from(
      response,
    );

    // IMPORTANT:
    // Liked Posts are already known to be liked by the
    // current user, but _PostCard reads is_liked_by_me.
    // Attach that state so the heart is shown in red.
    await _attachLikedState(
      posts,
      user.id,
    );

    _sortPostsBySelectedFilter(
      posts,
    );

    return posts;
  }

  Future<Position>
  _getCurrentPositionForNearby() async {
    final bool serviceEnabled =
    await Geolocator
        .isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Please turn on Location Services to view Nearby posts.',
      );
    }

    LocationPermission permission =
    await Geolocator
        .checkPermission();

    if (permission ==
        LocationPermission.denied) {
      permission =
      await Geolocator
          .requestPermission();
    }

    if (permission ==
        LocationPermission.denied) {
      throw Exception(
        'Location permission is required to view Nearby posts.',
      );
    }

    if (permission ==
        LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
            'Please enable it in your phone settings.',
      );
    }

    return Geolocator
        .getCurrentPosition(
      locationSettings:
      const LocationSettings(
        accuracy:
        LocationAccuracy.high,
      ),
    );
  }


  // =========================================================
  // FOR YOU - PREFERENCE-BASED RECOMMENDATION
  // =========================================================

  /// Ranks public posts for the current user without requiring a
  /// category column in the posts table.
  ///
  /// Preference score is the primary ranking signal. The existing
  /// filter (All / Most Like / Latest) is only used as a tie-breaker
  /// so the For You tab remains personalised.
  void _sortForYouPostsByPreference(
      List<Map<String, dynamic>> posts,
      UserPreferenceProfile profile,
      ) {
    posts.sort(
          (a, b) {
        final double aPreferenceScore =
        _getPostPreferenceScore(
          a,
          profile,
        );

        final double bPreferenceScore =
        _getPostPreferenceScore(
          b,
          profile,
        );

        final int preferenceCompare =
        bPreferenceScore.compareTo(
          aPreferenceScore,
        );

        if (preferenceCompare != 0) {
          return preferenceCompare;
        }

        // Same preference score: respect the user's selected filter.
        if (selectedFilter == 'Most Like') {
          final int likeCompare =
          _getPostLikeCount(b).compareTo(
            _getPostLikeCount(a),
          );

          if (likeCompare != 0) {
            return likeCompare;
          }
        }

        // "Latest" and the default "All" both use newer posts first
        // when the recommendation score is tied.
        return _getPostCreatedAt(b).compareTo(
          _getPostCreatedAt(a),
        );
      },
    );
  }

  /// Calculates how strongly a post matches the user's existing
  /// PreferenceService profile.
  ///
  /// A post may match more than one category. The saved preference
  /// score for every matched category contributes to the final score.
  double _getPostPreferenceScore(
      Map<String, dynamic> post,
      UserPreferenceProfile profile,
      ) {
    final String searchableText = [
      post['title'],
      post['content'],
      post['location_name'],
    ]
        .whereType<String>()
        .join(' ')
        .toLowerCase();

    if (searchableText.trim().isEmpty) {
      return 0.0;
    }

    double score = 0.0;

    for (final MapEntry<String, double> entry
    in profile.scores.entries) {
      if (_postTextMatchesPreference(
        searchableText,
        entry.key,
      )) {
        score += entry.value;
      }
    }

    return score;
  }

  bool _postTextMatchesPreference(
      String text,
      String category,
      ) {
    final List<String> keywords;

    switch (category) {
      case 'Heritage':
        keywords = const [
          'heritage',
          'historic',
          'historical',
          'history',
          'museum',
          'temple',
          'mosque',
          'church',
          'monument',
          'culture',
          'cultural',
          'traditional',
          'tradition',
          'market',
          'attraction',
        ];
        break;

      case 'Festivals':
        keywords = const [
          'festival',
          'celebration',
          'celebrate',
          'parade',
          'carnival',
          'festive',
        ];
        break;

      case 'Arts':
        keywords = const [
          'art',
          'arts',
          'gallery',
          'exhibition',
          'painting',
          'craft',
          'creative',
          'mural',
        ];
        break;

      case 'Workshops':
        keywords = const [
          'workshop',
          'workshops',
          'hands-on',
          'hands on',
          'class',
          'experience',
          'experiences',
          'learn',
        ];
        break;

      case 'Performances':
        keywords = const [
          'performance',
          'performances',
          'show',
          'music',
          'concert',
          'theatre',
          'theater',
          'dance',
          'stage',
        ];
        break;

      case 'Sports':
        keywords = const [
          'sport',
          'sports',
          'activity',
          'activities',
          'adventure',
          'hiking',
          'cycling',
          'running',
          'kayak',
          'kayaking',
          'climbing',
        ];
        break;

      default:
        return false;
    }

    return keywords.any(
          (keyword) => text.contains(keyword),
    );
  }

  // =========================================================
  // FILTER / SORT POSTS
  // =========================================================

  void _sortPostsBySelectedFilter(
      List<Map<String, dynamic>> posts,
      ) {
    if (selectedFilter ==
        'Most Like') {
      posts.sort(
            (a, b) {
          final int aLikes =
          _getPostLikeCount(
            a,
          );

          final int bLikes =
          _getPostLikeCount(
            b,
          );

          final int likeCompare =
          bLikes.compareTo(
            aLikes,
          );

          if (likeCompare != 0) {
            return likeCompare;
          }

          // Same like count:
          // newer post stays first.
          return _getPostCreatedAt(
            b,
          ).compareTo(
            _getPostCreatedAt(
              a,
            ),
          );
        },
      );

      return;
    }

    if (selectedFilter ==
        'Latest') {
      posts.sort(
            (a, b) =>
            _getPostCreatedAt(
              b,
            ).compareTo(
              _getPostCreatedAt(
                a,
              ),
            ),
      );

      return;
    }

    if (selectedTab == 2) {
      posts.sort(
            (a, b) {
          final double aDistance =
              (a['_distance_meters']
              as num?)
                  ?.toDouble() ??
                  double.infinity;

          final double bDistance =
              (b['_distance_meters']
              as num?)
                  ?.toDouble() ??
                  double.infinity;

          return aDistance.compareTo(
            bDistance,
          );
        },
      );

      return;
    }

    // All keeps the current default order.
    // For You / Friends already return
    // newest posts first from Supabase.
  }

  int _getPostLikeCount(
      Map<String, dynamic> post,
      ) {
    final dynamic value =
    post['post_likes'];

    if (value is List &&
        value.isNotEmpty &&
        value.first is Map) {
      return (value.first[
      'count'] as num?)
          ?.toInt() ??
          0;
    }

    return 0;
  }

  DateTime _getPostCreatedAt(
      Map<String, dynamic> post,
      ) {
    return DateTime.tryParse(
      post['created_at']
          ?.toString() ??
          '',
    ) ??
        DateTime.fromMillisecondsSinceEpoch(
          0,
          isUtc: true,
        );
  }

  // =========================================================
  // LIKE
  // =========================================================

  Future<void> _toggleLikeOptimistically(
      Map<String, dynamic> post,
      String postId,
      ) async {
    final bool wasLiked =
        post['is_liked_by_me'] == true;

    final int oldLikeCount =
    _getPostLikeCount(post);

    final int newLikeCount =
    wasLiked
        ? (oldLikeCount > 0
        ? oldLikeCount - 1
        : 0)
        : oldLikeCount + 1;

    // Update the UI immediately so the user gets instant feedback.
    setState(() {
      post['is_liked_by_me'] =
      !wasLiked;

      post['post_likes'] = [
        {
          'count': newLikeCount,
        },
      ];
    });

    try {
      // Sync the optimistic change with Supabase.
      await _toggleLike(
        postId,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      // If the backend update fails, restore the previous UI state.
      setState(() {
        post['is_liked_by_me'] =
            wasLiked;

        post['post_likes'] = [
          {
            'count': oldLikeCount,
          },
        ];
      });

      _showCommunityMessage(
        'Unable to update like. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _toggleLike(
      String postId,
      ) async {
    await postDetailController
        .toggleLike(
      postId,
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,

      borderRadius:
      BorderRadius.circular(
        22,
      ),

      border:
      Border.all(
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
            0x10000000,
          ),
          blurRadius: 12,
          offset:
          Offset(
            0,
            4,
          ),
        ),
      ],
    );
  }
}

// ===========================================================
// POST CARD
// ===========================================================

class _PostCard
    extends StatelessWidget {
  final Map<String, dynamic>
  post;

  final VoidCallback onLike;

  final VoidCallback onTap;

  final VoidCallback onComment;

  final VoidCallback onShare;

  final VoidCallback onEdit;

  final VoidCallback onDelete;

  final bool isOwnPost;

  const _PostCard({
    required this.post,
    required this.onLike,
    required this.onTap,
    required this.onComment,
    required this.onShare,
    required this.onEdit,
    required this.onDelete,
    required this.isOwnPost,
  });

  String _formatTimeAgo(
      DateTime dateTime,
      ) {
    final localDate = dateTime.toLocal();
    final difference = DateTime.now().difference(localDate);

    if (difference.inSeconds < 60) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }

    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }

    final year = localDate.year;
    final month = localDate.month.toString().padLeft(2, '0');
    final day = localDate.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    final profile =
        post['profiles']
        as Map<String,
            dynamic>? ??
            {};

    final media =
        post['post_media']
        as List? ??
            [];

    final fullName =
        profile['full_name']
            ?.toString() ??
            'Tourist';

    final avatar =
    profile['avatar_url']
        ?.toString();

    final title =
        post['title']
            ?.toString() ??
            '';

    final visibility =
        post['visibility']
            ?.toString() ??
            'public';

    final createdAt =
    DateTime.parse(
      post['created_at']
          .toString(),
    );

    final likes =
    _getCount(
      post['post_likes'],
    );

    final comments =
    _getCount(
      post['comments'],
    );

    final bool isLiked =
        post[
        'is_liked_by_me'] ==
            true;

    final bool allowComments =
        post[
        'allow_comments'] !=
            false;

    final bool allowSharing =
        post[
        'allow_sharing'] !=
            false;

    return Material(
      color: Colors.white,

      borderRadius:
      BorderRadius.circular(
        18,
      ),

      child: InkWell(
        onTap: onTap,

        borderRadius:
        BorderRadius.circular(
          18,
        ),

        child: Container(
          padding:
          const EdgeInsets.all(
            12,
          ),

          decoration:
          BoxDecoration(
            color: Colors.white,

            borderRadius:
            BorderRadius.circular(
              18,
            ),

            border:
            Border.all(
              color:
              const Color(
                0xFFE8ECF2,
              ),
            ),
          ),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,

                    backgroundColor:
                    const Color(
                      0xFFEAF1FF,
                    ),

                    backgroundImage:
                    avatar !=
                        null &&
                        avatar
                            .isNotEmpty
                        ? NetworkImage(
                      avatar,
                    )
                        : null,

                    child:
                    avatar ==
                        null ||
                        avatar
                            .isEmpty
                        ? const Icon(
                      Icons
                          .person,
                    )
                        : null,
                  ),

                  const SizedBox(
                    width: 8,
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,

                      children: [
                        Text(
                          fullName,

                          style:
                          const TextStyle(
                            color:
                            Color(
                              0xFF07156B,
                            ),

                            fontWeight:
                            FontWeight
                                .w700,

                            fontSize:
                            12,
                          ),
                        ),

                        const SizedBox(
                          height: 2,
                        ),

                        Text(
                          '${_formatTimeAgo(createdAt)} · '
                              '${visibility == 'friends' ? 'Friends' : 'Public'}',

                          style:
                          const TextStyle(
                            fontSize:
                            8.5,

                            color:
                            Color(
                              0xFF7D879F,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (isOwnPost)
                    PopupMenuButton<String>(
                      tooltip:
                      'Post options',
                      color:
                      Colors.white,
                      surfaceTintColor:
                      Colors.white,
                      icon:
                      const Icon(
                        Icons
                            .more_horiz_rounded,
                        size: 20,
                        color:
                        Color(
                          0xFF07156B,
                        ),
                      ),
                      onSelected:
                          (value) {
                        if (value ==
                            'edit') {
                          onEdit();
                        }

                        if (value ==
                            'delete') {
                          onDelete();
                        }
                      },
                      itemBuilder:
                          (_) =>
                      const [
                        PopupMenuItem<
                            String>(
                          value:
                          'edit',
                          child:
                          Row(
                            children: [
                              Icon(
                                Icons
                                    .edit_outlined,
                                size: 18,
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
                        PopupMenuItem<
                            String>(
                          value:
                          'delete',
                          child:
                          Row(
                            children: [
                              Icon(
                                Icons
                                    .delete_outline_rounded,
                                size: 18,
                                color:
                                Colors.red,
                              ),
                              SizedBox(
                                width: 8,
                              ),
                              Text(
                                'Delete Post',
                                style:
                                TextStyle(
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
                height: 9,
              ),

              Text(
                title,

                maxLines: 2,

                overflow:
                TextOverflow.ellipsis,

                style:
                const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight:
                  FontWeight.w700,
                  color:
                  Color(
                    0xFF162052,
                  ),
                ),
              ),

              if (media.isNotEmpty) ...[
                const SizedBox(
                  height: 10,
                ),

                _MediaGrid(
                  media:
                  List<dynamic>.from(
                    media,
                  ),
                ),
              ],

              const SizedBox(
                height: 10,
              ),

              Row(
                children: [
                  InkWell(
                    onTap:
                    onLike,
                    borderRadius:
                    BorderRadius.circular(
                      10,
                    ),
                    child:
                    Padding(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child:
                      Row(
                        children: [
                          Icon(
                            isLiked
                                ? Icons
                                .favorite_rounded
                                : Icons
                                .favorite_border_rounded,
                            size: 17,
                            color:
                            isLiked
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
                            '$likes',
                            style:
                            TextStyle(
                              fontSize: 9,
                              fontWeight:
                              FontWeight.w600,
                              color:
                              isLiked
                                  ? const Color(
                                0xFFFF4057,
                              )
                                  : const Color(
                                0xFF66728D,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(
                    width: 22,
                  ),

                  InkWell(
                    onTap:
                    allowComments
                        ? onComment
                        : null,
                    borderRadius:
                    BorderRadius.circular(
                      10,
                    ),
                    child:
                    Padding(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child:
                      Row(
                        children: [
                          Icon(
                            Icons
                                .chat_bubble_outline_rounded,
                            size: 16,
                            color:
                            allowComments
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
                            '$comments',
                            style:
                            TextStyle(
                              fontSize: 9,
                              fontWeight:
                              FontWeight.w600,
                              color:
                              allowComments
                                  ? const Color(
                                0xFF66728D,
                              )
                                  : const Color(
                                0xFFC5CBD8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  InkWell(
                    onTap:
                    allowSharing
                        ? onShare
                        : null,
                    borderRadius:
                    BorderRadius.circular(
                      10,
                    ),
                    child:
                    Padding(
                      padding:
                      const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child:
                      Icon(
                        Icons
                            .reply_outlined,
                        size: 17,
                        color:
                        allowSharing
                            ? const Color(
                          0xFF66728D,
                        )
                            : const Color(
                          0xFFC5CBD8,
                        ),
                      ),
                    ),
                  ),

                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _getCount(
      dynamic value,
      ) {
    if (value is List &&
        value.isNotEmpty &&
        value.first is Map) {
      return value.first[
      'count'] ??
          0;
    }

    return 0;
  }
}

// ===========================================================
// MEDIA GRID
// ===========================================================

class _MediaGrid extends StatelessWidget {
  final List<dynamic> media;

  const _MediaGrid({
    required this.media,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    // Video
    final videos =
    media.where(
          (item) =>
      item['media_type']
          ?.toString()
          .toLowerCase() ==
          'video',
    ).toList();

    if (videos.isNotEmpty) {
      return _CommunityVideoPreview(
        videoUrl:
        videos.first[
        'media_url']
            .toString(),
      );
    }

    // Photos
    final images =
    media.where(
          (item) =>
      item['media_type']
          ?.toString()
          .toLowerCase() ==
          'image',
    ).toList();

    if (images.isEmpty) {
      return const SizedBox
          .shrink();
    }

    if (images.length == 1) {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,

            MaterialPageRoute(
              builder: (_) =>
                  _NetworkPhotoPreviewPage(
                    imageUrls: [
                      images.first[
                      'media_url']
                          .toString(),
                    ],

                    initialIndex:
                    0,
                  ),
            ),
          );
        },

        child: ClipRRect(
          borderRadius:
          BorderRadius.circular(
            10,
          ),

          child:
          Image.network(
            images.first[
            'media_url']
                .toString(),

            width:
            double.infinity,

            height: 210,

            fit:
            BoxFit.cover,
          ),
        ),
      );
    }

    final displayImages =
    images.take(3).toList();

    final int remainingCount =
        images.length - 3;

    return SizedBox(
      height: 160,

      child: Row(
        children: List.generate(
          displayImages.length,
              (index) {
            final bool isLastVisibleImage =
                index == 2;

            final bool hasMoreImages =
                images.length > 3;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right:
                  index ==
                      displayImages.length - 1
                      ? 0
                      : 4,
                ),

                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,

                      MaterialPageRoute(
                        builder: (_) =>
                            _NetworkPhotoPreviewPage(
                              imageUrls: images
                                  .map(
                                    (item) =>
                                    item['media_url']
                                        .toString(),
                              )
                                  .toList(),

                              initialIndex: index,
                            ),
                      ),
                    );
                  },

                  child: ClipRRect(
                    borderRadius:
                    BorderRadius.circular(
                      9,
                    ),

                    child: Stack(
                      fit: StackFit.expand,

                      children: [
                        // =========================================
                        // PHOTO
                        // =========================================

                        Image.network(
                          displayImages[index]
                          ['media_url']
                              .toString(),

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

                        // =========================================
                        // +X OVERLAY
                        // Only on 3rd visible photo
                        // =========================================

                        if (isLastVisibleImage &&
                            hasMoreImages)
                          Container(
                            color:
                            const Color(
                              0x66000000,
                            ),

                            alignment:
                            Alignment.center,

                            child: Text(
                              '+$remainingCount',

                              style:
                              const TextStyle(
                                color:
                                Colors.white,

                                fontSize: 30,

                                fontWeight:
                                FontWeight.w800,

                                shadows: [
                                  Shadow(
                                    color:
                                    Color(
                                      0x66000000,
                                    ),

                                    blurRadius:
                                    6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ===========================================================
// COMMUNITY VIDEO PREVIEW CARD
// ===========================================================

class _CommunityVideoPreview
    extends StatefulWidget {
  final String videoUrl;

  const _CommunityVideoPreview({
    required this.videoUrl,
  });

  @override
  State<_CommunityVideoPreview>
  createState() =>
      _CommunityVideoPreviewState();
}

class _CommunityVideoPreviewState
    extends State<_CommunityVideoPreview> {
  VideoPlayerController?
  videoController;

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
      VideoPlayerController
          .networkUrl(
        Uri.parse(
          widget.videoUrl,
        ),
      );

      videoController =
          controller;

      await controller
          .initialize();

      await controller
          .setLooping(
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
        height: 210,

        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFE9EDF5,
          ),

          borderRadius:
          BorderRadius.circular(
            10,
          ),
        ),

        alignment:
        Alignment.center,

        child:
        const Text(
          'Unable to load video',
        ),
      );
    }

    if (!initialized ||
        controller == null) {
      return Container(
        height: 210,

        color:
        Colors.black,

        alignment:
        Alignment.center,

        child:
        const CircularProgressIndicator(
          color:
          Colors.white,
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,

          MaterialPageRoute(
            builder: (_) =>
                _NetworkVideoPreviewPage(
                  videoUrl:
                  widget.videoUrl,
                ),
          ),
        );
      },

      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(
          10,
        ),

        child: Container(
          height: 210,

          color:
          Colors.black,

          child: Stack(
            alignment:
            Alignment.center,

            children: [
              Center(
                child:
                AspectRatio(
                  aspectRatio:
                  controller
                      .value
                      .aspectRatio,

                  child:
                  VideoPlayer(
                    controller,
                  ),
                ),
              ),

              Container(
                width: 58,
                height: 58,

                decoration:
                const BoxDecoration(
                  color:
                  Color(
                    0x99000000,
                  ),

                  shape:
                  BoxShape.circle,
                ),

                child:
                const Icon(
                  Icons
                      .play_arrow_rounded,

                  color:
                  Colors.white,

                  size: 38,
                ),
              ),

              const Positioned(
                right: 8,
                bottom: 8,

                child: Icon(
                  Icons
                      .fullscreen_rounded,

                  color:
                  Colors.white,

                  size: 23,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================
// NETWORK VIDEO FULLSCREEN
// ===========================================================

class _NetworkVideoPreviewPage
    extends StatefulWidget {
  final String videoUrl;

  const _NetworkVideoPreviewPage({
    required this.videoUrl,
  });

  @override
  State<_NetworkVideoPreviewPage>
  createState() =>
      _NetworkVideoPreviewPageState();
}

class _NetworkVideoPreviewPageState
    extends State<_NetworkVideoPreviewPage> {
  VideoPlayerController?
  videoController;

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
      VideoPlayerController
          .networkUrl(
        Uri.parse(
          widget.videoUrl,
        ),
      );

      videoController =
          controller;

      await controller
          .initialize();

      await controller
          .setLooping(
        true,
      );

      await controller
          .play();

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

                style:
                TextStyle(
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
                onTap: () {
                  if (controller
                      .value
                      .isPlaying) {
                    controller
                        .pause();
                  } else {
                    controller
                        .play();
                  }

                  setState(
                        () {},
                  );
                },

                child:
                AspectRatio(
                  aspectRatio:
                  controller
                      .value
                      .aspectRatio,

                  child:
                  VideoPlayer(
                    controller,
                  ),
                ),
              ),
            ),

            Positioned(
              top: 8,
              left: 8,

              child: IconButton(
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
// NETWORK PHOTO FULLSCREEN
// ===========================================================

class _NetworkPhotoPreviewPage
    extends StatefulWidget {
  final List<String> imageUrls;

  final int initialIndex;

  const _NetworkPhotoPreviewPage({
    required this.imageUrls,
    required this.initialIndex,
  });

  @override
  State<_NetworkPhotoPreviewPage>
  createState() =>
      _NetworkPhotoPreviewPageState();
}

class _NetworkPhotoPreviewPageState
    extends State<_NetworkPhotoPreviewPage> {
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
                  (
                  context,
                  index,
                  ) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,

                  child: Center(
                    child:
                    Image.network(
                      widget.imageUrls[
                      index],

                      fit:
                      BoxFit.contain,

                      width:
                      double.infinity,
                    ),
                  ),
                );
              },
            ),

            Positioned(
              top: 8,
              left: 8,

              child: IconButton(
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
                    FontWeight.w600,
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