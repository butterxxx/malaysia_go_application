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

  String title = '';
  String content = '';
  String visibility = 'public';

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
  // TITLE / CONTENT
  // =========================================================

  void setTitle(String value) {
    title = value;
  }

  void setContent(String value) {
    content = value;
  }

  String? validateTitle(
      String value,
      ) {
    final clean =
    value.trim();

    if (clean.isEmpty) {
      return 'Please enter a post title.';
    }

    if (clean.length < 3) {
      return 'Post title must be at least 3 characters.';
    }

    if (clean.length > 100) {
      return 'Post title cannot exceed 100 characters.';
    }

    if (!_containsEnoughLetters(
      clean,
      minimumLetters: 2,
    )) {
      return 'Post title must contain meaningful words, not only numbers or symbols.';
    }

    if (_isMostlyNumbers(
      clean,
    )) {
      return 'Post title cannot consist mostly of numbers.';
    }

    if (_looksLikeRepeatedJunk(
      clean,
    )) {
      return 'Please enter a meaningful post title.';
    }

    return null;
  }

  String? validateContent(
      String value,
      ) {
    final clean =
    value.trim();

    if (clean.isEmpty) {
      return 'Please enter your post content.';
    }

    if (clean.length < 10) {
      return 'Post content must be at least 10 characters.';
    }

    if (clean.length > 2000) {
      return 'Post content cannot exceed 2000 characters.';
    }

    if (!_containsEnoughLetters(
      clean,
      minimumLetters: 5,
    )) {
      return 'Post content must contain meaningful text, not only numbers or symbols.';
    }

    if (_isMostlyNumbers(
      clean,
    )) {
      return 'Post content cannot consist mostly of numbers.';
    }

    if (_looksLikeRepeatedJunk(
      clean,
    )) {
      return 'Please enter meaningful post content.';
    }

    return null;
  }

  bool _containsEnoughLetters(
      String value, {
        required int minimumLetters,
      }) {
    final matches =
    RegExp(
      r'[A-Za-z\u00C0-\u024F\u3400-\u4DBF\u4E00-\u9FFF\u0B80-\u0BFF]',
    ).allMatches(
      value,
    );

    return matches.length >=
        minimumLetters;
  }

  bool _isMostlyNumbers(
      String value,
      ) {
    final letters =
        RegExp(
          r'[A-Za-z\u00C0-\u024F\u3400-\u4DBF\u4E00-\u9FFF\u0B80-\u0BFF]',
        ).allMatches(
          value,
        ).length;

    final digits =
        RegExp(
          r'[0-9]',
        ).allMatches(
          value,
        ).length;

    return digits >= 6 &&
        digits >
            letters * 2;
  }

  bool _looksLikeRepeatedJunk(
      String value,
      ) {
    final compact =
    value
        .toLowerCase()
        .replaceAll(
      RegExp(
        r'[^A-Za-z0-9\u00C0-\u024F\u3400-\u4DBF\u4E00-\u9FFF\u0B80-\u0BFF]',
      ),
      '',
    );

    if (compact.length < 8) {
      return false;
    }

    final unique =
    compact.split('').toSet();

    return unique.length <= 2;
  }

  // =========================================================
  // SELECT PHOTOS FROM GALLERY
  // =========================================================

  Future<String?> selectPhotos({
    int maxTotalPhotos = 10,
  }) async {
    if (hasVideo) {
      return 'Please remove the video before selecting photos.';
    }

    if (selectedPhotos.length >= maxTotalPhotos) {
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
          maxTotalPhotos - selectedPhotos.length;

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

  Future<String?> takePhoto({
    int maxTotalPhotos = 10,
  }) async {
    if (hasVideo) {
      return 'Please remove the video before taking a photo.';
    }

    if (selectedPhotos.length >= maxTotalPhotos) {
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
    final titleError =
    validateTitle(
      title,
    );

    if (titleError != null) {
      return titleError;
    }

    final contentError =
    validateContent(
      content,
    );

    if (contentError != null) {
      return contentError;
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
      title: title.trim(),
      content: content.trim(),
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
  // GET POST
  // =========================================================

  Future<Post> getPostById(
      String postId,
      ) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('User not logged in.');
    }

    final response = await supabase
        .from('posts')
        .select('''
          id,
          user_id,
          title,
          content,
          visibility,
          status,
          allow_comments,
          allow_sharing,
          latitude,
          longitude,
          location_name,
          created_at,
          updated_at,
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
        ''')
        .eq('id', postId)
        .eq('is_deleted', false)
        .single();

    return Post.fromJson(
      Map<String, dynamic>.from(response),
    );
  }

  // =========================================================
  // UPDATE POST
  // =========================================================

  Future<void> updatePost({
    required String postId,
    required String title,
    required String content,
    required String visibility,
    required bool allowComments,
    required bool allowSharing,
  }) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('User not logged in.');
    }

    final cleanTitle =
    title.trim();

    final cleanContent =
    content.trim();

    final titleError =
    validateTitle(
      cleanTitle,
    );

    if (titleError != null) {
      throw Exception(
        titleError,
      );
    }

    final contentError =
    validateContent(
      cleanContent,
    );

    if (contentError != null) {
      throw Exception(
        contentError,
      );
    }

    // GPS fields are intentionally not updated here.
    // Editing a post keeps its original latitude and longitude.
    await supabase
        .from('posts')
        .update({
      'title': cleanTitle,
      'content': cleanContent,
      'visibility': visibility,
      'allow_comments': allowComments,
      'allow_sharing': allowSharing,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    })
        .eq('id', postId)
        .eq('user_id', user.id)
        .eq('is_deleted', false);
  }

  // =========================================================
  // DELETE EXISTING POST MEDIA
  // =========================================================

  Future<void> deletePostMedia(
      PostMedia media,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    // =======================================================
    // 1. VERIFY THAT THIS MEDIA BELONGS TO CURRENT USER'S POST
    // =======================================================

    final ownedPost =
    await supabase
        .from('posts')
        .select('id')
        .eq(
      'id',
      media.postId,
    )
        .eq(
      'user_id',
      user.id,
    )
        .eq(
      'is_deleted',
      false,
    )
        .maybeSingle();

    if (ownedPost == null) {
      throw Exception(
        'You do not have permission to remove this media.',
      );
    }

    // =======================================================
    // 2. DELETE THE post_media DATABASE ROW FIRST
    //
    // Using select() allows us to verify that a row was
    // actually deleted. Without this, an RLS policy can block
    // the DELETE and the client may appear to continue normally.
    // =======================================================

    final deletedRows =
    await supabase
        .from('post_media')
        .delete()
        .eq(
      'id',
      media.mediaId,
    )
        .eq(
      'post_id',
      media.postId,
    )
        .select(
      'id, post_id, media_url',
    );

    if ((deletedRows as List).isEmpty) {
      throw Exception(
        'Unable to remove this media from the post. '
            'Please check the post_media DELETE RLS policy.',
      );
    }

    // =======================================================
    // 3. DELETE THE ACTUAL FILE FROM STORAGE
    //
    // The DB row is already gone, so the photo cannot appear
    // in the post anymore even if Storage cleanup fails.
    // =======================================================

    final storagePath =
    _extractStoragePathFromPublicUrl(
      media.mediaUrl,
    );

    if (storagePath != null &&
        storagePath.isNotEmpty) {
      try {
        await supabase.storage
            .from(postMediaBucket)
            .remove([
          storagePath,
        ]);
      } catch (_) {
        // Do not fail the whole edit after the DB row
        // has already been removed successfully.
      }
    }
  }

  String? _extractStoragePathFromPublicUrl(
      String mediaUrl,
      ) {
    try {
      final uri = Uri.parse(mediaUrl);
      final marker =
          '/storage/v1/object/public/$postMediaBucket/';
      final index = uri.path.indexOf(marker);

      if (index == -1) {
        return null;
      }

      final encodedPath = uri.path.substring(
        index + marker.length,
      );

      return Uri.decodeComponent(encodedPath);
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // COMPLETE EDIT
  // =========================================================

  Future<void> saveEditedPost({
    required String postId,
    required String title,
    required String content,
    required String visibility,
    required bool allowComments,
    required bool allowSharing,
    required List<PostMedia> removedMedia,
  }) async {
    // 1. Update the main post fields.
    await updatePost(
      postId: postId,
      title: title,
      content: content,
      visibility: visibility,
      allowComments: allowComments,
      allowSharing: allowSharing,
    );

    // 2. Permanently remove existing media that the user
    // deleted from the Edit Post page.
    for (final media in removedMedia) {
      await deletePostMedia(
        media,
      );
    }

    // 3. Upload any newly selected photos/video.
    await uploadPostMedia(
      postId,
    );
  }
}