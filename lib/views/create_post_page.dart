import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../controllers/post_controller.dart';
import 'post_preview_page.dart';

class CreatePostPage
    extends StatefulWidget {
  const CreatePostPage({
    super.key,
  });

  @override
  State<CreatePostPage>
  createState() =>
      _CreatePostPageState();
}

class _CreatePostPageState
    extends State<CreatePostPage> {
  final CreatePostController
  controller =
  CreatePostController();

  final TextEditingController
  titleController =
  TextEditingController();

  final TextEditingController
  contentController =
  TextEditingController();

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  static const Color border =
  Color(0xFFE7ECF3);

  bool showMoreOptions = true;
  bool isPublishing = false;

  String fullName = 'Tourist';
  String? avatarUrl;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  @override
  void dispose() {
    titleController.dispose();
    contentController.dispose();

    super.dispose();
  }

  // =========================================================
  // PROFILE
  // =========================================================

  Future<void> _loadProfile() async {
    try {
      final profile =
      await controller
          .getCurrentUserProfile();

      if (!mounted) return;

      setState(() {
        fullName =
            profile['full_name']
                ?.toString() ??
                'Tourist';

        avatarUrl =
            profile['avatar_url']
                ?.toString();
      });
    } catch (_) {}
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message,
      ) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
        behavior:
        SnackBarBehavior.floating,
      ),
    );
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
        child:
        SingleChildScrollView(
          physics:
          const BouncingScrollPhysics(),

          padding:
          const EdgeInsets.fromLTRB(
            18,
            12,
            18,
            28,
          ),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              _buildHeader(),

              const SizedBox(
                height: 20,
              ),

              _buildUserSection(),

              const SizedBox(
                height: 18,
              ),

              _buildTitleSection(),

              const SizedBox(
                height: 16,
              ),

              _buildContentSection(),

              const SizedBox(
                height: 16,
              ),

              _buildMediaSection(),

              const SizedBox(
                height: 16,
              ),

              _buildVisibilitySection(),

              const SizedBox(
                height: 22,
              ),

              _buildMoreOptions(),

              const SizedBox(
                height: 24,
              ),

              _buildPublishButton(),

              const SizedBox(
                height: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 48,

      child: Stack(
        alignment:
        Alignment.center,

        children: [
          const Center(
            child: Text(
              'Create Post',
              style: TextStyle(
                color: navy,
                fontSize: 20,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),

          Align(
            alignment:
            Alignment.centerLeft,

            child: Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    Navigator.of(context).maybePop();
                  },
                  child: const Center(
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: Color(0xFF064A86),
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ),

          Align(
            alignment:
            Alignment.centerRight,

            child: TextButton(
              onPressed: () {
                controller.setTitle(
                  titleController.text,
                );

                controller.setContent(
                  contentController.text,
                );

                final titleError =
                controller.validateTitle(
                  titleController.text,
                );

                if (titleError != null) {
                  _showMessage(
                    titleError,
                  );
                  return;
                }

                final contentError =
                controller.validateContent(
                  contentController.text,
                );

                if (contentError != null) {
                  _showMessage(
                    contentError,
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        PostPreviewPage(
                          fullName:
                          fullName,
                          avatarUrl:
                          avatarUrl,
                          title:
                          titleController
                              .text
                              .trim(),
                          content:
                          contentController
                              .text
                              .trim(),
                          visibility:
                          controller
                              .visibility,
                          allowComments:
                          controller
                              .allowComments,
                          allowSharing:
                          controller
                              .allowSharing,
                          photos:
                          List.of(
                            controller
                                .selectedPhotos,
                          ),
                          video:
                          controller
                              .selectedVideo,
                        ),
                  ),
                );
              },

              child: const Text(
                'Preview',
                style: TextStyle(
                  color: primaryBlue,
                  fontSize: 15,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // USER
  // =========================================================

  Widget _buildUserSection() {
    final bool hasAvatar =
        avatarUrl != null &&
            avatarUrl!.isNotEmpty;

    return Row(
      children: [
        CircleAvatar(
          radius: 29,

          backgroundColor:
          const Color(
            0xFFEAF3FF,
          ),

          backgroundImage: hasAvatar
              ? NetworkImage(
            avatarUrl!,
          )
              : const AssetImage(
            'assets/images/glossy_tiger_explorer_mascot.png',
          ) as ImageProvider,
        ),

        const SizedBox(
          width: 14,
        ),

        Expanded(
          child: Text(
            fullName,

            style:
            const TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TITLE
  // =========================================================

  Widget _buildTitleSection() {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        10,
      ),

      decoration:
      _cardDecoration(),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Text(
                'Post Title',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              SizedBox(
                width: 4,
              ),

              Text(
                '*',
                style: TextStyle(
                  color:
                  Color(
                    0xFFE53935,
                  ),
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 6,
          ),

          TextField(
            controller:
            titleController,

            maxLength: 100,

            textInputAction:
            TextInputAction.next,

            onChanged: (value) {
              controller.setTitle(
                value,
              );

              setState(() {});
            },

            style:
            const TextStyle(
              color: navy,
              fontSize: 14,
              fontWeight:
              FontWeight.w600,
            ),

            decoration:
            InputDecoration(
              border:
              InputBorder.none,

              counterText: '',

              hintText:
              'Give your post a clear title',

              hintStyle:
              const TextStyle(
                color:
                Color(
                  0xFF9AA2B8,
                ),
                fontSize: 13,
                fontWeight:
                FontWeight.w400,
              ),

              contentPadding:
              EdgeInsets.zero,
            ),
          ),

          Align(
            alignment:
            Alignment.centerRight,

            child: Text(
              '${titleController.text.length}/100',

              style:
              const TextStyle(
                color: grey,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CONTENT
  // =========================================================

  Widget _buildContentSection() {
    return Container(
      height: 205,

      padding:
      const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        12,
      ),

      decoration:
      _cardDecoration(),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Text(
                'Content',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
              SizedBox(
                width: 4,
              ),
              Text(
                '*',
                style: TextStyle(
                  color:
                  Color(
                    0xFFE53935,
                  ),
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 6,
          ),

          Expanded(
            child: TextField(
              controller:
              contentController,

              maxLines: null,
              expands: true,
              maxLength: 2000,

              textAlignVertical:
              TextAlignVertical.top,

              onChanged: (value) {
                controller
                    .setContent(
                  value,
                );

                setState(() {});
              },

              style:
              const TextStyle(
                color: navy,
                fontSize: 14,
                height: 1.5,
              ),

              decoration:
              const InputDecoration(
                border:
                InputBorder.none,

                counterText: '',

                hintText:
                "What's on your mind?\n\n"
                    'Share your travel experiences, tips, recommendations, '
                    'or anything about your adventure...',

                hintStyle:
                TextStyle(
                  color:
                  Color(
                    0xFF7581A1,
                  ),
                  height: 1.7,
                  fontSize: 14,
                ),
              ),
            ),
          ),

          Align(
            alignment:
            Alignment.centerRight,

            child: Text(
              '${contentController.text.length}/2000',

              style:
              const TextStyle(
                color: grey,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MEDIA SECTION
  // =========================================================

  Widget _buildMediaSection() {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.all(
        14,
      ),

      decoration:
      _cardDecoration(),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Photos & Videos',

                  style:
                  TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),
              ),

              Text(
                controller.hasVideo
                    ? '1/1 video'
                    : '${controller.photoCount}/10 photos',

                style:
                const TextStyle(
                  color: grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 14,
          ),

          if (!controller.hasMedia)
            _buildMediaSelector(),

          if (controller.hasPhotos)
            _buildPhotoGrid(),

          if (controller.hasVideo)
            _buildVideoCard(),

          if (controller.hasPhotos &&
              controller.photoCount <
                  10) ...[
            const SizedBox(
              height: 10,
            ),

            TextButton.icon(
              onPressed:
              _showPhotoSourcePicker,

              icon:
              const Icon(
                Icons
                    .add_photo_alternate_outlined,
              ),

              label:
              const Text(
                'Add More Photos',
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // EMPTY MEDIA
  // =========================================================

  Widget _buildMediaSelector() {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.symmetric(
        vertical: 28,
      ),

      decoration: BoxDecoration(
        borderRadius:
        BorderRadius.circular(
          18,
        ),

        border: Border.all(
          color:
          const Color(
            0xFFBCD0EE,
          ),
          width: 1.4,
        ),
      ),

      child: Column(
        children: [
          const Icon(
            Icons
                .cloud_upload_outlined,
            size: 40,
            color: primaryBlue,
          ),

          const SizedBox(
            height: 10,
          ),

          const Text(
            'Add photos or a video',

            style: TextStyle(
              color: primaryBlue,
              fontSize: 14,
              fontWeight:
              FontWeight.w700,
            ),
          ),

          const SizedBox(
            height: 5,
          ),

          const Text(
            'Up to 10 photos OR 1 video',

            style: TextStyle(
              color: grey,
              fontSize: 11.5,
            ),
          ),

          const SizedBox(
            height: 16,
          ),

          Row(
            mainAxisAlignment:
            MainAxisAlignment.center,

            children: [
              OutlinedButton.icon(
                onPressed:
                _showPhotoSourcePicker,

                icon:
                const Icon(
                  Icons
                      .photo_library_outlined,
                ),

                label:
                const Text(
                  'Photos',
                ),
              ),

              const SizedBox(
                width: 12,
              ),

              OutlinedButton.icon(
                onPressed:
                _showVideoSourcePicker,

                icon:
                const Icon(
                  Icons
                      .videocam_outlined,
                ),

                label:
                const Text(
                  'Video',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PHOTO SOURCE
  // =========================================================

  void _showPhotoSourcePicker() {
    showModalBottomSheet(
      context: context,

      backgroundColor:
      Colors.white,

      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top:
          Radius.circular(
            24,
          ),
        ),
      ),

      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(
              18,
              12,
              18,
              20,
            ),

            child: Column(
              mainAxisSize:
              MainAxisSize.min,

              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,

                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFD8DCE5,
                      ),

                      borderRadius:
                      BorderRadius
                          .circular(
                        10,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                const Text(
                  'Add Photos',

                  style:
                  TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                ListTile(
                  contentPadding:
                  EdgeInsets.zero,

                  leading:
                  _sourceIcon(
                    Icons
                        .photo_library_outlined,
                  ),

                  title:
                  const Text(
                    'Choose from Gallery',
                  ),

                  subtitle:
                  const Text(
                    'Select up to 10 photos',
                  ),

                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    final error =
                    await controller
                        .selectPhotos();

                    if (!mounted) {
                      return;
                    }

                    setState(() {});

                    if (error !=
                        null) {
                      _showMessage(
                        error,
                      );
                    }
                  },
                ),

                const Divider(),

                ListTile(
                  contentPadding:
                  EdgeInsets.zero,

                  leading:
                  _sourceIcon(
                    Icons
                        .photo_camera_outlined,
                  ),

                  title:
                  const Text(
                    'Take Photo',
                  ),

                  subtitle:
                  const Text(
                    'Take a photo using your camera',
                  ),

                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    final error =
                    await controller
                        .takePhoto();

                    if (!mounted) {
                      return;
                    }

                    setState(() {});

                    if (error !=
                        null) {
                      _showMessage(
                        error,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // VIDEO SOURCE
  // =========================================================

  void _showVideoSourcePicker() {
    showModalBottomSheet(
      context: context,

      backgroundColor:
      Colors.white,

      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top:
          Radius.circular(
            24,
          ),
        ),
      ),

      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(
              18,
              12,
              18,
              20,
            ),

            child: Column(
              mainAxisSize:
              MainAxisSize.min,

              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,

                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFD8DCE5,
                      ),

                      borderRadius:
                      BorderRadius
                          .circular(
                        10,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                const Text(
                  'Add Video',

                  style:
                  TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                ListTile(
                  contentPadding:
                  EdgeInsets.zero,

                  leading:
                  _sourceIcon(
                    Icons
                        .video_library_outlined,
                  ),

                  title:
                  const Text(
                    'Choose from Gallery',
                  ),

                  subtitle:
                  const Text(
                    'Select one video',
                  ),

                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    final error =
                    await controller
                        .selectVideo();

                    if (!mounted) {
                      return;
                    }

                    setState(() {});

                    if (error !=
                        null) {
                      _showMessage(
                        error,
                      );
                    }
                  },
                ),

                const Divider(),

                ListTile(
                  contentPadding:
                  EdgeInsets.zero,

                  leading:
                  _sourceIcon(
                    Icons
                        .videocam_outlined,
                  ),

                  title:
                  const Text(
                    'Record Video',
                  ),

                  subtitle:
                  const Text(
                    'Maximum 60 seconds',
                  ),

                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    final error =
                    await controller
                        .recordVideo();

                    if (!mounted) {
                      return;
                    }

                    setState(() {});

                    if (error !=
                        null) {
                      _showMessage(
                        error,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sourceIcon(
      IconData icon,
      ) {
    return Container(
      width: 46,
      height: 46,

      decoration: BoxDecoration(
        color:
        const Color(
          0xFFEAF3FF,
        ),

        borderRadius:
        BorderRadius.circular(
          14,
        ),
      ),

      child: Icon(
        icon,
        color: primaryBlue,
      ),
    );
  }

  // =========================================================
  // PHOTOS
  // =========================================================

  Widget _buildPhotoGrid() {
    return GridView.builder(
      shrinkWrap: true,

      physics:
      const NeverScrollableScrollPhysics(),

      itemCount:
      controller
          .selectedPhotos
          .length,

      gridDelegate:
      const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 7,
        crossAxisSpacing: 7,
      ),

      itemBuilder:
          (context, index) {
        final photo =
        controller
            .selectedPhotos[
        index];

        return Stack(
          children: [
            Positioned.fill(
              child: Material(
                color:
                Colors.transparent,

                child: InkWell(
                  onTap: () {
                    _showPhotoPreview(
                      index,
                    );
                  },

                  borderRadius:
                  BorderRadius.circular(
                    11,
                  ),

                  child: ClipRRect(
                    borderRadius:
                    BorderRadius.circular(
                      11,
                    ),

                    child:
                    Image.file(
                      File(
                        photo.path,
                      ),
                      fit:
                      BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              top: 5,
              right: 5,

              child: InkWell(
                onTap: () {
                  controller
                      .removePhoto(
                    index,
                  );

                  setState(
                        () {},
                  );
                },

                child: Container(
                  width: 25,
                  height: 25,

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
                    Icons.close,
                    size: 15,
                    color:
                    Colors.white,
                  ),
                ),
              ),
            ),

            const Positioned(
              bottom: 6,
              right: 6,

              child:
              CircleAvatar(
                radius: 12,

                backgroundColor:
                Color(
                  0x88000000,
                ),

                child: Icon(
                  Icons
                      .fullscreen_rounded,
                  color:
                  Colors.white,
                  size: 17,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // =========================================================
  // PHOTO PREVIEW
  // =========================================================

  void _showPhotoPreview(
      int initialIndex,
      ) {
    Navigator.push(
      context,

      MaterialPageRoute(
        builder: (_) =>
            _LocalPhotoPreviewPage(
              photos:
              controller
                  .selectedPhotos
                  .map(
                    (photo) =>
                    File(
                      photo.path,
                    ),
              )
                  .toList(),

              initialIndex:
              initialIndex,
            ),
      ),
    );
  }

  // =========================================================
  // VIDEO CARD
  // =========================================================

  Widget _buildVideoCard() {
    final video =
        controller.selectedVideo;

    if (video == null) {
      return const SizedBox
          .shrink();
    }

    return InkWell(
      onTap: () {
        Navigator.push(
          context,

          MaterialPageRoute(
            builder: (_) =>
                _LocalVideoPreviewPage(
                  file:
                  File(
                    video.path,
                  ),
                ),
          ),
        );
      },

      borderRadius:
      BorderRadius.circular(
        16,
      ),

      child: Container(
        height: 115,

        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFF3F7FD,
          ),

          borderRadius:
          BorderRadius.circular(
            16,
          ),
        ),

        child: Row(
          children: [
            const SizedBox(
              width: 16,
            ),

            Container(
              width: 62,
              height: 62,

              decoration:
              const BoxDecoration(
                color:
                Color(
                  0xFFE1EDFF,
                ),
                shape:
                BoxShape.circle,
              ),

              child:
              const Icon(
                Icons
                    .play_arrow_rounded,
                color:
                primaryBlue,
                size: 39,
              ),
            ),

            const SizedBox(
              width: 14,
            ),

            Expanded(
              child: Column(
                mainAxisAlignment:
                MainAxisAlignment
                    .center,

                crossAxisAlignment:
                CrossAxisAlignment
                    .start,

                children: [
                  Text(
                    video.name,

                    maxLines: 2,

                    overflow:
                    TextOverflow
                        .ellipsis,

                    style:
                    const TextStyle(
                      color: navy,
                      fontSize: 12,
                      fontWeight:
                      FontWeight
                          .w600,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  const Text(
                    'Tap to preview',

                    style:
                    TextStyle(
                      color: grey,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            IconButton(
              onPressed: () {
                controller
                    .removeVideo();

                setState(() {});
              },

              icon:
              const Icon(
                Icons
                    .close_rounded,
                color: grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // VISIBILITY
  // =========================================================

  Widget _buildVisibilitySection() {
    final bool isPublic =
        controller.visibility ==
            'public';

    return InkWell(
      onTap:
      _showVisibilityPicker,

      borderRadius:
      BorderRadius.circular(
        22,
      ),

      child: Container(
        constraints:
        const BoxConstraints(
          minHeight: 65,
        ),

        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
        ),

        decoration:
        _cardDecoration(),

        child: Row(
          children: [
            const Icon(
              Icons
                  .lock_outline_rounded,
              color:
              Color(
                0xFF627199,
              ),
              size: 25,
            ),

            const SizedBox(
              width: 14,
            ),

            const Expanded(
              child: Text(
                'Who can see this post?',

                style:
                TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),

            Icon(
              isPublic
                  ? Icons.public
                  : Icons.groups,

              size: 19,

              color:
              const Color(
                0xFF6E7895,
              ),
            ),

            const SizedBox(
              width: 7,
            ),

            Text(
              isPublic
                  ? 'Public'
                  : 'Friends',

              style:
              const TextStyle(
                color: grey,
                fontSize: 13,
              ),
            ),

            const SizedBox(
              width: 4,
            ),

            const Icon(
              Icons
                  .chevron_right_rounded,
              color: navy,
            ),
          ],
        ),
      ),
    );
  }

  void _showVisibilityPicker() {
    showModalBottomSheet(
      context: context,

      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.all(
              18,
            ),

            child: Column(
              mainAxisSize:
              MainAxisSize.min,

              children: [
                ListTile(
                  leading:
                  const Icon(
                    Icons.public,
                  ),

                  title:
                  const Text(
                    'Public',
                  ),

                  onTap: () {
                    controller
                        .setVisibility(
                      'public',
                    );

                    Navigator.pop(
                      context,
                    );

                    setState(
                          () {},
                    );
                  },
                ),

                ListTile(
                  leading:
                  const Icon(
                    Icons.groups,
                  ),

                  title:
                  const Text(
                    'Friends',
                  ),

                  onTap: () {
                    controller
                        .setVisibility(
                      'friends',
                    );

                    Navigator.pop(
                      context,
                    );

                    setState(
                          () {},
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // MORE OPTIONS
  // =========================================================

  Widget _buildMoreOptions() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,

      children: [
        InkWell(
          onTap: () {
            setState(() {
              showMoreOptions =
              !showMoreOptions;
            });
          },

          child: Row(
            mainAxisSize:
            MainAxisSize.min,

            children: [
              const Text(
                'More Options',

                style:
                TextStyle(
                  color: navy,
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(
                width: 6,
              ),

              AnimatedRotation(
                turns:
                showMoreOptions
                    ? 0.5
                    : 0,

                duration:
                const Duration(
                  milliseconds: 200,
                ),

                child:
                const Icon(
                  Icons
                      .keyboard_arrow_down_rounded,
                  color: primaryBlue,
                ),
              ),
            ],
          ),
        ),

        AnimatedCrossFade(
          duration:
          const Duration(
            milliseconds: 220,
          ),

          crossFadeState:
          showMoreOptions
              ? CrossFadeState
              .showFirst
              : CrossFadeState
              .showSecond,

          firstChild: Padding(
            padding:
            const EdgeInsets.only(
              top: 10,
            ),

            child: Container(
              decoration:
              _cardDecoration(),

              child: Column(
                children: [
                  SwitchListTile(
                    value:
                    controller
                        .allowComments,

                    onChanged:
                        (value) {
                      controller
                          .setAllowComments(
                        value,
                      );

                      setState(
                            () {},
                      );
                    },

                    secondary:
                    const Icon(
                      Icons
                          .chat_bubble_outline_rounded,
                      color:
                      Color(
                        0xFF63729A,
                      ),
                    ),

                    title:
                    const Text(
                      'Allow comments',

                      style:
                      TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight:
                        FontWeight
                            .w600,
                      ),
                    ),
                  ),

                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color:
                    Color(
                      0xFFE7ECF3,
                    ),
                  ),

                  SwitchListTile(
                    value:
                    controller
                        .allowSharing,

                    onChanged:
                        (value) {
                      controller
                          .setAllowSharing(
                        value,
                      );

                      setState(
                            () {},
                      );
                    },

                    secondary:
                    const Icon(
                      Icons
                          .reply_rounded,
                      color:
                      Color(
                        0xFF63729A,
                      ),
                    ),

                    title:
                    const Text(
                      'Allow others to share',

                      style:
                      TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight:
                        FontWeight
                            .w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          secondChild:
          const SizedBox(
            width:
            double.infinity,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // CURRENT POST LOCATION
  // =========================================================

  Future<Position> _getCurrentPostPosition() async {
    final bool serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Please turn on Location Services before publishing.',
      );
    }

    LocationPermission permission =
    await Geolocator.checkPermission();

    if (permission ==
        LocationPermission.denied) {
      permission =
      await Geolocator.requestPermission();
    }

    if (permission ==
        LocationPermission.denied) {
      throw Exception(
        'Location permission is required to publish a nearby post.',
      );
    }

    if (permission ==
        LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
            'Please enable it in your phone settings.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings:
      const LocationSettings(
        accuracy:
        LocationAccuracy.high,
      ),
    );
  }

  Future<void> _saveLocationToLatestPost({
    required double latitude,
    required double longitude,
  }) async {
    final SupabaseClient supabase =
        Supabase.instance.client;

    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'You must be logged in to publish.',
      );
    }

    final dynamic latestPost =
    await supabase
        .from('posts')
        .select('id')
        .eq(
      'user_id',
      user.id,
    )
        .order(
      'created_at',
      ascending: false,
    )
        .limit(1)
        .maybeSingle();

    if (latestPost == null) {
      throw Exception(
        'Post was published, but its location could not be saved.',
      );
    }

    final String postId =
    latestPost['id'].toString();

    await supabase
        .from('posts')
        .update({
      'latitude': latitude,
      'longitude': longitude,
    })
        .eq(
      'id',
      postId,
    )
        .eq(
      'user_id',
      user.id,
    );
  }

  // =========================================================
  // PUBLISH
  // =========================================================

  Widget _buildPublishButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,

      child:
      ElevatedButton(
        onPressed:
        isPublishing
            ? null
            : _publish,

        style:
        ElevatedButton.styleFrom(
          backgroundColor:
          primaryBlue,

          foregroundColor:
          Colors.white,

          disabledBackgroundColor:
          const Color(
            0xFFB3CEF6,
          ),

          elevation: 4,

          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              16,
            ),
          ),
        ),

        child: isPublishing
            ? const SizedBox(
          width: 22,
          height: 22,

          child:
          CircularProgressIndicator(
            strokeWidth: 2.5,
            color:
            Colors.white,
          ),
        )
            : const Row(
          mainAxisAlignment:
          MainAxisAlignment
              .center,

          children: [
            Icon(
              Icons
                  .send_rounded,
              size: 20,
            ),

            SizedBox(
              width: 9,
            ),

            Text(
              'Publish',

              style:
              TextStyle(
                fontSize: 16,
                fontWeight:
                FontWeight
                    .w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _publish() async {
    controller.setTitle(
      titleController.text,
    );

    controller.setContent(
      contentController.text,
    );

    final validationError =
    controller.validatePost();

    if (validationError != null) {
      _showMessage(
        validationError,
      );
      return;
    }

    setState(() {
      isPublishing = true;
    });

    try {
      // Record the user's CURRENT location at the moment
      // the post is published. This is separate from the
      // optional attraction/location tag selected in the UI.
      final Position position =
      await _getCurrentPostPosition();

      await controller
          .publishPost();

      // The existing controller owns the post creation/media flow.
      // After it finishes, attach the captured coordinates to the
      // newest post created by the current user.
      await _saveLocationToLatestPost(
        latitude:
        position.latitude,
        longitude:
        position.longitude,
      );

      if (!mounted) return;

      // Important:
      // return true to Community
      Navigator.pop(
        context,
        true,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
    } finally {
      if (!mounted) return;

      setState(() {
        isPublishing = false;
      });
    }
  }

  // =========================================================
  // CARD DECORATION
  // =========================================================

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,

      borderRadius:
      BorderRadius.circular(
        22,
      ),

      border:
      Border.all(
        color: border,
      ),

      boxShadow:
      const [
        BoxShadow(
          color:
          Color(
            0x0D000000,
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
// LOCAL PHOTO PREVIEW
// ===========================================================

class _LocalPhotoPreviewPage
    extends StatefulWidget {
  final List<File> photos;

  final int initialIndex;

  const _LocalPhotoPreviewPage({
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<_LocalPhotoPreviewPage>
  createState() =>
      _LocalPhotoPreviewPageState();
}

class _LocalPhotoPreviewPageState
    extends State<_LocalPhotoPreviewPage> {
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
              widget.photos.length,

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
                    Image.file(
                      widget
                          .photos[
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

              child:
              IgnorePointer(
                child: Center(
                  child: Text(
                    '${currentIndex + 1} / ${widget.photos.length}',

                    style:
                    const TextStyle(
                      color:
                      Colors.white,
                      fontSize: 15,
                      fontWeight:
                      FontWeight
                          .w600,
                    ),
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
// LOCAL VIDEO PREVIEW
// ===========================================================

class _LocalVideoPreviewPage extends StatefulWidget {
  final File file;

  const _LocalVideoPreviewPage({
    required this.file,
  });

  @override
  State<_LocalVideoPreviewPage> createState() =>
      _LocalVideoPreviewPageState();
}

class _LocalVideoPreviewPageState
    extends State<_LocalVideoPreviewPage> {
  VideoPlayerController? videoController;

  bool initialized = false;
  bool hasError = false;

  String errorMessage = '';

  @override
  void initState() {
    super.initState();

    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      debugPrint(
        'VIDEO PATH: ${widget.file.path}',
      );

      debugPrint(
        'VIDEO EXISTS: ${await widget.file.exists()}',
      );

      debugPrint(
        'VIDEO SIZE: ${await widget.file.length()} bytes',
      );

      final controller =
      VideoPlayerController.file(
        widget.file,
      );

      videoController = controller;

      // Listen for video_player internal errors
      controller.addListener(() {
        final String? playerError =
            controller.value.errorDescription;

        if (playerError != null &&
            playerError.isNotEmpty) {
          debugPrint(
            'VIDEO PLAYER ERROR: $playerError',
          );

          if (mounted) {
            setState(() {
              hasError = true;
              errorMessage = playerError;
            });
          }
        }
      });

      await controller.initialize();

      debugPrint(
        'VIDEO INITIALIZED',
      );

      debugPrint(
        'VIDEO SIZE: '
            '${controller.value.size.width} x '
            '${controller.value.size.height}',
      );

      debugPrint(
        'VIDEO DURATION: '
            '${controller.value.duration}',
      );

      await controller.setLooping(true);

      if (!mounted) return;

      setState(() {
        initialized = true;
        hasError = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'VIDEO INITIALIZE EXCEPTION: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      setState(() {
        hasError = true;
        errorMessage = e.toString();
      });
    }
  }

  @override
  void dispose() {
    videoController?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller =
        videoController;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: hasError
                  ? Padding(
                padding:
                const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize:
                  MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons
                          .error_outline_rounded,
                      color: Colors.white,
                      size: 46,
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    const Text(
                      'Unable to load video',
                      textAlign:
                      TextAlign.center,
                      style: TextStyle(
                        color:
                        Colors.white,
                        fontSize: 17,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    Text(
                      errorMessage,
                      textAlign:
                      TextAlign.center,
                      style:
                      const TextStyle(
                        color:
                        Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              )
                  : !initialized ||
                  controller == null
                  ? const CircularProgressIndicator(
                color:
                Colors.white,
              )
                  : GestureDetector(
                onTap: () {
                  if (controller
                      .value
                      .isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }

                  setState(() {});
                },
                child: Center(
                  child: AspectRatio(
                    aspectRatio:
                    controller
                        .value
                        .aspectRatio,
                    child: VideoPlayer(
                      controller,
                    ),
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
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),

            if (initialized &&
                controller != null)
              Positioned(
                left: 20,
                right: 20,
                bottom: 25,
                child: Column(
                  children: [
                    VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      colors:
                      const VideoProgressColors(
                        playedColor:
                        Colors.white,
                        bufferedColor:
                        Colors.white38,
                        backgroundColor:
                        Colors.white24,
                      ),
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    GestureDetector(
                      onTap: () {
                        if (controller
                            .value
                            .isPlaying) {
                          controller.pause();
                        } else {
                          controller.play();
                        }

                        setState(() {});
                      },
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration:
                        const BoxDecoration(
                          color:
                          Color(0x99000000),
                          shape:
                          BoxShape.circle,
                        ),
                        child: Icon(
                          controller
                              .value
                              .isPlaying
                              ? Icons
                              .pause_rounded
                              : Icons
                              .play_arrow_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}