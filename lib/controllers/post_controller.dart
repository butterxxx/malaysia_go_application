import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/post_model.dart';

class CreatePostController {
  final SupabaseClient supabase = Supabase.instance.client;

  final ImagePicker _imagePicker = ImagePicker();

  static const String postMediaBucket = 'post-media';

  // =========================================================
  // FORM STATE
  // =========================================================

  String content = '';
  String visibility = 'public';

  String? selectedAttractionId;
  String? selectedLocationName;

  bool allowComments = true;
  bool allowSharing = true;

  final List<XFile> selectedPhotos = [];

  XFile? selectedVideo;

  // =========================================================
  // GETTERS
  // =========================================================

  bool get hasPhotos => selectedPhotos.isNotEmpty;

  bool get hasVideo => selectedVideo != null;

  bool get hasMedia => hasPhotos || hasVideo;

  int get photoCount => selectedPhotos.length;

  // =========================================================
  // CONTENT
  // =========================================================

  void setContent(String value) {
    content = value;
  }

  // =========================================================
  // SELECT PHOTOS FROM GALLERY
  // =========================================================

  Future<String?> selectPhotos() async {
    if (hasVideo) {
      return 'Please remove the video before selecting photos.';
    }

    if (selectedPhotos.length >= 10) {
      return 'You can upload up to 10 photos only.';
    }

    try {
      final List<XFile> files =
      await _imagePicker.pickMultiImage(
        imageQuality: 90,
      );

      if (files.isEmpty) {
        return null;
      }

      final int remaining =
          10 - selectedPhotos.length;

      selectedPhotos.addAll(
        files.take(remaining),
      );

      if (files.length > remaining) {
        return 'Maximum 10 photos are allowed. '
            'Only the first $remaining photo(s) were added.';
      }

      return null;
    } catch (e) {
      return 'Unable to select photos: $e';
    }
  }

  // =========================================================
  // TAKE PHOTO
  // =========================================================

