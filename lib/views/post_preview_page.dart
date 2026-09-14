import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

class PostPreviewPage extends StatelessWidget {
  final String fullName;
  final String? avatarUrl;
  final String title;
  final String content;
  final String visibility;
  final bool allowComments;
  final bool allowSharing;
  final List<XFile> photos;
  final XFile? video;

  const PostPreviewPage({
    super.key,
    required this.fullName,
    required this.avatarUrl,
    required this.title,
    required this.content,
    required this.visibility,
    required this.allowComments,
    required this.allowSharing,
    required this.photos,
    required this.video,
  });

  static const Color navy = Color(0xFF07156B);
  static const Color primaryBlue = Color(0xFF1267F4);
  static const Color textGrey = Color(0xFF6D7895);
  static const Color border = Color(0xFFE8ECF2);
  static const Color disabledGrey = Color(0xFFC5CBD8);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 18),
              _buildInfoBanner(),
              const SizedBox(height: 16),
              _buildPostCard(context),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 19,
                  ),
                  label: const Text(
                    'Back to Editing',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryBlue,
                    side: const BorderSide(
                      color: Color(0xFFBCD0EE),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Center(
            child: Text(
              'Post Preview',
              style: TextStyle(
                color: navy,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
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
                  onTap: () => Navigator.maybePop(context),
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
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F7FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFDCEAFF),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.visibility_outlined,
            color: primaryBlue,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This is how your post will appear after publishing.',
              style: TextStyle(
                color: Color(0xFF52617D),
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCard(BuildContext context) {
    final hasAvatar = avatarUrl != null && avatarUrl!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xFFEAF1FF),
                backgroundImage: hasAvatar
                    ? NetworkImage(avatarUrl!)
                    : const AssetImage(
                  'assets/images/glossy_tiger_explorer_mascot.png',
                ) as ImageProvider,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.trim().isEmpty ? 'Tourist' : fullName,
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Preview · ${visibility == 'friends' ? 'Friends' : 'Public'}',
                      style: const TextStyle(
                        fontSize: 8.5,
                        color: Color(0xFF7D879F),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (title.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              title.trim(),
              style: const TextStyle(
                color: navy,
                fontSize: 16,
                height: 1.35,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if (content.trim().isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              content.trim(),
              style: const TextStyle(
                color: Color(0xFF222C48),
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildPhotoLayout(context),
          ] else if (video != null) ...[
            const SizedBox(height: 12),
            _PreviewVideo(file: File(video!.path)),
          ],
          const SizedBox(height: 12),
          const Divider(
            height: 1,
            color: Color(0xFFE8ECF2),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.favorite_border_rounded,
                size: 20,
                color: textGrey,
              ),
              const SizedBox(width: 5),
              const Text(
                '0',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 18),
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 19,
                color: allowComments ? textGrey : disabledGrey,
              ),
              const SizedBox(width: 5),
              Text(
                '0',
                style: TextStyle(
                  color: allowComments ? textGrey : disabledGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.reply_rounded,
                size: 21,
                color: allowSharing ? textGrey : disabledGrey,
              ),
              const SizedBox(width: 5),
              Text(
                'Share',
                style: TextStyle(
                  color: allowSharing ? textGrey : disabledGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoLayout(BuildContext context) {
    final count = photos.length;

    if (count == 1) {
      return AspectRatio(
        aspectRatio: 1.55,
        child: _photoTile(
          context: context,
          index: 0,
          borderRadius: BorderRadius.circular(14),
        ),
      );
    }

    if (count == 2) {
      return SizedBox(
        height: 210,
        child: Row(
          children: [
            Expanded(
              child: _photoTile(
                context: context,
                index: 0,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(14),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _photoTile(
                context: context,
                index: 1,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (count == 3) {
      return SizedBox(
        height: 250,
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: _photoTile(
                      context: context,
                      index: 0,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: _photoTile(
                      context: context,
                      index: 1,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Expanded(
              child: _photoTile(
                context: context,
                index: 2,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 250,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
        ),
        itemBuilder: (context, index) {
          final isLast = index == 3;
          final remaining = count - 4;

          return Stack(
            fit: StackFit.expand,
            children: [
              _photoTile(
                context: context,
                index: index,
                borderRadius: BorderRadius.only(
                  topLeft:
                  index == 0 ? const Radius.circular(14) : Radius.zero,
                  topRight:
                  index == 1 ? const Radius.circular(14) : Radius.zero,
                  bottomLeft:
                  index == 2 ? const Radius.circular(14) : Radius.zero,
                  bottomRight:
                  index == 3 ? const Radius.circular(14) : Radius.zero,
                ),
              ),
              if (isLast && remaining > 0)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openPhotoPreview(context, index),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x77000000),
                        borderRadius: const BorderRadius.only(
                          bottomRight: Radius.circular(14),
                        ),
                      ),
                      child: Text(
                        '+$remaining',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _photoTile({
    required BuildContext context,
    required int index,
    required BorderRadius borderRadius,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openPhotoPreview(context, index),
        borderRadius: borderRadius,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Image.file(
            File(photos[index].path),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
      ),
    );
  }

  void _openPhotoPreview(
      BuildContext context,
      int initialIndex,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _PreviewPhotoPage(
          photos: photos.map((e) => File(e.path)).toList(),
          initialIndex: initialIndex,
        ),
      ),
    );
  }
}

class _PreviewPhotoPage extends StatefulWidget {
  final List<File> photos;
  final int initialIndex;

  const _PreviewPhotoPage({
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<_PreviewPhotoPage> createState() =>
      _PreviewPhotoPageState();
}

class _PreviewPhotoPageState
    extends State<_PreviewPhotoPage> {
  late final PageController pageController;
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    pageController = PageController(
      initialPage: widget.initialIndex,
    );
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: pageController,
              itemCount: widget.photos.length,
              onPageChanged: (index) {
                setState(() {
                  currentIndex = index;
                });
              },
              itemBuilder: (_, index) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image.file(
                      widget.photos[index],
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
            Positioned(
              top: 18,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    '${currentIndex + 1} / ${widget.photos.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

class _PreviewVideo extends StatefulWidget {
  final File file;

  const _PreviewVideo({
    required this.file,
  });

  @override
  State<_PreviewVideo> createState() =>
      _PreviewVideoState();
}

class _PreviewVideoState
    extends State<_PreviewVideo> {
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
      final videoController =
      VideoPlayerController.file(
        widget.file,
      );

      controller = videoController;

      await videoController.initialize();
      await videoController.setLooping(true);
      await videoController.setVolume(0.0);
      await videoController.play();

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
  Widget build(BuildContext context) {
    final videoController = controller;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(
        minHeight: 210,
        maxHeight: 320,
      ),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasError
          ? const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to preview video',
            style: TextStyle(
              color: Colors.white,
            ),
          ),
        ),
      )
          : !initialized ||
          videoController == null
          ? const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child:
          CircularProgressIndicator(
            color: Colors.white,
          ),
        ),
      )
          : GestureDetector(
        onTap: () async {
          if (videoController
              .value.isPlaying) {
            await videoController.pause();
          } else {
            await videoController.play();
          }

          if (mounted) {
            setState(() {});
          }
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio:
                videoController
                    .value
                    .aspectRatio,
                child: VideoPlayer(
                  videoController,
                ),
              ),
            ),
            if (!videoController
                .value.isPlaying)
              Container(
                width: 54,
                height: 54,
                decoration:
                const BoxDecoration(
                  color:
                  Color(0x99000000),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons
                      .play_arrow_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
          ],
        ),
      ),
    );
  }
}