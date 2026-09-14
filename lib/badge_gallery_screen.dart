import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/database_link.dart';

// ============================================================
// MALAYSIA GO THEME
// ============================================================

const Color deepBlue = Color(0xFF064A86);
const Color navy = Color(0xFF102257);
const Color primaryBlue = Color(0xFF2E7CF6);
const Color yellow = Color(0xFFFFB51B);

const Color background = Color(0xFFF6F7FB);
const Color border = Color(0xFFE7EAF0);
const Color greyText = Color(0xFF7A8499);
const Color lightBlue = Color(0xFFEAF3FF);
const Color lightYellow = Color(0xFFFFF6DD);

// ============================================================
// BADGE GALLERY SCREEN
// ============================================================

class BadgeGalleryScreen extends StatefulWidget {
  const BadgeGalleryScreen({super.key});

  @override
  State<BadgeGalleryScreen> createState() =>
      _BadgeGalleryScreenState();
}

class _BadgeGalleryScreenState extends State<BadgeGalleryScreen> {
  static const String _bucketName = 'Badges';

  bool _isLoading = true;

  List<Map<String, dynamic>> _badges = [];

  int _totalUsers = 0;

  @override
  void initState() {
    super.initState();
    _loadBadges();
  }

  // ==========================================================
  // LOAD BADGES
  // ==========================================================

  Future<void> _loadBadges() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await DatabaseLink.client
          .from('badges')
          .select(
        'id, name, description, icon_name, created_at, '
            'image_url, xp_required',
      )
          .order(
        'xp_required',
        ascending: true,
      );

      final usersResponse = await DatabaseLink.client
          .from('profiles')
          .select('id');

      if (!mounted) return;

