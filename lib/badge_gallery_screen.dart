import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../database/database_link.dart';

class BadgeGalleryScreen extends StatefulWidget {
  final String userId;

  const BadgeGalleryScreen({
    super.key,
    required this.userId,
  });

  @override
  State<BadgeGalleryScreen> createState() =>
      _BadgeGalleryScreenState();
}

class _BadgeGalleryScreenState extends State<BadgeGalleryScreen> {
  static const String _bucketName = 'Badges';

  // =============================================================
  // BADGE IMAGE SIZE
  // Original badge artwork:
  // Width  = 204 px
  // Height = 279 px
  //
  // Keep this ratio throughout the admin interface so the badge
  // is displayed without stretching or cropping.
  // =============================================================

  static const double _badgeWidth = 204;
  static const double _badgeHeight = 279;

  static const double _badgeAspectRatio =
      _badgeWidth / _badgeHeight;

  final ImagePicker _imagePicker = ImagePicker();

  bool _loading = true;

  List<Map<String, dynamic>> _badges = [];

  @override
  void initState() {
    super.initState();
    _loadBadges();
  }

  // =============================================================
  // LOAD BADGES
  // =============================================================

  Future<void> _loadBadges() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      final response = await DatabaseLink.client
          .from('badges')
          .select(
        'id, name, description, icon_name, created_at, image_url, xp_required',
      )
          .order(
        'xp_required',
        ascending: true,
      );

      final List<Map<String, dynamic>> loadedBadges =
      List<Map<String, dynamic>>.from(response);

      debugPrint(
        '==========================================',
      );
      debugPrint('ADMIN BADGE MANAGEMENT');
      debugPrint(
        'Badges loaded: ${loadedBadges.length}',
      );
      debugPrint(
        '==========================================',
      );

      if (!mounted) return;

