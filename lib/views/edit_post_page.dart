import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../controllers/post_controller.dart';
import '../models/post_model.dart';

class EditPostPage extends StatefulWidget {
  final String postId;

  const EditPostPage({
    super.key,
    required this.postId,
  });

  @override
  State<EditPostPage> createState() => _EditPostPageState();
}

class _EditPostPageState extends State<EditPostPage> {
  final CreatePostController controller = CreatePostController();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController contentController = TextEditingController();

  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color grey = Color(0xFF75809D);
  static const Color border = Color(0xFFE7ECF3);

  bool showMoreOptions = true;
  bool isLoading = true;
  bool isSaving = false;

  String? loadError;
  Post? post;
  List<PostMedia> existingMedia = [];
  final List<PostMedia> removedMedia = [];

  @override
  void initState() {
    super.initState();
    _loadPost();
  }

  @override
  void dispose() {
    titleController.dispose();
    contentController.dispose();
    super.dispose();
  }

  Future<void> _loadPost() async {
    try {
      final loadedPost = await controller.getPostById(widget.postId);

      if (!mounted) return;

      controller.setTitle(loadedPost.title);
      controller.setContent(loadedPost.content);
      controller.setVisibility(loadedPost.visibility);
      controller.setAllowComments(loadedPost.allowComments);
      controller.setAllowSharing(loadedPost.allowSharing);
      titleController.text = loadedPost.title;
      contentController.text = loadedPost.content;

      setState(() {
        post = loadedPost;
        existingMedia = List<PostMedia>.from(loadedPost.media);
        isLoading = false;
        loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  List<PostMedia> get _existingPhotos => existingMedia
      .where((item) => item.mediaType.toLowerCase() == 'image')
      .toList();

  PostMedia? get _existingVideo {
    for (final item in existingMedia) {
      if (item.mediaType.toLowerCase() == 'video') {
        return item;
      }
    }
    return null;
  }

  int get _totalPhotoCount =>
      _existingPhotos.length + controller.selectedPhotos.length;

  bool get _hasAnyPhotos => _totalPhotoCount > 0;

  bool get _hasAnyVideo =>
      _existingVideo != null || controller.selectedVideo != null;

  bool get _hasAnyMedia => _hasAnyPhotos || _hasAnyVideo;

  void _removeExistingMedia(PostMedia media) {
    setState(() {
      existingMedia.removeWhere((item) => item.mediaId == media.mediaId);
      removedMedia.add(media);
    });
  }

  Future<void> _selectPhotos() async {
    if (_hasAnyVideo) {
      _showMessage('Please remove the video before selecting photos.');
      return;
    }

    final remaining = 10 - _existingPhotos.length;
    if (remaining <= 0) {
      _showMessage('You can upload up to 10 photos only.');
      return;
    }

    final error = await controller.selectPhotos(
      maxTotalPhotos: remaining,
    );

    if (!mounted) return;
    setState(() {});

    if (error != null) {
      _showMessage(error);
    }
  }

  Future<void> _takePhoto() async {
    if (_hasAnyVideo) {
      _showMessage('Please remove the video before taking a photo.');
      return;
    }

    final remaining = 10 - _existingPhotos.length;
    if (remaining <= 0) {
      _showMessage('You can upload up to 10 photos only.');
      return;
    }

    final error = await controller.takePhoto(
      maxTotalPhotos: remaining,
    );

    if (!mounted) return;
    setState(() {});

    if (error != null) {
      _showMessage(error);
    }
  }

  Future<void> _selectVideo() async {
    if (_hasAnyPhotos) {
      _showMessage('Please remove all photos before selecting a video.');
      return;
    }

    if (_hasAnyVideo) {
      _showMessage('Only one video can be attached.');
      return;
    }

    final error = await controller.selectVideo();
    if (!mounted) return;
    setState(() {});

    if (error != null) {
      _showMessage(error);
    }
  }

  Future<void> _recordVideo() async {
    if (_hasAnyPhotos) {
      _showMessage('Please remove all photos before recording a video.');
      return;
    }

    if (_hasAnyVideo) {
      _showMessage('Only one video can be attached.');
      return;
    }

    final error = await controller.recordVideo();
    if (!mounted) return;
    setState(() {});

    if (error != null) {
      _showMessage(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: isLoading
            ? const Center(
          child: CircularProgressIndicator(
            color: primaryBlue,
          ),
        )
            : loadError != null
            ? _buildErrorState()
            : SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildUserSection(),
              const SizedBox(height: 18),
              _buildTitleSection(),
              const SizedBox(height: 16),
              _buildContentSection(),
              const SizedBox(height: 16),
              _buildMediaSection(),
              const SizedBox(height: 16),
              _buildVisibilitySection(),
              const SizedBox(height: 22),
              _buildMoreOptions(),
              const SizedBox(height: 24),
              _buildSaveButton(),
              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 46,
              color: grey,
            ),
            const SizedBox(height: 12),
            Text(
              loadError ?? 'Unable to load post.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: navy,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  isLoading = true;
                  loadError = null;
                });
                _loadPost();
              },
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Center(
            child: Text(
              'Edit Post',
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
                  onTap: () => Navigator.of(context).maybePop(),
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

  Widget _buildUserSection() {
    final loadedPost = post!;
    final hasAvatar = loadedPost.authorAvatarUrl != null &&
        loadedPost.authorAvatarUrl!.isNotEmpty;

    return Row(
      children: [
        CircleAvatar(
          radius: 29,
          backgroundColor: const Color(0xFFEAF3FF),
          backgroundImage: hasAvatar
              ? NetworkImage(loadedPost.authorAvatarUrl!)
              : const AssetImage(
            'assets/images/glossy_tiger_explorer_mascot.png',
          ) as ImageProvider,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            loadedPost.authorName,
            style: const TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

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
            const InputDecoration(
              border:
              InputBorder.none,
              counterText: '',
              hintText:
              'Give your post a clear title',
              hintStyle:
              TextStyle(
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

  Widget _buildContentSection() {
    return Container(
      height: 205,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: _cardDecoration(),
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
              SizedBox(width: 4),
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
          const SizedBox(height: 6),
          Expanded(
            child: TextField(
              controller: contentController,
              maxLines: null,
              expands: true,
              maxLength: 2000,
              textAlignVertical: TextAlignVertical.top,
              onChanged: (value) {
                controller.setContent(value);
                setState(() {});
              },
              style: const TextStyle(
                color: navy,
                fontSize: 14,
                height: 1.5,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                hintText: "What's on your mind?",
                hintStyle: TextStyle(
                  color: Color(0xFF7581A1),
                  height: 1.7,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${contentController.text.length}/2000',
              style: const TextStyle(
                color: grey,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaSection() {
    final video = _existingVideo;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Photos & Videos',
                  style: TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                _hasAnyVideo
                    ? '1/1 video'
                    : '$_totalPhotoCount/10 photos',
                style: const TextStyle(
                  color: grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!_hasAnyMedia) _buildMediaSelector(),
          if (_hasAnyPhotos) _buildPhotoGrid(),
          if (video != null) _buildExistingVideoCard(video),
          if (video == null && controller.selectedVideo != null)
            _buildLocalVideoCard(),
          if (_hasAnyPhotos && _totalPhotoCount < 10) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _showPhotoSourcePicker,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add More Photos'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMediaSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFBCD0EE),
          width: 1.4,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_upload_outlined,
            size: 40,
            color: primaryBlue,
          ),
          const SizedBox(height: 10),
          const Text(
            'Add photos or a video',
            style: TextStyle(
              color: primaryBlue,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Up to 10 photos OR 1 video',
            style: TextStyle(
              color: grey,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _showPhotoSourcePicker,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Photos'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _showVideoSourcePicker,
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Video'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGrid() {
    final existingPhotos = _existingPhotos;
    final localPhotos = controller.selectedPhotos;
    final total = existingPhotos.length + localPhotos.length;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: total,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 7,
        crossAxisSpacing: 7,
      ),
      itemBuilder: (context, index) {
        final isExisting = index < existingPhotos.length;

        if (isExisting) {
          final media = existingPhotos[index];
          return _buildExistingPhotoTile(media);
        }

        final localIndex = index - existingPhotos.length;
        return _buildLocalPhotoTile(localIndex);
      },
    );
  }

  Widget _buildExistingPhotoTile(PostMedia media) {
    return Stack(
      children: [
        Positioned.fill(
          child: InkWell(
            onTap: () {
              _openPhotoPreview(
                initialIndex: _existingPhotos.indexWhere(
                      (item) => item.mediaId == media.mediaId,
                ),
              );
            },
            borderRadius: BorderRadius.circular(11),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.network(
                media.mediaUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFFF2F5FA),
                  child: const Icon(
                    Icons.broken_image_outlined,
                    color: grey,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 5,
          right: 5,
          child: _removeCircle(
            onTap: () => _removeExistingMedia(media),
          ),
        ),
      ],
    );
  }

  Widget _buildLocalPhotoTile(int index) {
    final photo = controller.selectedPhotos[index];

    return Stack(
      children: [
        Positioned.fill(
          child: InkWell(
            onTap: () {
              _openPhotoPreview(
                initialIndex: _existingPhotos.length + index,
              );
            },
            borderRadius: BorderRadius.circular(11),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.file(
                File(photo.path),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        Positioned(
          top: 5,
          right: 5,
          child: _removeCircle(
            onTap: () {
              controller.removePhoto(index);
              setState(() {});
            },
          ),
        ),
      ],
    );
  }


  List<_EditPhotoPreviewItem> _getPreviewPhotos() {
    return [
      ..._existingPhotos.map(
            (media) => _EditPhotoPreviewItem.network(
          media.mediaUrl,
        ),
      ),
      ...controller.selectedPhotos.map(
            (photo) => _EditPhotoPreviewItem.local(
          File(photo.path),
        ),
      ),
    ];
  }

  void _openPhotoPreview({
    required int initialIndex,
  }) {
    final photos = _getPreviewPhotos();

    if (photos.isEmpty) {
      return;
    }

    final safeIndex =
    initialIndex.clamp(0, photos.length - 1);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _EditPhotoPreviewPage(
          photos: photos,
          initialIndex: safeIndex,
        ),
      ),
    );
  }

  Widget _removeCircle({required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 25,
        height: 25,
        decoration: const BoxDecoration(
          color: Color(0x99000000),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.close,
          size: 15,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildExistingVideoCard(PostMedia media) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _NetworkVideoPreviewPage(
              videoUrl: media.mediaUrl,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 115,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FD),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            _videoIcon(),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Existing video',
                    style: TextStyle(
                      color: navy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Tap to preview',
                    style: TextStyle(
                      color: grey,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _removeExistingMedia(media),
              icon: const Icon(
                Icons.close_rounded,
                color: grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalVideoCard() {
    final video = controller.selectedVideo!;

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _LocalVideoPreviewPage(
              file: File(video.path),
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 115,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FD),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            _videoIcon(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: navy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Tap to preview',
                    style: TextStyle(
                      color: grey,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                controller.removeVideo();
                setState(() {});
              },
              icon: const Icon(
                Icons.close_rounded,
                color: grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _videoIcon() {
    return Container(
      width: 62,
      height: 62,
      decoration: const BoxDecoration(
        color: Color(0xFFE1EDFF),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.play_arrow_rounded,
        color: primaryBlue,
        size: 39,
      ),
    );
  }

  void _showPhotoSourcePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bottomSheetHandle(),
                const SizedBox(height: 20),
                const Text(
                  'Add Photos',
                  style: TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _sourceIcon(Icons.photo_library_outlined),
                  title: const Text('Choose from Gallery'),
                  subtitle: const Text('Select up to 10 photos'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _selectPhotos();
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _sourceIcon(Icons.photo_camera_outlined),
                  title: const Text('Take Photo'),
                  subtitle: const Text('Take a photo using your camera'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _takePhoto();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showVideoSourcePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bottomSheetHandle(),
                const SizedBox(height: 20),
                const Text(
                  'Add Video',
                  style: TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _sourceIcon(Icons.video_library_outlined),
                  title: const Text('Choose from Gallery'),
                  subtitle: const Text('Select one video'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _selectVideo();
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _sourceIcon(Icons.videocam_outlined),
                  title: const Text('Record Video'),
                  subtitle: const Text('Maximum 60 seconds'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _recordVideo();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bottomSheetHandle() {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        decoration: BoxDecoration(
          color: const Color(0xFFD8DCE5),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _sourceIcon(IconData icon) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        icon,
        color: primaryBlue,
      ),
    );
  }

  Widget _buildVisibilitySection() {
    final isPublic = controller.visibility == 'public';

    return InkWell(
      onTap: _showVisibilityPicker,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        constraints: const BoxConstraints(minHeight: 65),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              color: Color(0xFF627199),
              size: 25,
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text(
                'Who can see this post?',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              isPublic ? Icons.public : Icons.groups,
              size: 19,
              color: const Color(0xFF6E7895),
            ),
            const SizedBox(width: 7),
            Text(
              isPublic ? 'Public' : 'Friends',
              style: const TextStyle(
                color: grey,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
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
      backgroundColor: Colors.white,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.public),
                  title: const Text('Public'),
                  onTap: () {
                    controller.setVisibility('public');
                    Navigator.pop(context);
                    setState(() {});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.groups),
                  title: const Text('Friends'),
                  onTap: () {
                    controller.setVisibility('friends');
                    Navigator.pop(context);
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMoreOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              showMoreOptions = !showMoreOptions;
            });
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'More Options',
                style: TextStyle(
                  color: navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: showMoreOptions ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: primaryBlue,
                ),
              ),
            ],
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 220),
          crossFadeState: showMoreOptions
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              decoration: _cardDecoration(),
              child: Column(
                children: [
                  SwitchListTile(
                    value: controller.allowComments,
                    onChanged: (value) {
                      controller.setAllowComments(value);
                      setState(() {});
                    },
                    secondary: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: Color(0xFF63729A),
                    ),
                    title: const Text(
                      'Allow comments',
                      style: TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: Color(0xFFE7ECF3),
                  ),
                  SwitchListTile(
                    value: controller.allowSharing,
                    onChanged: (value) {
                      controller.setAllowSharing(value);
                      setState(() {});
                    },
                    secondary: const Icon(
                      Icons.reply_rounded,
                      color: Color(0xFF63729A),
                    ),
                    title: const Text(
                      'Allow others to share',
                      style: TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          secondChild: const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: isSaving ? null : _saveChanges,
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFB3CEF6),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: isSaving
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.white,
          ),
        )
            : const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.save_rounded,
              size: 20,
            ),
            SizedBox(width: 9),
            Text(
              'Save Changes',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveChanges() async {
    final title =
    titleController.text.trim();

    final content =
    contentController.text.trim();

    controller.setTitle(
      title,
    );

    controller.setContent(
      content,
    );

    final titleError =
    controller.validateTitle(
      title,
    );

    if (titleError != null) {
      _showMessage(
        titleError,
      );
      return;
    }

    final contentError =
    controller.validateContent(
      content,
    );

    if (contentError != null) {
      _showMessage(
        contentError,
      );
      return;
    }

    if (_hasAnyPhotos && _hasAnyVideo) {
      _showMessage('You can attach photos OR one video, not both.');
      return;
    }

    if (_totalPhotoCount > 10) {
      _showMessage('Maximum 10 photos are allowed.');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await controller.saveEditedPost(
        postId: widget.postId,
        title: title,
        content: content,
        visibility: controller.visibility,
        allowComments: controller.allowComments,
        allowSharing: controller.allowSharing,
        removedMedia: removedMedia,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        isSaving = false;
      });
    }
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: border),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D000000),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );
  }
}


class _EditPhotoPreviewItem {
  final String? imageUrl;
  final File? file;

  const _EditPhotoPreviewItem._({
    this.imageUrl,
    this.file,
  });

  factory _EditPhotoPreviewItem.network(
      String imageUrl,
      ) {
    return _EditPhotoPreviewItem._(
      imageUrl: imageUrl,
    );
  }

  factory _EditPhotoPreviewItem.local(
      File file,
      ) {
    return _EditPhotoPreviewItem._(
      file: file,
    );
  }

  bool get isNetwork =>
      imageUrl != null &&
          imageUrl!.isNotEmpty;
}

class _EditPhotoPreviewPage
    extends StatefulWidget {
  final List<_EditPhotoPreviewItem> photos;
  final int initialIndex;

  const _EditPhotoPreviewPage({
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<_EditPhotoPreviewPage> createState() =>
      _EditPhotoPreviewPageState();
}

class _EditPhotoPreviewPageState
    extends State<_EditPhotoPreviewPage> {
  late final PageController pageController;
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
                  (context, index) {
                final photo =
                widget.photos[index];

                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,

                  child: Center(
                    child: photo.isNetwork
                        ? Image.network(
                      photo.imageUrl!,
                      width:
                      double.infinity,
                      fit:
                      BoxFit.contain,
                      errorBuilder:
                          (_, __, ___) {
                        return const Center(
                          child: Icon(
                            Icons
                                .broken_image_outlined,
                            color:
                            Colors.white70,
                            size: 48,
                          ),
                        );
                      },
                    )
                        : Image.file(
                      photo.file!,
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
                    '${currentIndex + 1} / '
                        '${widget.photos.length}',

                    style:
                    const TextStyle(
                      color:
                      Colors.white,
                      fontSize: 15,
                      fontWeight:
                      FontWeight.w600,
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

class _NetworkVideoPreviewPage extends StatefulWidget {
  final String videoUrl;

  const _NetworkVideoPreviewPage({
    required this.videoUrl,
  });

  @override
  State<_NetworkVideoPreviewPage> createState() =>
      _NetworkVideoPreviewPageState();
}

class _NetworkVideoPreviewPageState
    extends State<_NetworkVideoPreviewPage> {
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
      final videoController = VideoPlayerController.networkUrl(
        Uri.parse(widget.videoUrl),
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: true,
        ),
      );

      controller = videoController;
      await videoController.initialize();
      await videoController.setLooping(true);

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
    return _VideoPreviewScaffold(
      controller: controller,
      initialized: initialized,
      hasError: hasError,
    );
  }
}

class _LocalVideoPreviewPage extends StatefulWidget {
  final File file;

  const _LocalVideoPreviewPage({
    required this.file,
  });

  @override
  State<_LocalVideoPreviewPage> createState() =>
      _LocalVideoPreviewPageState();
}

class _LocalVideoPreviewPageState extends State<_LocalVideoPreviewPage> {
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
      final videoController = VideoPlayerController.file(widget.file);
      controller = videoController;
      await videoController.initialize();
      await videoController.setLooping(true);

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
    return _VideoPreviewScaffold(
      controller: controller,
      initialized: initialized,
      hasError: hasError,
    );
  }
}

class _VideoPreviewScaffold extends StatefulWidget {
  final VideoPlayerController? controller;
  final bool initialized;
  final bool hasError;

  const _VideoPreviewScaffold({
    required this.controller,
    required this.initialized,
    required this.hasError,
  });

  @override
  State<_VideoPreviewScaffold> createState() =>
      _VideoPreviewScaffoldState();
}

class _VideoPreviewScaffoldState extends State<_VideoPreviewScaffold> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: widget.hasError
                  ? const Text(
                'Unable to load video',
                style: TextStyle(color: Colors.white),
              )
                  : !widget.initialized || controller == null
                  ? const CircularProgressIndicator(
                color: Colors.white,
              )
                  : GestureDetector(
                onTap: () async {
                  if (controller.value.isPlaying) {
                    await controller.pause();
                  } else {
                    await controller.play();
                  }
                  if (mounted) setState(() {});
                },
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              ),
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
            if (widget.initialized && controller != null)
              Positioned(
                left: 20,
                right: 20,
                bottom: 25,
                child: Column(
                  children: [
                    VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      colors: const VideoProgressColors(
                        playedColor: Colors.white,
                        bufferedColor: Colors.white38,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () async {
                        if (controller.value.isPlaying) {
                          await controller.pause();
                        } else {
                          await controller.play();
                        }
                        if (mounted) setState(() {});
                      },
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          color: Color(0x99000000),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          controller.value.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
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