  Future<String?> takePhoto() async {
    if (hasVideo) {
      return 'Please remove the video before taking a photo.';
    }

    if (selectedPhotos.length >= 10) {
      return 'You can upload up to 10 photos only.';
    }

    try {
      final XFile? photo =
      await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );

      if (photo == null) {
        return null;
      }

      selectedPhotos.add(photo);

      return null;
    } catch (e) {
      return 'Unable to take photo: $e';
    }
  }

  // =========================================================
  // REMOVE PHOTO
  // =========================================================

  void removePhoto(int index) {
    if (index < 0 ||
        index >= selectedPhotos.length) {
      return;
    }

    selectedPhotos.removeAt(index);
  }

  // =========================================================
  // SELECT VIDEO FROM GALLERY
  // =========================================================

  Future<String?> selectVideo() async {
    if (hasPhotos) {
      return 'Please remove all photos before selecting a video.';
    }

    if (hasVideo) {
      return 'Only one video can be attached.';
    }

    try {
      final XFile? file =
      await _imagePicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(
          seconds: 60,
        ),
      );

      if (file == null) {
        return null;
      }

      selectedVideo = file;

      return null;
    } catch (e) {
      return 'Unable to select video: $e';
    }
  }

  // =========================================================
  // RECORD VIDEO
  // =========================================================

  Future<String?> recordVideo() async {
    if (hasPhotos) {
      return 'Please remove all photos before recording a video.';
    }

    if (hasVideo) {
      return 'Only one video can be attached.';
    }

    try {
      final XFile? video =
      await _imagePicker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(
          seconds: 60,
        ),
      );

      if (video == null) {
        return null;
      }

      selectedVideo = video;

      return null;
    } catch (e) {
      return 'Unable to record video: $e';
    }
  }

  // =========================================================
  // REMOVE VIDEO
  // =========================================================

  void removeVideo() {
    selectedVideo = null;
  }

  // =========================================================
  // LOCATION
  // =========================================================

  void setLocation({
    required String attractionId,
    required String locationName,
  }) {
    selectedAttractionId =
        attractionId;

    selectedLocationName =
        locationName;
  }

  void removeLocation() {
    selectedAttractionId = null;
    selectedLocationName = null;
  }

  // =========================================================
  // VISIBILITY
  // =========================================================

  void setVisibility(String value) {
    visibility = value;
  }

  // =========================================================
  // MORE OPTIONS
  // =========================================================

  void setAllowComments(bool value) {
    allowComments = value;
  }

  void setAllowSharing(bool value) {
    allowSharing = value;
  }

  // =========================================================
  // VALIDATE
  // =========================================================

  String? validatePost() {
    if (content.trim().isEmpty) {
      return 'Please enter your post content.';
    }

    if (content.trim().length > 2000) {
      return 'Post content cannot exceed 2000 characters.';
    }

    if (selectedPhotos.length > 10) {
      return 'Maximum 10 photos are allowed.';
    }

    if (hasPhotos && hasVideo) {
      return 'You can attach photos OR one video, not both.';
    }

    return null;
  }

  // =========================================================
  // CREATE POST
  // =========================================================

  Future<String> createPost() async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final validationError =
    validatePost();

    if (validationError != null) {
      throw Exception(
        validationError,
      );
    }

    final Post post = Post(
      userId: user.id,
      content: content.trim(),
      attractionId:
      selectedAttractionId,
      visibility: visibility,
      status: 'published',
      allowComments:
      allowComments,
      allowSharing:
      allowSharing,
    );

    final response =
    await supabase
        .from('posts')
        .insert(
      post.toInsertJson(),
    )
        .select()
        .single();

    return response['id']
        .toString();
  }

  // =========================================================
  // UPLOAD POST MEDIA
  // =========================================================

  Future<void> uploadPostMedia(
      String postId,
      ) async {
    if (!hasMedia) {
      return;
    }

    // Photos
    if (hasPhotos) {
      for (final photo
      in selectedPhotos) {
        await _uploadSingleMedia(
          postId: postId,
          file: photo,
          mediaType: 'image',
        );
      }

      return;
    }

    // Video
    if (hasVideo &&
        selectedVideo != null) {
      await _uploadSingleMedia(
        postId: postId,
        file: selectedVideo!,
        mediaType: 'video',
      );
    }
  }

  // =========================================================
  // UPLOAD SINGLE FILE
  // =========================================================

  Future<void> _uploadSingleMedia({
    required String postId,
    required XFile file,
    required String mediaType,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final String extension =
    file.name.contains('.')
        ? file.name
        .split('.')
        .last
        .toLowerCase()
        : mediaType == 'video'
        ? 'mp4'
        : 'jpg';

    final String fileName =
        '${DateTime.now().microsecondsSinceEpoch}.$extension';

    final String storagePath =
        '${user.id}/$postId/$fileName';

    await supabase.storage
        .from(
      postMediaBucket,
    )
        .upload(
      storagePath,
      File(file.path),
    );

    final String publicUrl =
    supabase.storage
        .from(
      postMediaBucket,
    )
        .getPublicUrl(
      storagePath,
    );

    await supabase
        .from('post_media')
        .insert({
      'post_id': postId,
      'media_url': publicUrl,
      'media_type': mediaType,
    });
  }

  // =========================================================
  // COMPLETE PUBLISH
  // =========================================================

  Future<String> publishPost() async {
    String? createdPostId;

    try {
      createdPostId =
      await createPost();

      await uploadPostMedia(
        createdPostId,
      );

      return createdPostId;
    } catch (e) {
      // If media upload fails after creating post,
      // remove the incomplete post.

      if (createdPostId != null) {
        try {
          await supabase
              .from('posts')
              .delete()
              .eq(
            'id',
            createdPostId,
          );
        } catch (_) {}
      }

      rethrow;
    }
  }

  // =========================================================
  // CURRENT PROFILE
  // =========================================================

  Future<Map<String, dynamic>>
  getCurrentUserProfile() async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    final response =
    await supabase
        .from('profiles')
        .select(
      'full_name, avatar_url',
    )
        .eq(
      'id',
      user.id,
    )
        .single();

    return Map<String, dynamic>.from(
      response,
    );
  }

  // =========================================================
  // ATTRACTIONS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getAttractions() async {
    final response =
    await supabase
        .from('attractions')
        .select(
      'id, name',
    )
        .order('name');

    return List<Map<String, dynamic>>.from(
      response,
    );
  }

  // =========================================================
  // GET POST
  // =========================================================

  Future<Post> getPostById(
      String postId,
      ) async {
    final response =
    await supabase
        .from('posts')
        .select()
        .eq(
      'id',
      postId,
    )
        .single();

    return Post.fromJson(
      response,
    );
  }
}