import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/bottom_navbar.dart';
import 'ar_heritage_home_page.dart';

class CommunityHomePage extends StatefulWidget {
  const CommunityHomePage({super.key});

  @override
  State<CommunityHomePage> createState() =>
      _CommunityHomePageState();
}

class _CommunityHomePageState extends State<CommunityHomePage> {
  final SupabaseClient supabase = Supabase.instance.client;

  static const Color navy = Color(0xFF07156B);
  static const Color primaryBlue = Color(0xFF1267F4);
  static const Color textGrey = Color(0xFF6D7895);
  static const Color pageBackground = Color(0xFFF9FBFF);

  int selectedTab = 0;
  int _bottomIndex = 3;

  final List<String> feedTabs = [
    'For You',
    'Following',
    'Friends',
    'Recent',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshPage,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),

                      // Quick actions overlaps header slightly
                      Transform.translate(
                        offset: const Offset(0, -18),
                        child: _buildQuickActions(),
                      ),

                      Transform.translate(
                        offset: const Offset(0, -8),
                        child: _buildCreatePostBox(),
                      ),

                      _buildFeedTabs(),

                      const SizedBox(height: 5),

                      _buildPostFeed(),
                    ],
                  ),
                ),
              ),
            ),

            Align(
              alignment: Alignment.bottomCenter,
              child: MalaysiaGoBottomNavBar(
                currentIndex: _bottomIndex,
                onTap: _handleBottomNavigation,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refreshPage() async {
    if (!mounted) return;

    setState(() {});
  }

  // --------- Bottom ------------
  void _handleBottomNavigation(int index) {
    if (index == 3) {
      // currently on Community Page
      return;
    }

    setState(() {
      _bottomIndex = index;
    });

    switch (index) {
      case 0:
      // Back to Home Page
        Navigator.of(context).pop();
        break;

      case 1:
        _showComingSoon('Explore');
        setState(() {
          _bottomIndex = 3;
        });
        break;

      case 2:
        _openARHeritage();
        break;

      case 3:
        // Already on Community
        break;

      case 4:
        _showComingSoon('Rewards');
        setState(() {
          _bottomIndex = 3;
        });
        break;
    }
  }

  Future<void> _openARHeritage() async {
    setState(() {
      _bottomIndex = 2;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
        const ARHeritageHomePage(),
      ),
    );

    if (!mounted) return;

    setState(() {
      // Return to Community active state
      _bottomIndex = 3;
    });
  }

  void _showComingSoon(String name) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$name page'),
        duration:
        const Duration(milliseconds: 900),
      ),
    );
  }

  // -------------- HEADER ----------------
  Widget _buildHeader() {
    return SizedBox(
      height: 165,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 7,
            top: 36,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Community✨',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: navy,
                  ),
                ),

                SizedBox(height: 7),

                Text(
                  'Share experiences, ask questions,\n'
                      'and discover with fellow explorers!',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: textGrey,
                  ),
                ),
              ],
            ),
          ),

          // Tiger
          Positioned(
            right: 2,
            bottom: 0,
            child: Image.asset(
              'assets/images/tiger_community.png',
              width: 142,
              height: 125,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) {
                return const SizedBox();
              },
            ),
          ),

          // Search
          Positioned(
            right: 51,
            top: 0,
            child: _circleHeaderButton(
              icon: Icons.search_rounded,
              onTap: () {
                // TODO: Search community
              },
            ),
          ),

          // Notification
          Positioned(
            right: 0,
            top: 0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _circleHeaderButton(
                  icon: Icons.notifications_none_rounded,
                  onTap: () {
                    // TODO: Open notifications
                  },
                ),

                Positioned(
                  right: -2,
                  top: -4,
                  child: Container(
                    width: 19,
                    height: 19,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF4048),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '2',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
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
      shadowColor: const Color(0x22000000),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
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
      padding: const EdgeInsets.symmetric(
        vertical: 16,
        horizontal: 4,
      ),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: _quickAction(
              title: 'Friends',
              icon: Icons.groups_rounded,
              iconColor: const Color(0xFF9B5DE5),
              background: const Color(0xFFF0E5FF),
              onTap: () {
                // TODO: Open Tourist Friends page
              },
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title: 'Q&A',
              icon: Icons.chat_bubble_rounded,
              iconColor: const Color(0xFF1689F8),
              background: const Color(0xFFE4F1FF),
              onTap: () {},
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title: 'My Posts',
              icon: Icons.article_rounded,
              iconColor: const Color(0xFFFFB000),
              background: const Color(0xFFFFF1C9),
              onTap: () {},
            ),
          ),

          _quickActionDivider(),

          Expanded(
            child: _quickAction(
              title: 'Travel Wishlist',
              icon: Icons.bookmark_rounded,
              iconColor: const Color(0xFF39C76B),
              background: const Color(0xFFE1F8E9),
              onTap: () {},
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
      color: const Color(0xFFE7EBF3),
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
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              size: 27,
              color: iconColor,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: navy,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CREATE POST
  // =========================================================

  Widget _buildCreatePostBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        12,
        12,
        12,
        10,
      ),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFFEAF1FF),
                backgroundImage: AssetImage(
                  'assets/images/tiger_avatar.png',
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: InkWell(
                  onTap: () {
                    // TODO:
                    // Navigator.push(
                    //   context,
                    //   MaterialPageRoute(
                    //     builder: (_) => const CreatePostPage(),
                    //   ),
                    // );
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: 10,
                    ),
                    child: Text(
                      "What's on your mind?",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF9AA2B8),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const Divider(
            height: 18,
            color: Color(0xFFE8ECF3),
          ),

          Row(
            children: [
              _postOption(
                Icons.image_outlined,
                'Photo',
                const Color(0xFF3AC569),
              ),

              const SizedBox(width: 21),

              _postOption(
                Icons.location_on_rounded,
                'Location',
                const Color(0xFF2196F3),
              ),

              const SizedBox(width: 21),

              _postOption(
                Icons.tag_rounded,
                'Tag',
                const Color(0xFFFFA000),
              ),

              const Spacer(),

              SizedBox(
                height: 34,
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        18,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Post',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _postOption(
      IconData icon,
      String label,
      Color color,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: color,
        ),

        const SizedBox(width: 4),

        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: navy,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // FEED TABS
  // =========================================================

  Widget _buildFeedTabs() {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(
              feedTabs.length,
                  (index) {
                final bool selected =
                    selectedTab == index;

                return Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        selectedTab = index;
                      });
                    },
                    child: Column(
                      children: [
                        Padding(
                          padding:
                          const EdgeInsets.symmetric(
                            vertical: 9,
                          ),
                          child: Text(
                            feedTabs[index],
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? primaryBlue
                                  : textGrey,
                            ),
                          ),
                        ),

                        Container(
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: selected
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
        ),

        const SizedBox(width: 8),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFE7EBF3),
            ),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.filter_alt_outlined,
                size: 15,
                color: primaryBlue,
              ),

              SizedBox(width: 3),

              Text(
                'All',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: navy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // POST FEED
  // =========================================================

  Widget _buildPostFeed() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _loadPosts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(
              vertical: 50,
            ),
            child: Center(
              child: CircularProgressIndicator(
                color: primaryBlue,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 35,
              horizontal: 15,
            ),
            child: Center(
              child: Text(
                'Unable to load posts\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: textGrey,
                  fontSize: 12,
                ),
              ),
            ),
          );
        }

        final posts = snapshot.data ?? [];

        if (posts.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(
              vertical: 45,
            ),
            child: Center(
              child: Text(
                'No posts available yet.',
                style: TextStyle(
                  color: textGrey,
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics:
          const NeverScrollableScrollPhysics(),
          itemCount: posts.length,
          separatorBuilder: (_, __) =>
          const SizedBox(height: 12),
          itemBuilder: (_, index) {
            return _PostCard(
              post: posts[index],
              onLike: () =>
                  _toggleLike(posts[index]['id']),
            );
          },
        );
      },
    );
  }

  // =========================================================
  // SUPABASE
  // =========================================================

  Future<List<Map<String, dynamic>>>
  _loadPosts() async {
    final response = await supabase
        .from('posts')
        .select('''
          id,
          user_id,
          content,
          visibility,
          created_at,
          profiles(
            username,
            display_name,
            avatar_url,
            badge_name
          ),
          post_media(
            id,
            media_url,
            media_type,
            sort_order
          ),
          post_likes(count),
          comments(count)
        ''')
        .eq('status', 'published')
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(
      response,
    );
  }

  Future<void> _toggleLike(
      String postId,
      ) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      return;
    }

    final existing = await supabase
        .from('post_likes')
        .select('id')
        .eq('post_id', postId)
        .eq('user_id', user.id)
        .maybeSingle();

    if (existing == null) {
      await supabase.from('post_likes').insert({
        'post_id': postId,
        'user_id': user.id,
      });
    } else {
      await supabase
          .from('post_likes')
          .delete()
          .eq('id', existing['id']);
    }

    if (!mounted) return;

    setState(() {});
  }

  // =========================================================
  // COMMON CARD
  // =========================================================

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: const Color(0xFFE8ECF2),
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x10000000),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );
  }
}