      setState(() {
        _badges = loadedBadges;
        _loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        '==========================================',
      );
      debugPrint('ERROR LOADING BADGES');
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint(
        '==========================================',
      );

      if (!mounted) return;

      setState(() {
        _badges = [];
        _loading = false;
      });

      _showMessage(
        'Failed to load badges: $e',
        isError: true,
      );
    }
  }

  // =============================================================
  // PICK IMAGE
  // =============================================================

  Future<XFile?> _pickImage() async {
    try {
      return await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
    } catch (e) {
      debugPrint(
        'Image picker error: $e',
      );

      _showMessage(
        'Unable to select image.',
        isError: true,
      );

      return null;
    }
  }

  // =============================================================
  // UPLOAD IMAGE
  // =============================================================

  Future<String> _uploadBadgeImage(
      XFile image,
      String badgeId,
      ) async {
    final Uint8List bytes =
    await image.readAsBytes();

    final String originalName = image.name;

    final String extension =
    originalName.contains('.')
        ? originalName
        .split('.')
        .last
        .toLowerCase()
        : 'jpg';

    final String fileName =
        'badge_$badgeId.$extension';

    debugPrint(
      'Uploading badge image...',
    );
    debugPrint(
      'File: $fileName',
    );

    await DatabaseLink.client.storage
        .from(_bucketName)
        .uploadBinary(
      fileName,
      bytes,
    );

    final String publicUrl =
    DatabaseLink.client.storage
        .from(_bucketName)
        .getPublicUrl(fileName);

    debugPrint(
      'Badge image uploaded.',
    );
    debugPrint(
      'URL: $publicUrl',
    );

    return publicUrl;
  }

  // =============================================================
  // DELETE STORAGE IMAGE
  // =============================================================

  Future<void> _deleteStorageImage(
      String? imageUrl,
      ) async {
    if (imageUrl == null ||
        imageUrl.trim().isEmpty) {
      return;
    }

    try {
      final Uri uri =
      Uri.parse(imageUrl);

      final String path = uri.path;

      const String marker =
          '/storage/v1/object/public/Badges/';

      final int markerIndex =
      path.indexOf(marker);

      if (markerIndex == -1) {
        debugPrint(
          'Could not determine Storage file from URL.',
        );
        return;
      }

      final String fileName =
      Uri.decodeComponent(
        path.substring(
          markerIndex + marker.length,
        ),
      );

      if (fileName.isEmpty) {
        return;
      }

      debugPrint(
        'Deleting Storage image: $fileName',
      );

      await DatabaseLink.client.storage
          .from(_bucketName)
          .remove([fileName]);

      debugPrint(
        'Storage image deleted.',
      );
    } catch (e) {
      debugPrint(
        'Storage image deletion failed: $e',
      );
    }
  }

  // =============================================================
  // CREATE BADGE
  // =============================================================

  Future<void> _createBadge() async {
    final result =
    await _showBadgeForm();

    if (result == null) {
      return;
    }

    try {
      final String name =
      result['name'];

      final String description =
      result['description'];

      final int xpRequired =
      result['xp_required'];

      final XFile? image =
      result['image'];

      if (name.trim().isEmpty) {
        _showMessage(
          'Badge name is required.',
          isError: true,
        );
        return;
      }

      if (image == null) {
        _showMessage(
          'Please select a badge image.',
          isError: true,
        );
        return;
      }

      // ---------------------------------------------------------
      // Create database record first
      // ---------------------------------------------------------

      final inserted =
      await DatabaseLink.client
          .from('badges')
          .insert({
        'name': name.trim(),
        'description':
        description.trim(),
        'icon_name': 'medal',
        'xp_required': xpRequired,
      })
          .select()
          .single();

      final String badgeId =
      inserted['id'].toString();

      // ---------------------------------------------------------
      // Upload image
      // ---------------------------------------------------------

      final String imageUrl =
      await _uploadBadgeImage(
        image,
        badgeId,
      );

      // ---------------------------------------------------------
      // Save image URL
      // ---------------------------------------------------------

      await DatabaseLink.client
          .from('badges')
          .update({
        'image_url': imageUrl,
      })
          .eq(
        'id',
        badgeId,
      );

      _showMessage(
        'Badge created successfully.',
      );

      await _loadBadges();
    } catch (e, stackTrace) {
      debugPrint(
        '==========================================',
      );
      debugPrint(
        'CREATE BADGE ERROR',
      );
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint(
        '==========================================',
      );

      _showMessage(
        'Failed to create badge: $e',
        isError: true,
      );
    }
  }

  // =============================================================
  // UPDATE BADGE
  // =============================================================

  Future<void> _updateBadge(
      Map<String, dynamic> badge,
      ) async {
    final result =
    await _showBadgeForm(
      badge: badge,
    );

    if (result == null) {
      return;
    }

    try {
      final String badgeId =
      badge['id'].toString();

      final String name =
      result['name'];

      final String description =
      result['description'];

      final int xpRequired =
      result['xp_required'];

      final XFile? newImage =
      result['image'];

      if (name.trim().isEmpty) {
        _showMessage(
          'Badge name is required.',
          isError: true,
        );
        return;
      }

      String? imageUrl =
      badge['image_url']?.toString();

      // ---------------------------------------------------------
      // Replace image if a new image was selected
      // ---------------------------------------------------------

      if (newImage != null) {
        await _deleteStorageImage(
          imageUrl,
        );

        imageUrl =
        await _uploadBadgeImage(
          newImage,
          badgeId,
        );
      }

      // ---------------------------------------------------------
      // Update database
      // ---------------------------------------------------------

      await DatabaseLink.client
          .from('badges')
          .update({
        'name': name.trim(),
        'description':
        description.trim(),
        'xp_required': xpRequired,
        'image_url': imageUrl,
      })
          .eq(
        'id',
        badgeId,
      );

      _showMessage(
        'Badge updated successfully.',
      );

      await _loadBadges();
    } catch (e, stackTrace) {
      debugPrint(
        '==========================================',
      );
      debugPrint(
        'UPDATE BADGE ERROR',
      );
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint(
        '==========================================',
      );

      _showMessage(
        'Failed to update badge: $e',
        isError: true,
      );
    }
  }

  // =============================================================
  // DELETE BADGE
  // =============================================================

  Future<void> _deleteBadge(
      Map<String, dynamic> badge,
      ) async {
    final String badgeName =
        badge['name']?.toString() ??
            'this badge';

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Badge',
          ),
          content: Text(
            'Are you sure you want to delete '
                '"$badgeName"?\n\n'
                'The badge record and its image '
                'will be permanently deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              style:
              FilledButton.styleFrom(
                backgroundColor:
                Colors.red,
              ),
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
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
      final String? imageUrl =
      badge['image_url']?.toString();

      final String badgeId =
      badge['id'].toString();

      // ---------------------------------------------------------
      // Delete image from Storage
      // ---------------------------------------------------------

      await _deleteStorageImage(
        imageUrl,
      );

      // ---------------------------------------------------------
      // Delete badge from database
      // ---------------------------------------------------------

      await DatabaseLink.client
          .from('badges')
          .delete()
          .eq(
        'id',
        badgeId,
      );

      _showMessage(
        'Badge deleted successfully.',
      );

      await _loadBadges();
    } catch (e, stackTrace) {
      debugPrint(
        '==========================================',
      );
      debugPrint(
        'DELETE BADGE ERROR',
      );
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint(
        '==========================================',
      );

      _showMessage(
        'Failed to delete badge: $e',
        isError: true,
      );
    }
  }

  // =============================================================
  // BADGE FORM
  // =============================================================

  Future<Map<String, dynamic>?> _showBadgeForm({
    Map<String, dynamic>? badge,
  }) async {
    final bool isEditing =
        badge != null;

    final TextEditingController
    nameController =
    TextEditingController(
      text:
      badge?['name']?.toString() ??
          '',
    );

    final TextEditingController
    descriptionController =
    TextEditingController(
      text: badge?['description']
          ?.toString() ??
          '',
    );

    final TextEditingController
    xpController =
    TextEditingController(
      text:
      badge?['xp_required']
          ?.toString() ??
          '0',
    );

    XFile? selectedImage;

    final result =
    await showDialog<
        Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
            final String? currentImage =
            badge?['image_url']
                ?.toString();

            return AlertDialog(
              title: Text(
                isEditing
                    ? 'Edit Badge'
                    : 'Add New Badge',
                style:
                const TextStyle(
                  fontWeight:
                  FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 500,
                child:
                SingleChildScrollView(
                  child: Column(
                    mainAxisSize:
                    MainAxisSize.min,
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      // =========================================
                      // IMAGE
                      // =========================================

                      const Text(
                        'Badge Image',
                        style:
                        TextStyle(
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),

                      const SizedBox(
                        height: 10,
                      ),

                      // ------------------------------------------------
                      // PORTRAIT BADGE PREVIEW
                      //
                      // Original = 204 x 279
                      // Preview = approximately 132 x 180
                      // Same aspect ratio.
                      // ------------------------------------------------

                      Center(
                        child: SizedBox(
                          width:
                          _badgeHeight *
                              _badgeAspectRatio,
                          height: 180,
                          child: Container(
                            decoration:
                            BoxDecoration(
                              color:
                              const Color(
                                0xFFF4F5F9,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                14,
                              ),
                              border:
                              Border.all(
                                color:
                                const Color(
                                  0xFFE1E4EA,
                                ),
                              ),
                            ),
                            child:
                            selectedImage !=
                                null
                                ? ClipRRect(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                              child:
                              FutureBuilder<
                                  Uint8List>(
                                future:
                                selectedImage!
                                    .readAsBytes(),
                                builder:
                                    (
                                    context,
                                    snapshot,
                                    ) {
                                  if (!snapshot
                                      .hasData) {
                                    return const Center(
                                      child:
                                      CircularProgressIndicator(),
                                    );
                                  }

                                  return Image
                                      .memory(
                                    snapshot
                                        .data!,
                                    fit: BoxFit
                                        .contain,
                                  );
                                },
                              ),
                            )
                                : currentImage !=
                                null &&
                                currentImage
                                    .isNotEmpty
                                ? ClipRRect(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                              child:
                              Image.network(
                                currentImage,
                                fit: BoxFit
                                    .contain,
                                errorBuilder:
                                    (
                                    context,
                                    error,
                                    stackTrace,
                                    ) {
                                  return const Center(
                                    child:
                                    Icon(
                                      Icons
                                          .image_not_supported_outlined,
                                      size:
                                      45,
                                      color:
                                      Colors.grey,
                                    ),
                                  );
                                },
                              ),
                            )
                                : const Center(
                              child:
                              Column(
                                mainAxisAlignment:
                                MainAxisAlignment
                                    .center,
                                children: [
                                  Icon(
                                    Icons
                                        .add_photo_alternate_outlined,
                                    size:
                                    45,
                                    color:
                                    Colors.grey,
                                  ),
                                  SizedBox(
                                    height:
                                    8,
                                  ),
                                  Text(
                                    'No image selected',
                                    style:
                                    TextStyle(
                                      color:
                                      Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 10,
                      ),

                      SizedBox(
                        width:
                        double.infinity,
                        child:
                        OutlinedButton
                            .icon(
                          onPressed:
                              () async {
                            final XFile?
                            image =
                            await _pickImage();

                            if (image !=
                                null) {
                              setDialogState(
                                    () {
                                  selectedImage =
                                      image;
                                },
                              );
                            }
                          },
                          icon:
                          const Icon(
                            Icons
                                .photo_library_outlined,
                          ),
                          label: Text(
                            selectedImage ==
                                null
                                ? 'Choose Image'
                                : 'Change Image',
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      // =========================================
                      // NAME
                      // =========================================

                      TextField(
                        controller:
                        nameController,
                        decoration:
                        InputDecoration(
                          labelText:
                          'Badge Name',
                          hintText:
                          'e.g. Heritage Master',
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      // =========================================
                      // DESCRIPTION
                      // =========================================

                      TextField(
                        controller:
                        descriptionController,
                        maxLines: 3,
                        decoration:
                        InputDecoration(
                          labelText:
                          'Description',
                          hintText:
                          'Describe how this badge is earned',
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      // =========================================
                      // XP
                      // =========================================

                      TextField(
                        controller:
                        xpController,
                        keyboardType:
                        TextInputType
                            .number,
                        decoration:
                        InputDecoration(
                          labelText:
                          'XP Required',
                          hintText:
                          'e.g. 300',
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                    );
                  },
                  child:
                  const Text(
                    'Cancel',
                  ),
                ),
                FilledButton(
                  style:
                  FilledButton.styleFrom(
                    backgroundColor:
                    const Color(
                      0xFF8E5BD9,
                    ),
                  ),
                  onPressed: () {
                    final int xp =
                        int.tryParse(
                          xpController.text
                              .trim(),
                        ) ??
                            0;

                    Navigator.pop(
                      dialogContext,
                      {
                        'name':
                        nameController
                            .text,
                        'description':
                        descriptionController
                            .text,
                        'xp_required':
                        xp,
                        'image':
                        selectedImage,
                      },
                    );
                  },
                  child: Text(
                    isEditing
                        ? 'Save Changes'
                        : 'Create Badge',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    descriptionController.dispose();
    xpController.dispose();

    return result;
  }

  // =============================================================
  // MESSAGE
  // =============================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
          ),
          backgroundColor:
          isError
              ? Colors.red
              : null,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  // =============================================================
  // BUILD
  // =============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFF8F9FD),

      // =========================================================
      // BODY
      // =========================================================

      body: _loading
          ? const Center(
        child:
        CircularProgressIndicator(
          color:
          Color(0xFF8E5BD9),
        ),
      )
          : RefreshIndicator(
        onRefresh:
        _loadBadges,
        child: _badges.isEmpty
            ? _buildEmptyState()
            : SingleChildScrollView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets
              .all(
            20,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,
            children: [
              // ===================================
              // HEADER
              // ===================================

              Row(
                mainAxisAlignment:
                MainAxisAlignment
                    .spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      const Text(
                        'All Badges',
                        style:
                        TextStyle(
                          fontSize:
                          22,
                          fontWeight:
                          FontWeight
                              .bold,
                          color:
                          Color(
                            0xFF102257,
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 4,
                      ),
                      Text(
                        '${_badges.length} badges',
                        style:
                        const TextStyle(
                          color:
                          Color(
                            0xFF7A8499,
                          ),
                        ),
                      ),
                    ],
                  ),
                  FilledButton
                      .icon(
                    onPressed:
                    _createBadge,
                    style:
                    FilledButton.styleFrom(
                      backgroundColor:
                      const Color(
                        0xFF8E5BD9,
                      ),
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal:
                        16,
                        vertical:
                        12,
                      ),
                    ),
                    icon:
                    const Icon(
                      Icons.add,
                    ),
                    label:
                    const Text(
                      'Add Badge',
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 20,
              ),

              // ===================================
              // BADGE GRID
              // ===================================

              GridView.builder(
                shrinkWrap:
                true,
                physics:
                const NeverScrollableScrollPhysics(),
                gridDelegate:
                const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent:
                  300,
                  crossAxisSpacing:
                  16,
                  mainAxisSpacing:
                  16,

                  // =================================================
                  // IMPORTANT:
                  // Badge artwork is 204 x 279.
                  //
                  // 204 / 279 = approximately 0.731
                  //
                  // This prevents the portrait badge from being
                  // displayed as a square or being cropped.
                  // =================================================

                  childAspectRatio:
                  _badgeAspectRatio,
                ),
                itemCount:
                _badges.length,
                itemBuilder:
                    (
                    context,
                    index,
                    ) {
                  return _buildBadgeCard(
                    _badges[
                    index],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============================================================
  // EMPTY STATE
  // =============================================================

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh:
      _loadBadges,
      child: ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height:
            MediaQuery.of(context)
                .size
                .height *
                0.30,
          ),
          const Icon(
            Icons.military_tech_outlined,
            size: 70,
            color: Color(
              0xFF8E5BD9,
            ),
          ),
          const SizedBox(
            height: 16,
          ),
          const Center(
            child: Text(
              'No badges found',
              style: TextStyle(
                fontSize: 20,
                fontWeight:
                FontWeight.bold,
                color: Color(
                  0xFF102257,
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 8,
          ),
          const Center(
            child: Text(
              'Create your first badge to get started.',
              style: TextStyle(
                color: Color(
                  0xFF7A8499,
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 20,
          ),
          Center(
            child: FilledButton.icon(
              onPressed:
              _createBadge,
              style:
              FilledButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFF8E5BD9,
                ),
              ),
              icon: const Icon(
                Icons.add,
              ),
              label:
              const Text(
                'Add Badge',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // BADGE CARD
  // =============================================================

  Widget _buildBadgeCard(
      Map<String, dynamic> badge,
      ) {
    final String name =
        badge['name']?.toString() ??
            'Unnamed Badge';

    final String description =
        badge['description']
            ?.toString() ??
            '';

    final String imageUrl =
        badge['image_url']
            ?.toString() ??
            '';

    final int xpRequired =
    _parseInt(
      badge['xp_required'],
    );

    return Container(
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
            0xFFE7EBF1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black
                .withOpacity(
              0.04,
            ),
            blurRadius: 8,
            offset:
            const Offset(
              0,
              3,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,
        children: [
          // =======================================================
          // IMAGE
          // =======================================================

          Expanded(
            child: Container(
              width:
              double.infinity,
              margin:
              const EdgeInsets
                  .all(
                10,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFF7F8FC,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  14,
                ),
              ),
              child: imageUrl
                  .isNotEmpty
                  ? ClipRRect(
                borderRadius:
                BorderRadius
                    .circular(
                  14,
                ),
                child:
                Image.network(
                  imageUrl,
                  // Keep the whole badge visible.
                  fit: BoxFit
                      .contain,
                  width:
                  double.infinity,
                  height:
                  double.infinity,
                  loadingBuilder:
                      (
                      context,
                      child,
                      progress,
                      ) {
                    if (progress ==
                        null) {
                      return child;
                    }

                    return const Center(
                      child:
                      CircularProgressIndicator(
                        strokeWidth:
                        2,
                        color:
                        Color(
                          0xFF8E5BD9,
                        ),
                      ),
                    );
                  },
                  errorBuilder:
                      (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return const Center(
                      child:
                      Icon(
                        Icons
                            .image_not_supported_outlined,
                        size: 45,
                        color:
                        Colors
                            .grey,
                      ),
                    );
                  },
                ),
              )
                  : const Center(
                child: Icon(
                  Icons
                      .military_tech_outlined,
                  size: 50,
                  color:
                  Colors.grey,
                ),
              ),
            ),
          ),

          // =======================================================
          // BADGE DETAILS
          // =======================================================

          Padding(
            padding:
            const EdgeInsets
                .symmetric(
              horizontal: 14,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  const TextStyle(
                    fontSize: 16,
                    fontWeight:
                    FontWeight
                        .bold,
                    color:
                    Color(
                      0xFF102257,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  description,
                  maxLines: 2,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  const TextStyle(
                    fontSize: 12,
                    color:
                    Color(
                      0xFF7A8499,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                Row(
                  children: [
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFF4EDFF,
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),
                      child: Text(
                        '$xpRequired XP',
                        style:
                        const TextStyle(
                          fontSize: 11,
                          fontWeight:
                          FontWeight
                              .bold,
                          color:
                          Color(
                            0xFF8E5BD9,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          // =======================================================
          // ACTIONS
          // =======================================================

          Padding(
            padding:
            const EdgeInsets
                .fromLTRB(
              10,
              0,
              10,
              10,
            ),
            child: Row(
              children: [
                Expanded(
                  child:
                  OutlinedButton
                      .icon(
                    onPressed: () =>
                        _updateBadge(
                          badge,
                        ),
                    icon:
                    const Icon(
                      Icons
                          .edit_outlined,
                      size: 17,
                    ),
                    label:
                    const Text(
                      'Edit',
                    ),
                    style:
                    OutlinedButton
                        .styleFrom(
                      foregroundColor:
                      const Color(
                        0xFF8E5BD9,
                      ),
                      side:
                      const BorderSide(
                        color:
                        Color(
                          0xFF8E5BD9,
                        ),
                      ),
                      padding:
                      const EdgeInsets
                          .symmetric(
                        vertical: 9,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  width: 8,
                ),

                IconButton(
                  tooltip:
                  'Delete Badge',
                  onPressed: () =>
                      _deleteBadge(
                        badge,
                      ),
                  style:
                  IconButton.styleFrom(
                    foregroundColor:
                    Colors.red,
                    backgroundColor:
                    const Color(
                      0xFFFFF1F1,
                    ),
                  ),
                  icon:
                  const Icon(
                    Icons
                        .delete_outline,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // PARSE INTEGER
  // =============================================================

  int _parseInt(
      dynamic value,
      ) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}