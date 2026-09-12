import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'database/database_link.dart';
import 'storage_helper.dart';

class ManageBadgesPostcardsScreen extends StatefulWidget {
  const ManageBadgesPostcardsScreen({super.key});

  @override
  State<ManageBadgesPostcardsScreen> createState() =>
      _ManageBadgesPostcardsScreenState();
}

class _ManageBadgesPostcardsScreenState
    extends State<ManageBadgesPostcardsScreen> {
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);

  bool _isLoading = true;

  List<Map<String, dynamic>> _postcards = [];

  @override
  void initState() {
    super.initState();
    _fetchPostcards();
  }

  // =========================================================
  // FETCH POSTCARDS
  // =========================================================

  Future<void> _fetchPostcards() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final response = await DatabaseLink.client
          .from('postcards')
          .select('*')
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _postcards = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching postcards: $e');

      if (!mounted) return;

      setState(() {
        _postcards = [];
        _isLoading = false;
      });

      _showMessage(
        'Failed to load postcards.',
        isError: true,
      );
    }
  }

  // =========================================================
  // SHOW MESSAGE
  // =========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError ? Colors.red : Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // =========================================================
  // PICK IMAGE
  // =========================================================

  Future<XFile?> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();

      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      return image;
    } catch (e) {
      debugPrint('Error selecting image: $e');

      _showMessage(
        'Unable to select image.',
        isError: true,
      );

      return null;
    }
  }

  // =========================================================
  // UPLOAD SELECTED IMAGE
  // =========================================================

  Future<String?> _uploadSelectedImage(
      XFile image,
      ) async {
    try {
      final String originalName = image.name;

      final String extension =
      originalName.contains('.')
          ? originalName
          .substring(
        originalName.lastIndexOf('.'),
      )
          .toLowerCase()
          : '.jpg';

      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}$extension';

      final bytes = await image.readAsBytes();

      await DatabaseLink.client.storage
          .from(StorageHelper.postcardsBucket)
          .uploadBinary(
        fileName,
        bytes,
      );

      debugPrint(
        'Uploaded postcard image: $fileName',
      );

      return fileName;
    } catch (e) {
      debugPrint(
        'Failed to upload postcard image: $e',
      );

      return null;
    }
  }

  // =========================================================
  // DELETE STORAGE IMAGE
  // =========================================================

  Future<void> _deletePostcardStorageImage(
      String? imagePath,
      ) async {
    if (imagePath == null ||
        imagePath.trim().isEmpty) {
      return;
    }

    String filePath = imagePath.trim();

    if (filePath.startsWith('http://') ||
        filePath.startsWith('https://')) {
      const String marker =
          '/storage/v1/object/public/postcard-collection/';

      final int index = filePath.indexOf(marker);

      if (index != -1) {
        filePath =
            filePath.substring(index + marker.length);
      } else {
        return;
      }
    }

    try {
      await DatabaseLink.client.storage
          .from(StorageHelper.postcardsBucket)
          .remove([
        filePath,
      ]);
    } catch (e) {
      debugPrint(
        'Failed to delete Storage image: $e',
      );
    }
  }

  // =========================================================
  // ADD / EDIT POSTCARD
  // =========================================================

  void _showPostcardDialog([
    Map<String, dynamic>? postcard,
  ]) {
    final bool isEdit = postcard != null;

    final TextEditingController titleController =
    TextEditingController(
      text: postcard?['title']?.toString() ?? '',
    );

    final TextEditingController locationController =
    TextEditingController(
      text: postcard?['location']?.toString() ?? '',
    );

    final TextEditingController pointsController =
    TextEditingController(
      text: (postcard?['points_required'] ?? 0).toString(),
    );

    XFile? selectedImage;

    String? oldImagePath =
    postcard?['image_url']?.toString();

    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
            String imageUrl = '';

            if (selectedImage == null &&
                oldImagePath != null &&
                oldImagePath!.trim().isNotEmpty) {
              imageUrl = StorageHelper.getPostcardUrl(
                oldImagePath!,
              );
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                isEdit
                    ? 'Edit Postcard'
                    : 'Add Postcard',
                style: const TextStyle(
                  color: navy,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // =================================================
                      // IMAGE PREVIEW
                      // =================================================

                      Container(
                        width: double.infinity,
                        height: 200,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF3FF),
                          borderRadius:
                          BorderRadius.circular(14),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: selectedImage != null
                            ? FutureBuilder(
                          future:
                          selectedImage!.readAsBytes(),
                          builder:
                              (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child:
                                CircularProgressIndicator(
                                  color: primaryBlue,
                                ),
                              );
                            }

                            if (!snapshot.hasData) {
                              return const Center(
                                child: Icon(
                                  Icons.broken_image,
                                  size: 45,
                                  color: greyText,
                                ),
                              );
                            }

                            return Image.memory(
                              snapshot.data!,
                              width: double.infinity,
                              height: 200,
                              fit: BoxFit.cover,
                            );
                          },
                        )
                            : imageUrl.isNotEmpty
                            ? Image.network(
                          imageUrl,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (_, __, ___) {
                            return const Center(
                              child: Icon(
                                Icons
                                    .broken_image_rounded,
                                size: 45,
                                color: greyText,
                              ),
                            );
                          },
                        )
                            : const Center(
                          child: Icon(
                            Icons
                                .add_photo_alternate_rounded,
                            size: 50,
                            color: primaryBlue,
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // =================================================
                      // IMAGE BUTTON
                      // =================================================

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                            final XFile? image =
                            await _pickImage();

                            if (image != null) {
                              setDialogState(() {
                                selectedImage = image;
                              });
                            }
                          },
                          icon: const Icon(
                            Icons.photo_library_rounded,
                          ),
                          label: Text(
                            selectedImage != null
                                ? 'Change Image'
                                : isEdit
                                ? 'Replace Image'
                                : 'Select Image',
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // =================================================
                      // TITLE
                      // =================================================

                      TextField(
                        controller: titleController,
                        enabled: !isSaving,
                        decoration: const InputDecoration(
                          labelText: 'Postcard Title',
                          hintText:
                          'e.g. Petronas Twin Towers',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // =================================================
                      // LOCATION
                      // =================================================

                      TextField(
                        controller: locationController,
                        enabled: !isSaving,
                        decoration: const InputDecoration(
                          labelText: 'Location / State',
                          hintText: 'e.g. Kuala Lumpur',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // =================================================
                      // XP
                      // =================================================

                      TextField(
                        controller: pointsController,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Points Required',
                          hintText: 'e.g. 500',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                // =======================================================
                // CANCEL
                // =======================================================

                TextButton(
                  onPressed: isSaving
                      ? null
                      : () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text(
                    'Cancel',
                  ),
                ),

                // =======================================================
                // SAVE
                // =======================================================

                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                    final String title =
                    titleController.text.trim();

                    final String location =
                    locationController.text.trim();

                    final int points =
                        int.tryParse(
                          pointsController.text.trim(),
                        ) ??
                            0;

                    // ---------------------------------------------
                    // VALIDATION
                    // ---------------------------------------------

                    if (title.isEmpty) {
                      _showMessage(
                        'Please enter a postcard title.',
                        isError: true,
                      );
                      return;
                    }

                    if (location.isEmpty) {
                      _showMessage(
                        'Please enter a location.',
                        isError: true,
                      );
                      return;
                    }

                    if (points < 0) {
                      _showMessage(
                        'Points cannot be negative.',
                        isError: true,
                      );
                      return;
                    }

                    if (!isEdit &&
                        selectedImage == null) {
                      _showMessage(
                        'Please select an image.',
                        isError: true,
                      );
                      return;
                    }

                    setDialogState(() {
                      isSaving = true;
                    });

                    String? newImagePath;

                    try {
                      // -------------------------------------------
                      // UPLOAD NEW IMAGE
                      // -------------------------------------------

                      if (selectedImage != null) {
                        newImagePath =
                        await _uploadSelectedImage(
                          selectedImage!,
                        );

                        if (newImagePath == null) {
                          throw Exception(
                            'Image upload failed.',
                          );
                        }
                      }

                      // -------------------------------------------
                      // DATABASE DATA
                      // -------------------------------------------

                      final Map<String, dynamic>
                      data = {
                        'title': title,
                        'location': location,
                        'points_required': points,
                      };

                      if (newImagePath != null) {
                        data['image_url'] =
                            newImagePath;
                      }

                      // -------------------------------------------
                      // UPDATE
                      // -------------------------------------------

                      if (isEdit) {
                        await DatabaseLink.client
                            .from('postcards')
                            .update(data)
                            .eq(
                          'id',
                          postcard!['id'],
                        );

                        // Delete old image after
                        // database update succeeds.

                        if (newImagePath != null &&
                            oldImagePath != null &&
                            oldImagePath!
                                .trim()
                                .isNotEmpty) {
                          await _deletePostcardStorageImage(
                            oldImagePath,
                          );
                        }

                        if (mounted) {
                          Navigator.pop(
                            dialogContext,
                          );

                          _showMessage(
                            'Postcard updated successfully.',
                          );
                        }
                      }

                      // -------------------------------------------
                      // CREATE
                      // -------------------------------------------

                      else {
                        if (newImagePath == null) {
                          throw Exception(
                            'Image is required.',
                          );
                        }

                        data['image_url'] =
                            newImagePath;

                        await DatabaseLink.client
                            .from('postcards')
                            .insert(data);

                        if (mounted) {
                          Navigator.pop(
                            dialogContext,
                          );

                          _showMessage(
                            'Postcard created successfully.',
                          );
                        }
                      }

                      await _fetchPostcards();
                    } catch (e) {
                      debugPrint(
                        'Failed to save postcard: $e',
                      );

                      // Remove newly uploaded image
                      // if database operation failed.

                      if (newImagePath != null) {
                        await _deletePostcardStorageImage(
                          newImagePath,
                        );
                      }

                      if (mounted) {
                        setDialogState(() {
                          isSaving = false;
                        });

                        _showMessage(
                          'Failed to save postcard.',
                          isError: true,
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: isSaving
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : Text(
                    isEdit ? 'Update' : 'Create',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // =========================================================
  // DELETE POSTCARD
  // =========================================================

  Future<void> _deletePostcard(
      Map<String, dynamic> postcard,
      ) async {
    final bool? confirm =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Postcard?',
          ),
          content: const Text(
            'This will delete the postcard and its image from Storage.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) {
      return;
    }

    try {
      final String id =
      postcard['id'].toString();

      final String? imagePath =
      postcard['image_url']?.toString();

      // -------------------------------------------------------
      // DELETE DATABASE RECORD
      // -------------------------------------------------------

      await DatabaseLink.client
          .from('postcards')
          .delete()
          .eq('id', id);

      // -------------------------------------------------------
      // DELETE STORAGE IMAGE
      // -------------------------------------------------------

      if (imagePath != null &&
          imagePath.trim().isNotEmpty) {
        await _deletePostcardStorageImage(
          imagePath,
        );
      }

      _showMessage(
        'Postcard deleted successfully.',
      );

      await _fetchPostcards();
    } catch (e) {
      debugPrint(
        'Failed to delete postcard: $e',
      );

      _showMessage(
        'Failed to delete postcard.',
        isError: true,
      );
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),

      // =======================================================
      // ADD POSTCARD
      // =======================================================

      floatingActionButton:
      FloatingActionButton.extended(
        onPressed: () {
          _showPostcardDialog();
        },
        backgroundColor: primaryBlue,
        icon: const Icon(
          Icons.add_photo_alternate_rounded,
          color: Colors.white,
        ),
        label: const Text(
          'Add Postcard',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      // =======================================================
      // BODY
      // =======================================================

      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(
          color: primaryBlue,
        ),
      )
          : _postcards.isEmpty
          ? RefreshIndicator(
        onRefresh: _fetchPostcards,
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 220),
            Icon(
              Icons.photo_library_outlined,
              size: 55,
              color: greyText,
            ),
            SizedBox(height: 12),
            Center(
              child: Text(
                'No postcards found.\n'
                    'Tap + Add Postcard to create one.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: greyText,
                ),
              ),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _fetchPostcards,
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate:
          const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.72,
          ),
          itemCount: _postcards.length,
          itemBuilder: (
              context,
              index,
              ) {
            final postcard =
            _postcards[index];

            final String rawImage =
                postcard['image_url']
                    ?.toString() ??
                    '';

            final String imageUrl =
            rawImage.trim().isEmpty
                ? ''
                : StorageHelper
                .getPostcardUrl(
              rawImage,
            );

            return Card(
              margin: EdgeInsets.zero,
              elevation: 2,
              clipBehavior:
              Clip.antiAlias,
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  16,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // =========================================
                  // IMAGE
                  // =========================================

                  Expanded(
                    child: imageUrl.isEmpty
                        ? Container(
                      width:
                      double.infinity,
                      color:
                      const Color(
                        0xFFEAF3FF,
                      ),
                      child:
                      const Center(
                        child: Icon(
                          Icons
                              .broken_image_rounded,
                          size: 40,
                          color:
                          greyText,
                        ),
                      ),
                    )
                        : Image.network(
                      imageUrl,
                      width:
                      double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (
                          _,
                          __,
                          ___,
                          ) {
                        return Container(
                          color:
                          const Color(
                            0xFFEAF3FF,
                          ),
                          child:
                          const Center(
                            child:
                            Icon(
                              Icons
                                  .broken_image_rounded,
                              size:
                              40,
                              color:
                              greyText,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // =========================================
                  // DETAILS
                  // =========================================

                  Padding(
                    padding:
                    const EdgeInsets.all(
                      10,
                    ),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          postcard['title']
                              ?.toString() ??
                              'Untitled Postcard',
                          maxLines: 1,
                          overflow:
                          TextOverflow.ellipsis,
                          style:
                          const TextStyle(
                            color: navy,
                            fontWeight:
                            FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(
                          height: 4,
                        ),

                        Row(
                          children: [
                            const Icon(
                              Icons
                                  .location_on_rounded,
                              color:
                              primaryBlue,
                              size: 13,
                            ),
                            const SizedBox(
                              width: 3,
                            ),
                            Expanded(
                              child: Text(
                                postcard[
                                'location']
                                    ?.toString() ??
                                    'Malaysia',
                                maxLines: 1,
                                overflow:
                                TextOverflow
                                    .ellipsis,
                                style:
                                const TextStyle(
                                  color:
                                  greyText,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(
                          height: 7,
                        ),

                        Row(
                          mainAxisAlignment:
                          MainAxisAlignment
                              .spaceBetween,
                          children: [
                            // =================================
                            // XP
                            // =================================

                            Container(
                              padding:
                              const EdgeInsets
                                  .symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration:
                              BoxDecoration(
                                color:
                                const Color(
                                  0xFFFFF6DD,
                                ),
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  6,
                                ),
                              ),
                              child: Text(
                                '${postcard['points_required'] ?? 0} XP',
                                style:
                                const TextStyle(
                                  color:
                                  Color(
                                    0xFFE6A100,
                                  ),
                                  fontWeight:
                                  FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ),

                            // =================================
                            // EDIT + DELETE
                            // =================================

                            Row(
                              mainAxisSize:
                              MainAxisSize.min,
                              children: [
                                IconButton(
                                  constraints:
                                  const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  padding:
                                  EdgeInsets.zero,
                                  tooltip:
                                  'Edit',
                                  icon:
                                  const Icon(
                                    Icons
                                        .edit_rounded,
                                    color:
                                    primaryBlue,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _showPostcardDialog(
                                      postcard,
                                    );
                                  },
                                ),
                                IconButton(
                                  constraints:
                                  const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  padding:
                                  EdgeInsets.zero,
                                  tooltip:
                                  'Delete',
                                  icon:
                                  const Icon(
                                    Icons
                                        .delete_rounded,
                                    color:
                                    Colors.red,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _deletePostcard(
                                      postcard,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}