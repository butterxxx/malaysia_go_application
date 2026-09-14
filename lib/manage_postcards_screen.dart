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
  // ===========================================================================
  // MALAYSIA GO THEME
  // ===========================================================================

  static const Color navy = Color(0xFF102257);
  static const Color deepBlue = Color(0xFF064A86);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color background = Color(0xFFF7F9FC);
  static const Color border = Color(0xFFE4E9F0);
  static const Color greyText = Color(0xFF7A8499);
  static const Color lightBlue = Color(0xFFEAF3FF);
  static const Color yellow = Color(0xFFFFB51B);
  static const Color lightYellow = Color(0xFFFFF6DD);

  bool _isLoading = true;

  List<Map<String, dynamic>> _postcards = [];

  // ===========================================================================
  // INIT
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    _fetchPostcards();
  }

  // ===========================================================================
  // FETCH
  // ===========================================================================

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
        _postcards = List<Map<String, dynamic>>.from(response as List);
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('========== FETCH POSTCARDS ERROR ==========');
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint('============================================');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Failed to load postcards:\n${_cleanError(e)}',
        isError: true,
      );
    }
  }

  // ===========================================================================
  // ERROR CLEANING
  // ===========================================================================

  String _cleanError(Object error) {
    final message = error.toString();

    if (message.contains('row-level security')) {
      return 'Permission denied by Supabase RLS.';
    }

    if (message.contains('violates not-null')) {
      return 'A required database field is missing.';
    }

    if (message.contains('violates check constraint')) {
      return 'One of the values is not allowed.';
    }

    if (message.contains('duplicate')) {
      return 'This record already exists.';
    }

    return message;
  }

  // ===========================================================================
  // MESSAGE
  // ===========================================================================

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
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: isError ? Colors.red : deepBlue,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // ===========================================================================
  // PICK IMAGE
  // ===========================================================================

  Future<XFile?> _pickImage() async {
    try {
      final picker = ImagePicker();

      return await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
    } catch (e) {
      debugPrint('Error selecting image: $e');

      _showMessage(
        'Unable to select image.',
        isError: true,
      );

      return null;
    }
  }

  // ===========================================================================
  // UPLOAD IMAGE
  // ===========================================================================

  Future<String?> _uploadSelectedImage(
      XFile image,
      ) async {
    try {
      final originalName = image.name;

      final extension = originalName.contains('.')
          ? originalName
          .substring(originalName.lastIndexOf('.'))
          .toLowerCase()
          : '.jpg';

      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}$extension';

      final bytes = await image.readAsBytes();

      await DatabaseLink.client.storage
          .from(StorageHelper.postcardsBucket)
          .uploadBinary(
        fileName,
        bytes,
      );

      debugPrint(
        'Postcard image uploaded: $fileName',
      );

      return fileName;
    } catch (e, stackTrace) {
      debugPrint('========== IMAGE UPLOAD ERROR ==========');
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint('========================================');

      return null;
    }
  }

  // ===========================================================================
  // DELETE STORAGE IMAGE
  // ===========================================================================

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
      const marker =
          '/storage/v1/object/public/postcard-collection/';

      final index = filePath.indexOf(marker);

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

  // ===========================================================================
  // VALIDATION
  // ===========================================================================

  String? _validateTitle(String value) {
    final text = value.trim();

    if (text.isEmpty) {
      return 'Postcard title is required.';
    }

    if (text.length < 2) {
      return 'Title must contain at least 2 characters.';
    }

    if (text.length > 100) {
      return 'Title must not exceed 100 characters.';
    }

    return null;
  }

  String? _validateLocation(String value) {
    final text = value.trim();

    if (text.isEmpty) {
      return 'Location is required.';
    }

    if (text.length < 2) {
      return 'Location must contain at least 2 characters.';
    }

    if (text.length > 100) {
      return 'Location must not exceed 100 characters.';
    }

    return null;
  }

  String? _validatePoints(String value) {
    final text = value.trim();

    if (text.isEmpty) {
      return 'Points required is required.';
    }

    final points = int.tryParse(text);

    if (points == null) {
      return 'Points must be a whole number.';
    }

    if (points < 0) {
      return 'Points cannot be negative.';
    }

    if (points > 100000) {
      return 'Points cannot exceed 100,000.';
    }

    return null;
  }

  // ===========================================================================
  // ADD / EDIT DIALOG
  // ===========================================================================

  void _showPostcardDialog([
    Map<String, dynamic>? postcard,
  ]) {
    final isEdit = postcard != null;

    final titleController = TextEditingController(
      text: postcard?['title']?.toString() ?? '',
    );

    final locationController = TextEditingController(
      text: postcard?['location']?.toString() ?? '',
    );

    final pointsController = TextEditingController(
      text: postcard?['points_required']?.toString() ?? '0',
    );

    XFile? selectedImage;

    final oldImagePath =
    postcard?['image_url']?.toString();

    bool isSaving = false;

    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
            String oldImageUrl = '';

            if (oldImagePath != null &&
                oldImagePath.trim().isNotEmpty) {
              oldImageUrl =
                  StorageHelper.getPostcardUrl(
                    oldImagePath,
                  );
            }

            return AlertDialog(
              backgroundColor: background,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              titlePadding: const EdgeInsets.fromLTRB(
                22,
                20,
                14,
                0,
              ),
              contentPadding: const EdgeInsets.fromLTRB(
                22,
                18,
                22,
                8,
              ),
              actionsPadding: const EdgeInsets.fromLTRB(
                22,
                8,
                22,
                18,
              ),
              title: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color:
                      primaryBlue.withValues(alpha: 0.09),
                      borderRadius:
                      BorderRadius.circular(13),
                    ),
                    child: Icon(
                      isEdit
                          ? Icons.edit_rounded
                          : Icons.add_photo_alternate_rounded,
                      color: primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Edit Postcard'
                          : 'Add Postcard',
                      style: const TextStyle(
                        color: navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: isSaving
                        ? null
                        : () {
                      Navigator.pop(
                        dialogContext,
                      );
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: greyText,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 460,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // =====================================================
                        // IMAGE
                        // =====================================================

                        Container(
                          width: double.infinity,
                          height: 210,
                          decoration: BoxDecoration(
                            color: lightBlue,
                            borderRadius:
                            BorderRadius.circular(16),
                            border: Border.all(
                              color: border,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: selectedImage != null
                              ? FutureBuilder(
                            future: selectedImage!
                                .readAsBytes(),
                            builder: (
                                context,
                                snapshot,
                                ) {
                              if (snapshot
                                  .connectionState ==
                                  ConnectionState.waiting) {
                                return const Center(
                                  child:
                                  CircularProgressIndicator(
                                    color:
                                    primaryBlue,
                                  ),
                                );
                              }

                              if (!snapshot.hasData) {
                                return const Center(
                                  child: Icon(
                                    Icons
                                        .broken_image_rounded,
                                    size: 45,
                                    color: greyText,
                                  ),
                                );
                              }

                              return Image.memory(
                                snapshot.data!,
                                width:
                                double.infinity,
                                height: 210,
                                fit: BoxFit.cover,
                              );
                            },
                          )
                              : oldImageUrl.isNotEmpty
                              ? Image.network(
                            oldImageUrl,
                            width:
                            double.infinity,
                            height: 210,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (
                                _,
                                __,
                                ___,
                                ) {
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

                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: isSaving
                                ? null
                                : () async {
                              final image =
                              await _pickImage();

                              if (image != null) {
                                setDialogState(() {
                                  selectedImage =
                                      image;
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
                            style:
                            OutlinedButton.styleFrom(
                              foregroundColor:
                              primaryBlue,
                              side: const BorderSide(
                                color: primaryBlue,
                              ),
                              minimumSize:
                              const Size(
                                double.infinity,
                                46,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  13,
                                ),
                              ),
                            ),
                          ),
                        ),

                        if (!isEdit) ...[
                          const SizedBox(height: 6),
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '* Image is required',
                              style: TextStyle(
                                color: greyText,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        // =====================================================
                        // TITLE
                        // =====================================================

                        TextFormField(
                          controller: titleController,
                          enabled: !isSaving,
                          textCapitalization:
                          TextCapitalization.sentences,
                          maxLength: 100,
                          decoration:
                          _inputDecoration(
                            'Postcard Title',
                            'e.g. Petronas Twin Towers',
                          ),
                          validator: (value) =>
                              _validateTitle(
                                value ?? '',
                              ),
                        ),

                        const SizedBox(height: 12),

                        // =====================================================
                        // LOCATION
                        // =====================================================

                        TextFormField(
                          controller:
                          locationController,
                          enabled: !isSaving,
                          textCapitalization:
                          TextCapitalization.words,
                          maxLength: 100,
                          decoration:
                          _inputDecoration(
                            'Location / State',
                            'e.g. Kuala Lumpur',
                          ),
                          validator: (value) =>
                              _validateLocation(
                                value ?? '',
                              ),
                        ),

                        const SizedBox(height: 12),

                        // =====================================================
                        // POINTS
                        // =====================================================

                        TextFormField(
                          controller:
                          pointsController,
                          enabled: !isSaving,
                          keyboardType:
                          const TextInputType.numberWithOptions(
                            decimal: false,
                            signed: false,
                          ),
                          decoration:
                          _inputDecoration(
                            'Points Required',
                            'e.g. 500',
                          ),
                          validator: (value) =>
                              _validatePoints(
                                value ?? '',
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                // ===========================================================
                // CANCEL
                // ===========================================================

                TextButton(
                  onPressed: isSaving
                      ? null
                      : () {
                    Navigator.pop(
                      dialogContext,
                    );
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: greyText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                // ===========================================================
                // SAVE
                // ===========================================================

                FilledButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                    FocusScope.of(context)
                        .unfocus();

                    // -------------------------------------------------
                    // VALIDATE TEXT FIELDS
                    // -------------------------------------------------

                    if (!formKey.currentState!
                        .validate()) {
                      return;
                    }

                    // -------------------------------------------------
                    // IMAGE VALIDATION
                    // -------------------------------------------------

                    if (!isEdit &&
                        selectedImage == null) {
                      _showMessage(
                        'Please select a postcard image.',
                        isError: true,
                      );
                      return;
                    }

                    setDialogState(() {
                      isSaving = true;
                    });

                    String? newImagePath;

                    bool databaseSaved = false;

                    try {
                      // ===============================================
                      // UPLOAD NEW IMAGE
                      // ===============================================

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

                      // ===============================================
                      // DATA
                      // ===============================================

                      final title =
                      titleController.text
                          .trim();

                      final location =
                      locationController.text
                          .trim();

                      final points =
                      int.parse(
                        pointsController.text
                            .trim(),
                      );

                      final data =
                      <String, dynamic>{
                        'title': title,
                        'location': location,
                        'points_required':
                        points,
                      };

                      // ===============================================
                      // NEW IMAGE
                      // ===============================================

                      if (newImagePath != null) {
                        data['image_url'] =
                            newImagePath;
                      }

                      // ===============================================
                      // UPDATE
                      // ===============================================

                      if (isEdit) {
                        await DatabaseLink.client
                            .from('postcards')
                            .update(data)
                            .eq(
                          'id',
                          postcard!['id'],
                        );

                        databaseSaved = true;

                        // Delete OLD image only after
                        // database update succeeds.
                        if (newImagePath != null &&
                            oldImagePath != null &&
                            oldImagePath
                                .trim()
                                .isNotEmpty) {
                          await _deletePostcardStorageImage(
                            oldImagePath,
                          );
                        }
                      }

                      // ===============================================
                      // CREATE
                      // ===============================================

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

                        databaseSaved = true;
                      }

                      // ===============================================
                      // SAVE SUCCESS
                      // ===============================================

                      if (!mounted) return;

                      Navigator.pop(
                        dialogContext,
                      );

                      _showMessage(
                        isEdit
                            ? 'Postcard updated successfully.'
                            : 'Postcard created successfully.',
                      );

                      // IMPORTANT:
                      // Refresh is OUTSIDE the database save try/catch.
                      //
                      // If refresh fails, the postcard is still saved.
                      await _fetchPostcards();
                    } catch (e, stackTrace) {
                      debugPrint(
                        '========== SAVE POSTCARD ERROR ==========',
                      );
                      debugPrint('$e');
                      debugPrint('$stackTrace');
                      debugPrint(
                        'Database saved: $databaseSaved',
                      );
                      debugPrint(
                        'New image: $newImagePath',
                      );
                      debugPrint(
                        '==========================================',
                      );

                      // Only remove the newly uploaded image
                      // if the DATABASE operation itself failed.
                      //
                      // Do NOT remove it if the database already
                      // successfully saved the postcard.
                      if (!databaseSaved &&
                          newImagePath != null) {
                        await _deletePostcardStorageImage(
                          newImagePath,
                        );
                      }

                      if (!mounted) return;

                      setDialogState(() {
                        isSaving = false;
                      });

                      _showMessage(
                        'Failed to save postcard:\n${_cleanError(e)}',
                        isError: true,
                      );
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    minimumSize:
                    const Size(100, 46),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(13),
                    ),
                  ),
                  child: isSaving
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                      AlwaysStoppedAnimation<
                          Color>(
                        Colors.white,
                      ),
                    ),
                  )
                      : Text(
                    isEdit
                        ? 'Save Changes'
                        : 'Create',
                    style: const TextStyle(
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // INPUT DECORATION
  // ===========================================================================

  InputDecoration _inputDecoration(
      String label,
      String hint,
      ) {
    return InputDecoration(
      labelText: label,
      hintText: hint,

      filled: true,
      fillColor: Colors.white,

      labelStyle: const TextStyle(
        color: greyText,
        fontSize: 13,
      ),

      floatingLabelStyle: const TextStyle(
        color: primaryBlue,
        fontWeight: FontWeight.w700,
      ),

      contentPadding:
      const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 14,
      ),

      counterStyle: const TextStyle(
        color: greyText,
        fontSize: 10,
      ),

      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: border,
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: border,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: primaryBlue,
          width: 1.5,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Colors.red,
        ),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 1.5,
        ),
      ),
    );
  }

  // ===========================================================================
  // DELETE POSTCARD
  // ===========================================================================

  Future<void> _deletePostcard(
      Map<String, dynamic> postcard,
      ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete Postcard?',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'This will delete the postcard and its image from Storage. This action cannot be undone.',
            style: TextStyle(
              color: greyText,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: greyText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(11),
                ),
              ),
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final id =
      postcard['id'].toString();

      final imagePath =
      postcard['image_url']?.toString();

      // Delete DB first
      await DatabaseLink.client
          .from('postcards')
          .delete()
          .eq('id', id);

      // Then delete Storage image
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
    } catch (e, stackTrace) {
      debugPrint(
        '========== DELETE POSTCARD ERROR ==========',
      );
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint(
        '===========================================',
      );

      _showMessage(
        'Failed to delete postcard:\n${_cleanError(e)}',
        isError: true,
      );
    }
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          _showPostcardDialog();
        },
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(
          Icons.add_photo_alternate_rounded,
        ),
        label: const Text(
          'Add Postcard',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),

      body: _buildBody(),
    );
  }

  // ===========================================================================
  // BODY
  // ===========================================================================

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: primaryBlue,
        ),
      );
    }

    if (_postcards.isEmpty) {
      return RefreshIndicator(
        color: primaryBlue,
        onRefresh: _fetchPostcards,
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 180),
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.photo_library_outlined,
                    size: 60,
                    color: greyText,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'No postcards found',
                    style: TextStyle(
                      color: navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Tap "Add Postcard" to create one.',
                    style: TextStyle(
                      color: greyText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: primaryBlue,
      onRefresh: _fetchPostcards,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          100,
        ),
        gridDelegate:
        const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: _postcards.length,
        itemBuilder: (context, index) {
          return _buildPostcardCard(
            _postcards[index],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // POSTCARD CARD
  // ===========================================================================

  Widget _buildPostcardCard(
      Map<String, dynamic> postcard,
      ) {
    final rawImage =
        postcard['image_url']
            ?.toString()
            .trim() ??
            '';

    final imageUrl = rawImage.isEmpty
        ? ''
        : StorageHelper.getPostcardUrl(
      rawImage,
    );

    final title =
    postcard['title']?.toString().trim();

    final location =
    postcard['location']?.toString().trim();

    final points =
        postcard['points_required'] ?? 0;

    return Material(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(18),
      child: InkWell(
        borderRadius:
        BorderRadius.circular(18),
        onTap: () {
          _showPostcardDialog(postcard);
        },
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color: border,
            ),
          ),
          clipBehavior:
          Clip.antiAlias,
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              // ===============================================================
              // IMAGE
              // ===============================================================

              Expanded(
                child: imageUrl.isEmpty
                    ? Container(
                  width: double.infinity,
                  color: lightBlue,
                  child: const Center(
                    child: Icon(
                      Icons
                          .broken_image_rounded,
                      size: 40,
                      color: greyText,
                    ),
                  ),
                )
                    : Image.network(
                  imageUrl,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, __, ___) {
                    return Container(
                      color: lightBlue,
                      child:
                      const Center(
                        child: Icon(
                          Icons
                              .broken_image_rounded,
                          size: 40,
                          color: greyText,
                        ),
                      ),
                    );
                  },
                ),
              ),

              // ===============================================================
              // DETAILS
              // ===============================================================

              Padding(
                padding:
                const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title?.isNotEmpty == true
                          ? title!
                          : 'Untitled Postcard',
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Row(
                      children: [
                        const Icon(
                          Icons
                              .location_on_rounded,
                          color:
                          primaryBlue,
                          size: 14,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            location?.isNotEmpty ==
                                true
                                ? location!
                                : 'Malaysia',
                            maxLines: 1,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              color: greyText,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment
                          .spaceBetween,
                      children: [
                        // XP
                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            lightYellow,
                            borderRadius:
                            BorderRadius
                                .circular(
                              7,
                            ),
                          ),
                          child: Text(
                            '$points XP',
                            style:
                            const TextStyle(
                              color:
                              Color(
                                0xFFE6A100,
                              ),
                              fontSize: 10,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),

                        Row(
                          mainAxisSize:
                          MainAxisSize.min,
                          children: [
                            _cardActionButton(
                              icon: Icons
                                  .edit_rounded,
                              color:
                              primaryBlue,
                              tooltip: 'Edit',
                              onPressed: () {
                                _showPostcardDialog(
                                  postcard,
                                );
                              },
                            ),
                            const SizedBox(
                              width: 2,
                            ),
                            _cardActionButton(
                              icon: Icons
                                  .delete_outline_rounded,
                              color: Colors.red,
                              tooltip:
                              'Delete',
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
        ),
      ),
    );
  }

  // ===========================================================================
  // CARD ACTION BUTTON
  // ===========================================================================

  Widget _cardActionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      constraints:
      const BoxConstraints(
        minWidth: 32,
        minHeight: 32,
      ),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(
        icon,
        color: color,
        size: 18,
      ),
    );
  }
}