      setState(() {
        _badges = List<Map<String, dynamic>>.from(response);
        _totalUsers =
            (usersResponse as List).length;
      });
    } catch (e) {
      if (!mounted) return;

      _showSnackBar(
        'Failed to load badges: $e',
        isError: true,
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  // ==========================================================
  // CREATE BADGE
  // ==========================================================

  Future<void> _createBadge(
      Map<String, dynamic> data,
      ) async {
    try {
      final String? imageUrl =
      await _uploadBadgeImage(
        data['imageBytes'] as Uint8List?,
        data['imageName'] as String?,
      );

      final insertData = {
        'name': data['name'],
        'description': data['description'],
        'icon_name': data['iconName'],
        'xp_required': data['xpRequired'],
        'image_url': imageUrl,
      };

      await DatabaseLink.client
          .from('badges')
          .insert(insertData);

      if (!mounted) return;

      Navigator.of(context).pop();

      _showSnackBar(
        'Badge created successfully.',
      );

      await _loadBadges();
    } catch (e) {
      if (!mounted) return;

      _showSnackBar(
        'Failed to create badge: $e',
        isError: true,
      );
    }
  }

  // ==========================================================
  // UPDATE BADGE
  // ==========================================================

  Future<void> _updateBadge(
      Map<String, dynamic> existing,
      Map<String, dynamic> data,
      ) async {
    final String badgeId =
    existing['id'].toString();

    final String? oldImageUrl =
    existing['image_url']?.toString();

    String? newImageUrl =
        oldImageUrl;

    String? uploadedFileName;

    try {
      final Uint8List? imageBytes =
      data['imageBytes'] as Uint8List?;

      final String? imageName =
      data['imageName'] as String?;

      if (imageBytes != null &&
          imageName != null &&
          imageName.isNotEmpty) {
        newImageUrl =
        await _uploadBadgeImage(
          imageBytes,
          imageName,
        );

        uploadedFileName =
            _extractFileNameFromUrl(
              newImageUrl,
            );
      }

      final updateData = {
        'name': data['name'],
        'description': data['description'],
        'icon_name': data['iconName'],
        'xp_required': data['xpRequired'],
        'image_url': newImageUrl,
      };

      await DatabaseLink.client
          .from('badges')
          .update(updateData)
          .eq('id', badgeId);

      // Delete old image only after
      // database update succeeds.
      if (uploadedFileName != null &&
          oldImageUrl != null &&
          oldImageUrl.isNotEmpty) {
        final oldFileName =
        _extractFileNameFromUrl(
          oldImageUrl,
        );

        if (oldFileName != null &&
            oldFileName.isNotEmpty &&
            oldFileName != uploadedFileName) {
          try {
            await DatabaseLink.client.storage
                .from(_bucketName)
                .remove([oldFileName]);
          } catch (_) {
            // Ignore storage cleanup failure.
          }
        }
      }

      if (!mounted) return;

      Navigator.of(context).pop();

      _showSnackBar(
        'Badge updated successfully.',
      );

      await _loadBadges();
    } catch (e) {
      // If a new image was uploaded but the DB
      // update failed, remove the uploaded image.
      if (uploadedFileName != null) {
        try {
          await DatabaseLink.client.storage
              .from(_bucketName)
              .remove([uploadedFileName]);
        } catch (_) {
          // Ignore cleanup failure.
        }
      }

      if (!mounted) return;

      _showSnackBar(
        'Failed to update badge: $e',
        isError: true,
      );
    }
  }

  // ==========================================================
  // DELETE BADGE
  // ==========================================================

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
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: navy,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "$badgeName"? '
                'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: greyText,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      final String badgeId =
      badge['id'].toString();

      final String? imageUrl =
      badge['image_url']?.toString();

      await DatabaseLink.client
          .from('badges')
          .delete()
          .eq('id', badgeId);

      if (imageUrl != null &&
          imageUrl.isNotEmpty) {
        final fileName =
        _extractFileNameFromUrl(imageUrl);

        if (fileName != null &&
            fileName.isNotEmpty) {
          try {
            await DatabaseLink.client.storage
                .from(_bucketName)
                .remove([fileName]);
          } catch (_) {
            // Ignore image cleanup failure.
          }
        }
      }

      if (!mounted) return;

      _showSnackBar(
        'Badge deleted successfully.',
      );

      await _loadBadges();
    } catch (e) {
      if (!mounted) return;

      _showSnackBar(
        'Failed to delete badge: $e',
        isError: true,
      );
    }
  }

  // ==========================================================
  // IMAGE UPLOAD
  // ==========================================================

  Future<String?> _uploadBadgeImage(
      Uint8List? bytes,
      String? originalName,
      ) async {
    if (bytes == null ||
        originalName == null ||
        originalName.isEmpty) {
      return null;
    }

    final extension =
    _getFileExtension(originalName);

    final timestamp =
        DateTime.now().millisecondsSinceEpoch;

    final safeExtension =
    extension.isEmpty ? 'jpg' : extension;

    final fileName =
        'badge_$timestamp.$safeExtension';

    final contentType =
    _getContentType(safeExtension);

    await DatabaseLink.client.storage
        .from(_bucketName)
        .uploadBinary(
      fileName,
      bytes,
      fileOptions: FileOptions(
        upsert: true,
        contentType: contentType,
      ),
    );

    return DatabaseLink.client.storage
        .from(_bucketName)
        .getPublicUrl(fileName);
  }

  String _getFileExtension(
      String fileName,
      ) {
    final dotIndex =
    fileName.lastIndexOf('.');

    if (dotIndex == -1) {
      return '';
    }

    return fileName
        .substring(dotIndex + 1)
        .toLowerCase();
  }

  String _getContentType(
      String extension,
      ) {
    switch (extension.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  String? _extractFileNameFromUrl(
      String? url,
      ) {
    if (url == null ||
        url.isEmpty) {
      return null;
    }

    try {
      final uri = Uri.parse(url);

      final segments =
          uri.pathSegments;

      final bucketIndex =
      segments.indexOf(_bucketName);

      if (bucketIndex != -1 &&
          bucketIndex + 1 <
              segments.length) {
        return Uri.decodeComponent(
          segments
              .sublist(bucketIndex + 1)
              .join('/'),
        );
      }

      if (segments.isNotEmpty) {
        return Uri.decodeComponent(
          segments.last,
        );
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  // ==========================================================
  // ADD BADGE DIALOG
  // ==========================================================

  Future<void> _showAddBadgeDialog() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return _BadgeFormDialog(
          onSubmit: _createBadge,
        );
      },
    );
  }

  // ==========================================================
  // EDIT BADGE DIALOG
  // ==========================================================

  Future<void> _showEditBadgeDialog(
      Map<String, dynamic> badge,
      ) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return _BadgeFormDialog(
          badge: badge,
          onSubmit: (data) =>
              _updateBadge(
                badge,
                data,
              ),
        );
      },
    );
  }

  // ==========================================================
  // SNACKBAR
  // ==========================================================

  void _showSnackBar(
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
          backgroundColor:
          isError ? Colors.red : deepBlue,
          behavior:
          SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(12),
          ),
        ),
      );
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: RefreshIndicator(
        onRefresh: _loadBadges,
        child: _buildBody(),
      ),
      floatingActionButton:
      FloatingActionButton.extended(
        onPressed: _showAddBadgeDialog,
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(
          Icons.add_rounded,
        ),
        label: const Text(
          'Add Badge',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // BODY
  // ==========================================================

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: primaryBlue,
        ),
      );
    }

    return CustomScrollView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(
              24,
              24,
              24,
              16,
            ),
            child: _buildHeader(),
          ),
        ),
        if (_badges.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(),
          )
        else
          SliverPadding(
            padding:
            const EdgeInsets.fromLTRB(
              24,
              4,
              24,
              100,
            ),
            sliver:
            SliverGrid(
              delegate:
              SliverChildBuilderDelegate(
                    (context, index) {
                  return _buildBadgeCard(
                    _badges[index],
                  );
                },
                childCount:
                _badges.length,
              ),
              gridDelegate:
              const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 390,
                mainAxisExtent: 395,
                crossAxisSpacing: 18,
                mainAxisSpacing: 18,
              ),
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // HEADER
  // ==========================================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: lightBlue,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color:
          primaryBlue.withValues(alpha: 0.12),
        ),
      ),
      child: LayoutBuilder(
        builder:
            (context, constraints) {
          final compact =
              constraints.maxWidth < 600;

          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration:
                    BoxDecoration(
                      color: lightYellow,
                      borderRadius:
                      BorderRadius.circular(
                        14,
                      ),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      color: yellow,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Badge Management',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight:
                            FontWeight.w900,
                            color: navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Create and manage achievement badges '
                              'for Malaysia GO users.',
                          style: TextStyle(
                            fontSize: 14,
                            color: greyText,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _buildSummaryChip(
                    icon:
                    Icons.workspace_premium_rounded,
                    label:
                    '${_badges.length} Badges',
                    color: yellow,
                    background:
                    lightYellow,
                  ),
                  _buildSummaryChip(
                    icon:
                    Icons.people_alt_rounded,
                    label:
                    '$_totalUsers Users',
                    color: primaryBlue,
                    background:
                    Colors.white,
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 18),
                const Divider(
                  color: border,
                  height: 1,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 17,
                      color: greyText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Badges are unlocked when users reach '
                            'the required XP.',
                        style: TextStyle(
                          fontSize: 13,
                          color: greyText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryChip({
    required IconData icon,
    required String label,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(
            alpha: 0.15,
          ),
        ),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 19,
            color: color,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // EMPTY STATE
  // ==========================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: lightYellow,
                borderRadius:
                BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                size: 46,
                color: yellow,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No badges yet',
              style: TextStyle(
                fontSize: 21,
                fontWeight:
                FontWeight.w900,
                color: navy,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Create your first badge to start '
                  'building the achievement system.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: greyText,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed:
              _showAddBadgeDialog,
              icon: const Icon(
                Icons.add_rounded,
              ),
              label: const Text(
                'Create Badge',
              ),
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                primaryBlue,
                foregroundColor:
                Colors.white,
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // BADGE CARD
  // ==========================================================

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

    final String? imageUrl =
    badge['image_url']
        ?.toString();

    final int xp =
    _toInt(badge['xp_required']);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color: border,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withValues(
              alpha: 0.04,
            ),
            blurRadius: 14,
            offset:
            const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            // --------------------------------------------------
            // IMAGE
            // --------------------------------------------------

            Expanded(
              child: Container(
                width: double.infinity,
                color: lightBlue,
                child: imageUrl != null &&
                    imageUrl.isNotEmpty
                    ? Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder:
                      (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return _buildImagePlaceholder();
                  },
                  loadingBuilder:
                      (
                      context,
                      child,
                      loadingProgress,
                      ) {
                    if (loadingProgress ==
                        null) {
                      return child;
                    }

                    return const Center(
                      child:
                      CircularProgressIndicator(
                        color:
                        primaryBlue,
                        strokeWidth: 2,
                      ),
                    );
                  },
                )
                    : _buildImagePlaceholder(),
              ),
            ),

            // --------------------------------------------------
            // DETAILS
            // --------------------------------------------------

            Padding(
              padding:
              const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight:
                      FontWeight.w900,
                      color: navy,
                    ),
                  ),

                  const SizedBox(height: 7),

                  SizedBox(
                    height: 40,
                    child: Text(
                      description.isEmpty
                          ? 'No description provided.'
                          : description,
                      maxLines: 2,
                      overflow:
                      TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: greyText,
                        height: 1.45,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration:
                    BoxDecoration(
                      color: lightYellow,
                      borderRadius:
                      BorderRadius.circular(
                        10,
                      ),
                    ),
                    child: Row(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 18,
                          color: yellow,
                        ),
                        const SizedBox(
                          width: 5,
                        ),
                        Text(
                          '$xp XP required',
                          style:
                          const TextStyle(
                            color: navy,
                            fontSize: 12,
                            fontWeight:
                            FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _showEditBadgeDialog(
                                badge,
                              ),
                          icon: const Icon(
                            Icons.edit_rounded,
                            size: 17,
                          ),
                          label: const Text(
                            'Edit',
                          ),
                          style:
                          OutlinedButton.styleFrom(
                            foregroundColor:
                            primaryBlue,
                            side:
                            const BorderSide(
                              color:
                              primaryBlue,
                            ),
                            padding:
                            const EdgeInsets
                                .symmetric(
                              vertical: 11,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: IconButton(
                          onPressed: () =>
                              _deleteBadge(
                                badge,
                              ),
                          tooltip:
                          'Delete badge',
                          style:
                          IconButton.styleFrom(
                            foregroundColor:
                            Colors.red,
                            backgroundColor:
                            Colors.red
                                .withValues(
                              alpha: 0.07,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                10,
                              ),
                            ),
                          ),
                          icon:
                          const Icon(
                            Icons
                                .delete_outline_rounded,
                            size: 20,
                          ),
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

  Widget _buildImagePlaceholder() {
    return Center(
      child: Container(
        width: 82,
        height: 82,
        decoration: BoxDecoration(
          color: lightYellow,
          borderRadius:
          BorderRadius.circular(22),
        ),
        child: const Icon(
          Icons.workspace_premium_rounded,
          size: 44,
          color: yellow,
        ),
      ),
    );
  }

  int _toInt(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value.toString(),
    ) ??
        0;
  }
}

// ============================================================
// BADGE FORM DIALOG
// ============================================================

class _BadgeFormDialog
    extends StatefulWidget {
  final Map<String, dynamic>? badge;

  final Future<void> Function(
      Map<String, dynamic> data,
      ) onSubmit;

  const _BadgeFormDialog({
    this.badge,
    required this.onSubmit,
  });

  @override
  State<_BadgeFormDialog> createState() =>
      _BadgeFormDialogState();
}

class _BadgeFormDialogState
    extends State<_BadgeFormDialog> {
  final _formKey =
  GlobalKey<FormState>();

  late final TextEditingController
  _nameController;

  late final TextEditingController
  _descriptionController;

  late final TextEditingController
  _xpController;

  late final TextEditingController
  _iconController;

  final ImagePicker _imagePicker =
  ImagePicker();

  Uint8List? _selectedImageBytes;

  String? _selectedImageName;

  String? _existingImageUrl;

  bool _isSaving = false;

  bool get _isEditing =>
      widget.badge != null;

  @override
  void initState() {
    super.initState();

    final badge =
        widget.badge;

    _nameController =
        TextEditingController(
          text:
          badge?['name']?.toString() ??
              '',
        );

    _descriptionController =
        TextEditingController(
          text:
          badge?['description']
              ?.toString() ??
              '',
        );

    _xpController =
        TextEditingController(
          text:
          badge?['xp_required']
              ?.toString() ??
              '',
        );

    _iconController =
        TextEditingController(
          text:
          badge?['icon_name']
              ?.toString() ??
              '',
        );

    _existingImageUrl =
        badge?['image_url']
            ?.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _xpController.dispose();
    _iconController.dispose();

    super.dispose();
  }

  // ==========================================================
  // PICK IMAGE
  // ==========================================================

  Future<void> _pickImage() async {
    try {
      final XFile? image =
      await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      if (image == null) return;

      final bytes =
      await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        _selectedImageBytes = bytes;
        _selectedImageName =
            image.name;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Failed to select image: $e',
            ),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  // ==========================================================
  // VALIDATION
  // ==========================================================

  String? _validateName(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Badge name is required.';
    }

    if (text.length < 3) {
      return 'Badge name must be at least 3 characters.';
    }

    if (text.length > 100) {
      return 'Badge name cannot exceed 100 characters.';
    }

    return null;
  }

  String? _validateXp(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'XP required is required.';
    }

    final xp =
    int.tryParse(text);

    if (xp == null) {
      return 'XP must be a whole number.';
    }

    if (xp < 0) {
      return 'XP cannot be negative.';
    }

    if (xp > 100000) {
      return 'XP cannot exceed 100000.';
    }

    return null;
  }

  String? _validateDescription(
      String? value,
      ) {
    final text =
        value?.trim() ?? '';

    if (text.length > 1000) {
      return 'Description cannot exceed 1000 characters.';
    }

    return null;
  }

  // ==========================================================
  // SUBMIT
  // ==========================================================

  Future<void> _submit() async {
    if (!_formKey.currentState!
        .validate()) {
      return;
    }

    // Image is required when creating.
    if (!_isEditing &&
        _selectedImageBytes == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a badge image.',
            ),
            backgroundColor: Colors.red,
          ),
        );

      return;
    }

    setState(() {
      _isSaving = true;
    });

    final data = {
      'name':
      _nameController.text.trim(),
      'description':
      _descriptionController.text.trim(),
      'iconName':
      _iconController.text.trim().isEmpty
          ? null
          : _iconController.text.trim(),
      'xpRequired':
      int.parse(
        _xpController.text.trim(),
      ),
      'imageBytes':
      _selectedImageBytes,
      'imageName':
      _selectedImageName,
    };

    try {
      await widget.onSubmit(data);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });
    }
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding:
      const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(22),
      ),
      child: ConstrainedBox(
        constraints:
        const BoxConstraints(
          maxWidth: 650,
          maxHeight: 850,
        ),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            _buildDialogHeader(),

            Flexible(
              child: SingleChildScrollView(
                padding:
                const EdgeInsets.fromLTRB(
                  22,
                  8,
                  22,
                  10,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle(
                        'Badge Information',
                        Icons
                            .workspace_premium_rounded,
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      TextFormField(
                        controller:
                        _nameController,
                        enabled:
                        !_isSaving,
                        maxLength: 100,
                        validator:
                        _validateName,
                        decoration:
                        _inputDecoration(
                          label:
                          'Badge Name',
                          hint:
                          'e.g. Penang Explorer',
                          prefixIcon:
                          Icons
                              .badge_rounded,
                        ),
                      ),

                      const SizedBox(
                        height: 8,
                      ),

                      TextFormField(
                        controller:
                        _descriptionController,
                        enabled:
                        !_isSaving,
                        maxLines: 4,
                        maxLength: 1000,
                        validator:
                        _validateDescription,
                        decoration:
                        _inputDecoration(
                          label:
                          'Description',
                          hint:
                          'Describe how users earn this badge.',
                          prefixIcon:
                          Icons
                              .description_rounded,
                          alignLabelWithHint:
                          true,
                        ),
                      ),

                      const SizedBox(
                        height: 8,
                      ),

                      Row(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child:
                            TextFormField(
                              controller:
                              _xpController,
                              enabled:
                              !_isSaving,
                              keyboardType:
                              TextInputType
                                  .number,
                              validator:
                              _validateXp,
                              decoration:
                              _inputDecoration(
                                label:
                                'XP Required',
                                hint:
                                'e.g. 500',
                                prefixIcon:
                                Icons
                                    .bolt_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 14,
                          ),
                          Expanded(
                            child:
                            TextFormField(
                              controller:
                              _iconController,
                              enabled:
                              !_isSaving,
                              decoration:
                              _inputDecoration(
                                label:
                                'Icon Name',
                                hint:
                                'Optional',
                                prefixIcon:
                                Icons
                                    .emoji_emotions_rounded,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(
                        height: 24,
                      ),

                      _buildSectionTitle(
                        'Badge Artwork',
                        Icons
                            .image_rounded,
                      ),

                      const SizedBox(
                        height: 6,
                      ),

                      const Text(
                        'Recommended size: 204 × 279 px.',
                        style: TextStyle(
                          fontSize: 12,
                          color: greyText,
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      _buildImagePicker(),

                      const SizedBox(
                        height: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            _DialogActions(
              isSaving: _isSaving,
              onCancel: () =>
                  Navigator.of(context)
                      .pop(),
              onSave: _submit,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // DIALOG HEADER
  // ==========================================================

  Widget _buildDialogHeader() {
    return Container(
      padding:
      const EdgeInsets.fromLTRB(
        22,
        20,
        14,
        20,
      ),
      decoration: const BoxDecoration(
        color: lightBlue,
        borderRadius:
        BorderRadius.only(
          topLeft:
          Radius.circular(22),
          topRight:
          Radius.circular(22),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: lightYellow,
              borderRadius:
              BorderRadius.circular(
                13,
              ),
            ),
            child: const Icon(
              Icons
                  .workspace_premium_rounded,
              color: yellow,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing
                      ? 'Edit Badge'
                      : 'Create Badge',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight:
                    FontWeight.w900,
                    color: navy,
                  ),
                ),
                const SizedBox(
                  height: 3,
                ),
                Text(
                  _isEditing
                      ? 'Update the badge details below.'
                      : 'Add a new achievement badge.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: greyText,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _isSaving
                ? null
                : () =>
                Navigator.of(context)
                    .pop(),
            icon: const Icon(
              Icons.close_rounded,
            ),
            color: navy,
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // SECTION TITLE
  // ==========================================================

  Widget _buildSectionTitle(
      String title,
      IconData icon,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color: primaryBlue,
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight:
            FontWeight.w900,
            color: navy,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // IMAGE PICKER
  // ==========================================================

  Widget _buildImagePicker() {
    final hasNewImage =
        _selectedImageBytes != null;

    final hasExistingImage =
        _existingImageUrl != null &&
            _existingImageUrl!.isNotEmpty;

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 230,
          decoration: BoxDecoration(
            color: lightBlue,
            borderRadius:
            BorderRadius.circular(16),
            border: Border.all(
              color: border,
            ),
          ),
          child: ClipRRect(
            borderRadius:
            BorderRadius.circular(16),
            child: hasNewImage
                ? Image.memory(
              _selectedImageBytes!,
              fit: BoxFit.contain,
            )
                : hasExistingImage
                ? Image.network(
              _existingImageUrl!,
              fit: BoxFit.contain,
              errorBuilder:
                  (
                  context,
                  error,
                  stackTrace,
                  ) {
                return _emptyImageArea();
              },
            )
                : _emptyImageArea(),
          ),
        ),

        const SizedBox(
          height: 10,
        ),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isSaving
                ? null
                : _pickImage,
            icon: const Icon(
              Icons
                  .add_photo_alternate_rounded,
              size: 19,
            ),
            label: Text(
              hasNewImage
                  ? 'Change Image'
                  : 'Select Image',
            ),
            style:
            OutlinedButton.styleFrom(
              foregroundColor:
              primaryBlue,
              side:
              const BorderSide(
                color: primaryBlue,
              ),
              padding:
              const EdgeInsets.symmetric(
                vertical: 12,
              ),
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  11,
                ),
              ),
            ),
          ),
        ),

        if (_selectedImageName != null) ...[
          const SizedBox(height: 7),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 16,
                color: deepBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _selectedImageName!,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: deepBlue,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _emptyImageArea() {
    return Column(
      mainAxisAlignment:
      MainAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration:
          BoxDecoration(
            color: lightYellow,
            borderRadius:
            BorderRadius.circular(
              18,
            ),
          ),
          child: const Icon(
            Icons.image_rounded,
            size: 32,
            color: yellow,
          ),
        ),
        const SizedBox(
          height: 10,
        ),
        const Text(
          'No badge image selected',
          style: TextStyle(
            fontWeight:
            FontWeight.w700,
            color: navy,
          ),
        ),
        const SizedBox(
          height: 3,
        ),
        const Text(
          'Upload a badge artwork',
          style: TextStyle(
            fontSize: 12,
            color: greyText,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // INPUT DECORATION
  // ==========================================================

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData prefixIcon,
    bool alignLabelWithHint = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      alignLabelWithHint:
      alignLabelWithHint,
      prefixIcon: Icon(
        prefixIcon,
        color: greyText,
        size: 20,
      ),
      filled: true,
      fillColor: Colors.white,
      counterStyle:
      const TextStyle(
        fontSize: 11,
        color: greyText,
      ),
      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide:
        const BorderSide(
          color: border,
        ),
      ),
      enabledBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide:
        const BorderSide(
          color: border,
        ),
      ),
      focusedBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide:
        const BorderSide(
          color: primaryBlue,
          width: 1.5,
        ),
      ),
      errorBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide:
        const BorderSide(
          color: Colors.red,
        ),
      ),
      focusedErrorBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide:
        const BorderSide(
          color: Colors.red,
          width: 1.5,
        ),
      ),
    );
  }
}

// ============================================================
// DIALOG ACTIONS
// ============================================================

class _DialogActions
    extends StatelessWidget {
  final bool isSaving;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  const _DialogActions({
    required this.isSaving,
    required this.onCancel,
    required this.onSave,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20,
      ),
      child: Wrap(
        alignment:
        WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed:
            isSaving ? null : onCancel,
            style:
            OutlinedButton.styleFrom(
              foregroundColor: navy,
              side:
              const BorderSide(
                color: border,
              ),
              padding:
              const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 12,
              ),
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  10,
                ),
              ),
            ),
            child: const Text(
              'Cancel',
            ),
          ),
          ElevatedButton.icon(
            onPressed:
            isSaving ? null : onSave,
            icon: isSaving
                ? const SizedBox(
              width: 16,
              height: 16,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
                : const Icon(
              Icons.save_rounded,
              size: 18,
            ),
            label: Text(
              isSaving
                  ? 'Saving...'
                  : 'Save',
            ),
            style:
            ElevatedButton.styleFrom(
              backgroundColor:
              primaryBlue,
              foregroundColor:
              Colors.white,
              padding:
              const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}