// ===========================================================
// POST CARD
// ===========================================================

class _PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback onLike;

  const _PostCard({
    required this.post,
    required this.onLike,
  });

  String _formatTimeAgo(DateTime dateTime) {
    final difference =
    DateTime.now().difference(dateTime);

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

    if (difference.inDays < 30) {
      return '${difference.inDays ~/ 7}w ago';
    }

    if (difference.inDays < 365) {
      return '${difference.inDays ~/ 30}mo ago';
    }

    return '${difference.inDays ~/ 365}y ago';
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> profile =
        post['profiles']
        as Map<String, dynamic>? ??
            {};

    final List<dynamic> media =
        post['post_media'] as List? ?? [];

    final String displayName =
        profile['display_name'] ??
            profile['username'] ??
            'Tourist';

    final String username =
        profile['username'] ?? 'tourist';

    final String? avatar =
    profile['avatar_url'];

    final String? badge =
    profile['badge_name'];

    final String content =
        post['content'] ?? '';

    final DateTime createdAt =
    DateTime.parse(
      post['created_at'],
    );

    final int likes =
    _getCount(post['post_likes']);

    final int comments =
    _getCount(post['comments']);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8ECF2),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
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
                const Color(0xFFEAF1FF),
                backgroundImage:
                avatar != null &&
                    avatar.isNotEmpty
                    ? NetworkImage(avatar)
                    : null,
                child:
                avatar == null ||
                    avatar.isEmpty
                    ? const Icon(
                  Icons.person,
                )
                    : null,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              color:
                              Color(
                                0xFF07156B,
                              ),
                              fontWeight:
                              FontWeight
                                  .w700,
                              fontSize: 12,
                            ),
                          ),
                        ),

                        if (badge != null) ...[
                          const SizedBox(
                            width: 5,
                          ),

                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration:
                            BoxDecoration(
                              color:
                              const Color(
                                0xFFEDE4FF,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                10,
                              ),
                            ),
                            child: Text(
                              badge,
                              style:
                              const TextStyle(
                                color:
                                Color(
                                  0xFF8A50E6,
                                ),
                                fontSize: 7,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    Text(
                      '@$username  ·  '
                          '${_formatTimeAgo(createdAt)}'
                          '  ·  Public',
                      style: const TextStyle(
                        fontSize: 8.5,
                        color:
                        Color(0xFF7D879F),
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.more_horiz,
                size: 19,
              ),
            ],
          ),

          const SizedBox(height: 9),

          Text(
            content,
            style: const TextStyle(
              fontSize: 11,
              height: 1.4,
              color: Color(0xFF162052),
            ),
          ),

          if (media.isNotEmpty) ...[
            const SizedBox(height: 10),

            _MediaGrid(
              media: media,
            ),
          ],

          const SizedBox(height: 10),

          Row(
            children: [
              InkWell(
                onTap: onLike,
                child: Row(
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      size: 17,
                      color:
                      Color(0xFFFF4057),
                    ),

                    const SizedBox(width: 5),

                    Text(
                      '$likes',
                      style: const TextStyle(
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 28),

              Row(
                children: [
                  const Icon(
                    Icons
                        .chat_bubble_outline,
                    size: 16,
                    color:
                    Color(0xFF66728D),
                  ),

                  const SizedBox(width: 5),

                  Text(
                    '$comments',
                    style: const TextStyle(
                      fontSize: 9,
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 28),

              const Icon(
                Icons.reply_outlined,
                size: 17,
                color: Color(0xFF66728D),
              ),

              const Spacer(),

              const Icon(
                Icons.bookmark_border_rounded,
                size: 18,
                color: Color(0xFF526084),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int _getCount(dynamic value) {
    if (value is List &&
        value.isNotEmpty &&
        value.first is Map) {
      return value.first['count'] ?? 0;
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
  Widget build(BuildContext context) {
    final images =
    media.take(3).toList();

    return SizedBox(
      height: 125,
      child: Row(
        children: List.generate(
          images.length,
              (index) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right:
                  index ==
                      images.length - 1
                      ? 0
                      : 3,
                ),
                child: ClipRRect(
                  borderRadius:
                  BorderRadius.circular(
                    8,
                  ),
                  child: Image.network(
                    images[index]
                    ['media_url'],
                    height: 125,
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
                        child: const Icon(
                          Icons.image,
                        ),
                      );
                    },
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