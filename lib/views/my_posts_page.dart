import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../controllers/my_posts_controller.dart';
import '../models/post_model.dart';
import 'post_detail_page.dart';

class MyPostsPage
    extends StatefulWidget {
  const MyPostsPage({
    super.key,
  });

  @override
  State<MyPostsPage> createState() =>
      _MyPostsPageState();
}

class _MyPostsPageState
    extends State<MyPostsPage> {
  final MyPostsController controller =
  MyPostsController();

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF07156B);

  static const Color primaryBlue =
  Color(0xFF1267F4);

  static const Color textGrey =
  Color(0xFF7B86A1);

  static const Color borderColor =
  Color(0xFFE7ECF3);

  int selectedTab = 0;

  late Future<List<Post>>
  postsFuture;

  final List<String> tabs = [
    'All Posts',
    'Photos',
    'Videos',
  ];

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    postsFuture =
        controller.getMyPosts();
  }

  // =========================================================
  // FILTER
  // =========================================================

  MyPostsFilter get currentFilter {
    switch (selectedTab) {
      case 1:
        return MyPostsFilter.photos;

      case 2:
        return MyPostsFilter.videos;

      default:
        return MyPostsFilter.all;
    }
  }

  Future<void> _changeTab(
      int index,
      ) async {
    if (selectedTab == index) {
      return;
    }

    final future =
    controller.getMyPosts(
      filter: index == 1
          ? MyPostsFilter.photos
          : index == 2
          ? MyPostsFilter.videos
          : MyPostsFilter.all,
    );

    setState(() {
      selectedTab = index;
      postsFuture = future;
    });

    await future;
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> _refresh() async {
    final future =
    controller.getMyPosts(
      filter: currentFilter,
    );

    setState(() {
      postsFuture = future;
    });

    await future;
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

      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child:
              RefreshIndicator(
                color:
                primaryBlue,

                onRefresh:
                _refresh,

                child:
                CustomScrollView(
                  physics:
                  const AlwaysScrollableScrollPhysics(),

                  slivers: [
                    SliverToBoxAdapter(
                      child:
                      _buildHeader(),
                    ),

                    SliverToBoxAdapter(
                      child:
                      _buildTabs(),
                    ),

                    const SliverToBoxAdapter(
                      child:
                      SizedBox(
                        height: 14,
                      ),
                    ),

                    SliverPadding(
                      padding:
                      const EdgeInsets
                          .fromLTRB(
                        16,
                        0,
                        16,
                        24,
                      ),

                      sliver:
                      _buildPosts(),
                    ),
                  ],
                ),
              ),
            ),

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
              'My Posts',
              style: TextStyle(
                color: navy,
                fontSize: 23,
                fontWeight:
                FontWeight.w800,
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
                    color:
                    Colors.black.withValues(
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
  // TABS
  // =========================================================

  Widget _buildTabs() {
    return Container(
      margin:
      const EdgeInsets.symmetric(
        horizontal: 16,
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
          borderColor,
        ),

        boxShadow:
        const [
          BoxShadow(
            color:
            Color(
              0x0C000000,
            ),

            blurRadius: 10,

            offset:
            Offset(
              0,
              3,
            ),
          ),
        ],
      ),

      child: Row(
        children:
        List.generate(
          tabs.length,

              (index) {
            final bool selected =
                selectedTab ==
                    index;

            IconData icon;

            switch (index) {
              case 1:
                icon =
                    Icons
                        .image_outlined;
                break;

              case 2:
                icon =
                    Icons
                        .videocam_outlined;
                break;

              default:
                icon =
                    Icons
                        .grid_view_rounded;
            }

            return Expanded(
              child: InkWell(
                onTap: () {
                  _changeTab(
                    index,
                  );
                },

                borderRadius:
                BorderRadius.circular(
                  18,
                ),

                child: SizedBox(
                  height: 64,

                  child: Column(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .center,

                    children: [
                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment
                            .center,

                        children: [
                          Icon(
                            icon,

                            size: 19,

                            color:
                            selected
                                ? primaryBlue
                                : textGrey,
                          ),

                          const SizedBox(
                            width: 5,
                          ),

                          Text(
                            tabs[index],

                            style:
                            TextStyle(
                              fontSize:
                              11.5,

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
                        ],
                      ),

                      const SizedBox(
                        height: 11,
                      ),

                      AnimatedContainer(
                        duration:
                        const Duration(
                          milliseconds:
                          180,
                        ),

                        width:
                        selected
                            ? 62
                            : 0,

                        height: 3,

                        decoration:
                        BoxDecoration(
                          color:
                          primaryBlue,

                          borderRadius:
                          BorderRadius.circular(
                            10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // =========================================================
  // POSTS
  // =========================================================

  Widget _buildPosts() {
    return FutureBuilder<
        List<Post>>(
      future:
      postsFuture,

      builder:
          (
          context,
          snapshot,
          ) {
        if (snapshot
            .connectionState ==
            ConnectionState
                .waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding:
              EdgeInsets.only(
                top: 70,
              ),

              child: Center(
                child:
                CircularProgressIndicator(
                  color:
                  primaryBlue,
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding:
              const EdgeInsets
                  .only(
                top: 60,
              ),

              child: Center(
                child: Text(
                  'Unable to load posts\n'
                      '${snapshot.error}',

                  textAlign:
                  TextAlign
                      .center,

                  style:
                  const TextStyle(
                    color:
                    textGrey,

                    fontSize:
                    12,
                  ),
                ),
              ),
            ),
          );
        }

        final List<Post> posts =
            snapshot.data ??
                [];

        if (posts.isEmpty) {
          return SliverToBoxAdapter(
            child:
            _buildEmptyState(),
          );
        }

        return SliverGrid(
          delegate:
          SliverChildBuilderDelegate(
                (
                context,
                index,
                ) {
              return _buildPostTile(
                posts[index],
              );
            },

            childCount:
            posts.length,
          ),

          gridDelegate:
          const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,

            mainAxisSpacing: 10,

            crossAxisSpacing: 10,

            childAspectRatio:
            0.78,
          ),
        );
      },
    );
  }

  // =========================================================
  // POST TILE
  // =========================================================

  Widget _buildPostTile(
      Post post,
      ) {
    final bool hasVideo =
        post.hasVideo;

    final bool hasPhoto =
        post.hasPhotos;

    return InkWell(
      onTap: () async {
        final changed =
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PostDetailPage(
                  postId:
                  post.postId!,
                ),
          ),
        );

        if (!mounted) return;

        // Refresh after returning from Post Detail.
        // This also updates the grid if the post was edited/deleted.
        await _refresh();
      },

      borderRadius:
      BorderRadius.circular(
        16,
      ),

      child: Container(
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFF4F6FA,
          ),

          borderRadius:
          BorderRadius.circular(
            16,
          ),

          border:
          Border.all(
            color:
            borderColor,
          ),
        ),

        clipBehavior:
        Clip.antiAlias,

        child: Stack(
          fit:
          StackFit.expand,

          children: [
            // =================================================
            // MEDIA
            // =================================================

            if (hasPhoto)
              Image.network(
                post.photos
                    .first
                    .mediaUrl,

                fit:
                BoxFit.cover,

                errorBuilder:
                    (
                    _,
                    __,
                    ___,
                    ) {
                  return _mediaError();
                },
              )
            else if (hasVideo &&
                post.video !=
                    null)
              _VideoThumbnail(
                key: ValueKey(
                  post.video!
                      .mediaUrl,
                ),
                videoUrl:
                post.video!
                    .mediaUrl,
              )
            else
              _textPostBackground(
                post,
              ),

            // =================================================
            // DARK BOTTOM GRADIENT
            // =================================================

            const Positioned.fill(
              child:
              DecoratedBox(
                decoration:
                BoxDecoration(
                  gradient:
                  LinearGradient(
                    begin:
                    Alignment
                        .topCenter,

                    end:
                    Alignment
                        .bottomCenter,

                    colors: [
                      Colors
                          .transparent,

                      Colors
                          .transparent,

                      Color(
                        0xB5000000,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // =================================================
            // MEDIA COUNT / VIDEO INDICATOR
            // =================================================

            if (post.photos.length >
                1)
              Positioned(
                top: 8,
                right: 8,

                child:
                _mediaBadge(
                  '1/${post.photos.length}',
                ),
              ),

            if (hasVideo)
              Positioned(
                top: 8,
                right: 8,

                child: Container(
                  width: 31,
                  height: 27,

                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xAA101010,
                    ),

                    borderRadius:
                    BorderRadius.circular(
                      8,
                    ),
                  ),

                  child:
                  const Icon(
                    Icons
                        .videocam_rounded,

                    color:
                    Colors.white,

                    size: 18,
                  ),
                ),
              ),

            // =================================================
            // BOTTOM INFO
            // =================================================

            Positioned(
              left: 10,
              right: 10,
              bottom: 10,

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,

                children: [
                  if ((hasPhoto || hasVideo) &&
                      post.title
                          .trim()
                          .isNotEmpty)
                    Text(
                      post.title,

                      maxLines: 2,

                      overflow:
                      TextOverflow
                          .ellipsis,

                      style:
                      const TextStyle(
                        color:
                        Colors.white,

                        fontSize:
                        11,

                        height:
                        1.3,

                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),

                  const SizedBox(
                    height: 7,
                  ),

                  Row(
                    children: [
                      const Icon(
                        Icons
                            .favorite_rounded,

                        color:
                        Colors.white,

                        size: 16,
                      ),

                      const SizedBox(
                        width: 4,
                      ),

                      Text(
                        '${post.likeCount}',

                        style:
                        const TextStyle(
                          color:
                          Colors.white,

                          fontSize:
                          9,

                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),

                      const SizedBox(
                        width: 14,
                      ),

                      const Icon(
                        Icons
                            .chat_bubble_outline_rounded,

                        color:
                        Colors.white,

                        size: 15,
                      ),

                      const SizedBox(
                        width: 4,
                      ),

                      Text(
                        '${post.commentCount}',

                        style:
                        const TextStyle(
                          color:
                          Colors.white,

                          fontSize:
                          9,

                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // TEXT-ONLY POST
  // =========================================================

  Widget _textPostBackground(
      Post post,
      ) {
    return Container(
      padding:
      const EdgeInsets.all(
        16,
      ),

      alignment:
      Alignment.center,

      decoration:
      const BoxDecoration(
        gradient:
        LinearGradient(
          begin:
          Alignment.topLeft,

          end:
          Alignment.bottomRight,

          colors: [
            Color(
              0xFFEEF4FF,
            ),
            Color(
              0xFFDDE9FF,
            ),
          ],
        ),
      ),

      child: Text(
        post.title,

        maxLines: 5,

        overflow:
        TextOverflow.ellipsis,

        textAlign:
        TextAlign.center,

        style:
        const TextStyle(
          color: navy,

          fontSize: 14,

          height: 1.4,

          fontWeight:
          FontWeight.w700,
        ),
      ),
    );
  }

  // =========================================================
  // MEDIA BADGE
  // =========================================================

  Widget _mediaBadge(
      String text,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 5,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xAA101010,
        ),

        borderRadius:
        BorderRadius.circular(
          8,
        ),
      ),

      child: Text(
        text,

        style:
        const TextStyle(
          color:
          Colors.white,

          fontSize:
          9,

          fontWeight:
          FontWeight.w700,
        ),
      ),
    );
  }

  // =========================================================
  // MEDIA ERROR
  // =========================================================

  Widget _mediaError() {
    return Container(
      color:
      const Color(
        0xFFE8EDF5,
      ),

      alignment:
      Alignment.center,

      child:
      const Icon(
        Icons
            .broken_image_outlined,

        color:
        textGrey,

        size: 32,
      ),
    );
  }

  // =========================================================
  // EMPTY
  // =========================================================

  Widget _buildEmptyState() {
    String message;

    IconData icon;

    switch (selectedTab) {
      case 1:
        message =
        'No photo posts yet.';
        icon =
            Icons
                .image_outlined;
        break;

      case 2:
        message =
        'No video posts yet.';
        icon =
            Icons
                .videocam_outlined;
        break;

      default:
        message =
        'You have not posted anything yet.';
        icon =
            Icons
                .article_outlined;
    }

    return Padding(
      padding:
      const EdgeInsets.only(
        top: 80,
      ),

      child: Column(
        children: [
          Icon(
            icon,

            size: 48,

            color:
            const Color(
              0xFFB4BED2,
            ),
          ),

          const SizedBox(
            height: 13,
          ),

          Text(
            message,

            style:
            const TextStyle(
              color:
              textGrey,

              fontSize:
              13,
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================
// VIDEO THUMBNAIL
// ===========================================================

class _VideoThumbnail
    extends StatefulWidget {
  final String videoUrl;

  const _VideoThumbnail({
    super.key,
    required this.videoUrl,
  });

  @override
  State<_VideoThumbnail>
  createState() =>
      _VideoThumbnailState();
}

class _VideoThumbnailState
    extends State<_VideoThumbnail> {
  VideoPlayerController?
  videoController;

  bool initialized = false;
  bool failed = false;
  bool _isRestarting = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(
      covariant _VideoThumbnail oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.videoUrl !=
        widget.videoUrl) {
      _disposeCurrentController();
      _initialize();
    }
  }

  Future<void> _initialize() async {
    try {
      final controller =
      VideoPlayerController.networkUrl(
        Uri.parse(widget.videoUrl),

        // IMPORTANT:
        // Allow multiple video_player instances to play at the same time.
        // Without this, Android audio focus can cause only one video
        // controller to remain actively playing.
        videoPlayerOptions:
        VideoPlayerOptions(
          mixWithOthers: true,
        ),
      );

      videoController = controller;

      controller.addListener(
        _videoListener,
      );

      await controller.initialize();

      await controller.setLooping(
        true,
      );

      await controller.setVolume(
        0.0,
      );

      await controller.play();

      if (!mounted) {
        controller.removeListener(
          _videoListener,
        );
        await controller.dispose();
        return;
      }

      setState(() {
        initialized = true;
        failed = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        failed = true;
        initialized = false;
      });
    }
  }

  void _videoListener() {
    final controller =
        videoController;

    if (controller == null ||
        !controller.value.isInitialized ||
        _isRestarting) {
      return;
    }

    final duration =
        controller.value.duration;
    final position =
        controller.value.position;

    if (duration <= Duration.zero) {
      return;
    }

    if (position >=
        duration -
            const Duration(
              milliseconds: 120,
            )) {
      _restartVideo();
    }
  }

  Future<void> _restartVideo() async {
    final controller =
        videoController;

    if (controller == null ||
        _isRestarting) {
      return;
    }

    _isRestarting = true;

    try {
      await controller.seekTo(
        Duration.zero,
      );

      await controller.play();
    } catch (_) {
      // Ignore one restart failure.
    } finally {
      _isRestarting = false;
    }
  }

  Future<void> _disposeCurrentController() async {
    final controller =
        videoController;

    videoController = null;

    if (controller != null) {
      controller.removeListener(
        _videoListener,
      );

      await controller.dispose();
    }
  }

  @override
  void dispose() {
    final controller =
        videoController;

    if (controller != null) {
      controller.removeListener(
        _videoListener,
      );

      controller.dispose();
    }

    videoController = null;

    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    final controller =
        videoController;

    if (failed) {
      return Container(
        color:
        const Color(
          0xFF1A1A1A,
        ),
        alignment:
        Alignment.center,
        child:
        const Icon(
          Icons.videocam_rounded,
          color:
          Colors.white70,
          size:
          38,
        ),
      );
    }

    if (!initialized ||
        controller == null) {
      return Container(
        color:
        Colors.black,
        alignment:
        Alignment.center,
        child:
        const SizedBox(
          width:
          20,
          height:
          20,
          child:
          CircularProgressIndicator(
            strokeWidth:
            2,
            color:
            Colors.white,
          ),
        ),
      );
    }

    return FittedBox(
      fit:
      BoxFit.cover,
      clipBehavior:
      Clip.hardEdge,
      child:
      SizedBox(
        width:
        controller
            .value
            .size
            .width,
        height:
        controller
            .value
            .size
            .height,
        child:
        VideoPlayer(
          controller,
        ),
      ),
    );
  }
}

// ===========================================================
// PHOTO PREVIEW
// ===========================================================

class _MyPostPhotoPreviewPage
    extends StatefulWidget {
  final List<String> urls;
  final int initialIndex;

  const _MyPostPhotoPreviewPage({
    required this.urls,
    required this.initialIndex,
  });

  @override
  State<_MyPostPhotoPreviewPage>
  createState() =>
      _MyPostPhotoPreviewPageState();
}

class _MyPostPhotoPreviewPageState
    extends State<_MyPostPhotoPreviewPage> {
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
              widget.urls.length,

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
                      widget
                          .urls[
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
              left: 8,
              top: 8,

              child: IconButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                  );
                },

                icon:
                const Icon(
                  Icons
                      .close_rounded,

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
                  '${currentIndex + 1} / ${widget.urls.length}',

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

// ===========================================================
// VIDEO PREVIEW
// ===========================================================

class _MyPostVideoPreviewPage
    extends StatefulWidget {
  final String videoUrl;

  const _MyPostVideoPreviewPage({
    required this.videoUrl,
  });

  @override
  State<_MyPostVideoPreviewPage>
  createState() =>
      _MyPostVideoPreviewPageState();
}

class _MyPostVideoPreviewPageState
    extends State<_MyPostVideoPreviewPage> {
  VideoPlayerController?
  videoController;

  bool initialized = false;
  bool failed = false;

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
        videoPlayerOptions:
        VideoPlayerOptions(
          mixWithOthers: true,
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

      await controller.play();

      if (!mounted) return;

      setState(() {
        initialized = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        failed = true;
      });
    }
  }

  @override
  void dispose() {
    videoController
        ?.dispose();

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
              child: failed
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
              left: 8,
              top: 8,

              child: IconButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                  );
                },

                icon:
                const Icon(
                  Icons
                      .close_rounded,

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