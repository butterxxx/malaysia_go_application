import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'database/database_link.dart';
import 'storage_helper.dart';

class ManageVouchersScreen extends StatefulWidget {
  const ManageVouchersScreen({super.key});

  @override
  State<ManageVouchersScreen> createState() =>
      _ManageVouchersScreenState();
}

class _ManageVouchersScreenState extends State<ManageVouchersScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDeleting = false;

  List<Map<String, dynamic>> _vouchers = [];

  String _selectedCategory = 'All';

  // =========================================================
  // CATEGORIES
  // =========================================================

  static const List<String> _categories = [
    'All',
    'Food & Dining',
    'Cafes',
    'Hotels & Accommodation',
    'Attractions',
    'Transport',
    'Shopping',
    'Services',
  ];

  static const List<String> _formCategories = [
    'Food & Dining',
    'Cafes',
    'Hotels & Accommodation',
    'Attractions',
    'Transport',
    'Shopping',
    'Services',
  ];

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();
    _loadVouchers();
  }

  // =========================================================
  // LOAD VOUCHERS
  // =========================================================

  Future<void> _loadVouchers() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await DatabaseLink.client
          .from('vouchers')
          .select()
          .order('created_at', ascending: false);

      final List<Map<String, dynamic>> loadedVouchers =
      (response as List)
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      if (!mounted) return;

      setState(() {
        _vouchers = loadedVouchers;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('LOAD VOUCHERS ERROR: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(
        'Failed to load vouchers.\n\n'
            '${_friendlyDatabaseError(e)}',
      );
    }
  }

  // =========================================================
  // FILTERED VOUCHERS
  // =========================================================

  List<Map<String, dynamic>> get _filteredVouchers {
    if (_selectedCategory == 'All') {
      return _vouchers;
    }

    return _vouchers.where((voucher) {
      final String category =
          voucher['category']?.toString().trim() ?? '';

      return category == _selectedCategory;
    }).toList();
  }

  // =========================================================
  // DELETE STORAGE IMAGE
  // =========================================================

  Future<void> _deleteVoucherStorageImage(
      String? imagePath,
      ) async {
    if (imagePath == null) return;

    String storagePath = imagePath.trim();

    if (storagePath.isEmpty) return;

    // ---------------------------------------------------------
    // If database contains a full URL, extract Storage path.
    // ---------------------------------------------------------

    if (storagePath.startsWith('http://') ||
        storagePath.startsWith('https://')) {
      final Uri? uri = Uri.tryParse(storagePath);

      if (uri != null) {
        final String path = uri.path;

        const List<String> possibleMarkers = [
          '/Vouchers/',
          '/vouchers/',
        ];

        for (final marker in possibleMarkers) {
          final int index = path.indexOf(marker);

          if (index != -1) {
            storagePath = path.substring(
              index + marker.length,
            );

            try {
              storagePath = Uri.decodeComponent(storagePath);
            } catch (_) {}

            break;
          }
        }
      }
    }

    try {
      debugPrint(
        'Deleting Voucher Storage image: $storagePath',
      );

      await DatabaseLink.client.storage
          .from(StorageHelper.vouchersBucket)
          .remove([
        storagePath,
      ]);

      debugPrint(
        'Voucher Storage image deleted successfully.',
      );
    } catch (e) {
      // -------------------------------------------------------
      // Storage cleanup failure should not make the whole
      // database operation appear to have failed.
      // -------------------------------------------------------

      debugPrint(
        'Voucher Storage delete error: $e',
      );
    }
  }

  // =========================================================
  // CHECK DUPLICATE CODE
  // =========================================================

  Future<bool> _voucherCodeExists(
      String code, {
        String? currentVoucherId,
      }) async {
    final response = await DatabaseLink.client
        .from('vouchers')
        .select('id, code')
        .eq('code', code);

    final List rows = response as List;

    for (final row in rows) {
      final String id =
          row['id']?.toString() ?? '';

      if (currentVoucherId == null || id != currentVoucherId) {
        return true;
      }
    }

    return false;
  }

  // =========================================================
  // SHOW ADD / EDIT DIALOG
  // =========================================================

  Future<void> _showVoucherDialog({
    Map<String, dynamic>? voucher,
  }) async {
    if (_isSaving || _isDeleting) return;

    final bool isEditing = voucher != null;

    final VoucherFormResult? result =
    await showDialog<VoucherFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return VoucherFormDialog(
          voucher: voucher,
          categories: _formCategories,
        );
      },
    );

    if (result == null) {
      return;
    }

    // =======================================================
    // CHECK DUPLICATE CODE BEFORE UPLOAD
    // =======================================================

    if (!mounted) return;

    setState(() {
      _isSaving = true;
    });

    String? newImagePath;

    try {
      final String? currentId =
      isEditing ? voucher!['id']?.toString() : null;

      final bool duplicate = await _voucherCodeExists(
        result.code,
        currentVoucherId: currentId,
      );

      if (duplicate) {
        throw Exception(
          'DUPLICATE_VOUCHER_CODE',
        );
      }

      // =====================================================
      // UPLOAD NEW IMAGE
      // =====================================================

      if (result.selectedImage != null) {
        debugPrint(
          'Uploading new voucher image...',
        );

        newImagePath =
        await StorageHelper.uploadVoucherImage(
          result.selectedImage!,
        );

        if (newImagePath == null ||
            newImagePath!.trim().isEmpty) {
          throw Exception(
            'VOUCHER_IMAGE_UPLOAD_FAILED',
          );
        }
      }

      // =====================================================
      // PREPARE DATABASE DATA
      // =====================================================

      final Map<String, dynamic> voucherData = {
        'business_name': result.businessName,
        'title': result.title,
        'description': result.description,
        'category': result.category,
        'discount_percent': result.discountPercent,
        'points_required': result.pointsRequired,
        'code': result.code,
        'expiry_date': _dateToString(
          result.expiryDate,
        ),
        'is_active': result.isActive,
      };

      // -----------------------------------------------------
      // Only change image_url if a new image was selected.
      // -----------------------------------------------------

      if (newImagePath != null) {
        voucherData['image_url'] = newImagePath;
      }

      // =====================================================
      // CREATE
      // =====================================================

      if (!isEditing) {
        debugPrint(
          'Creating voucher...',
        );

        await DatabaseLink.client
            .from('vouchers')
            .insert(voucherData);

        debugPrint(
          'Voucher created successfully.',
        );

        // ---------------------------------------------------
        // IMPORTANT:
        // Database operation succeeded.
        // Do NOT delete newImagePath anymore.
        // ---------------------------------------------------

        if (!mounted) return;

        _showSuccess(
          'Voucher created successfully.',
        );
      }

      // =====================================================
      // UPDATE
      // =====================================================

      else {
        final String id =
            voucher!['id']?.toString() ?? '';

        if (id.isEmpty) {
          throw Exception(
            'The voucher ID is missing.',
          );
        }

        debugPrint(
          'Updating voucher: $id',
        );

        await DatabaseLink.client
            .from('vouchers')
            .update(voucherData)
            .eq('id', id);

        debugPrint(
          'Voucher updated successfully.',
        );

        // ---------------------------------------------------
        // Database update succeeded.
        //
        // Only NOW remove the old image.
        // ---------------------------------------------------

        if (newImagePath != null) {
          final String? oldImage =
          voucher['image_url']?.toString();

          if (oldImage != null &&
              oldImage.trim().isNotEmpty) {
            await _deleteVoucherStorageImage(
              oldImage,
            );
          }
        }

        if (!mounted) return;

        _showSuccess(
          'Voucher updated successfully.',
        );
      }

      // =====================================================
      // REFRESH LIST
      // =====================================================
      //
      // Refresh is intentionally outside the save failure
      // cleanup logic.
      //
      // If refresh fails, the DB operation has already
      // succeeded and the uploaded image must NOT be deleted.
      // =====================================================

      try {
        await _loadVouchers();
      } catch (e) {
        debugPrint(
          'Voucher refresh error: $e',
        );
      }
    } catch (e) {
      debugPrint(
        'SAVE VOUCHER ERROR: $e',
      );

      // =====================================================
      // DATABASE OPERATION FAILED
      //
      // If a new image was uploaded but DB save failed,
      // delete the newly uploaded image.
      // =====================================================

      if (newImagePath != null &&
          newImagePath!.trim().isNotEmpty) {
        await _deleteVoucherStorageImage(
          newImagePath,
        );
      }

      if (!mounted) return;

      _showError(
        'Failed to save voucher.\n\n'
            '${_friendlyDatabaseError(e)}',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });
    }
  }

  // =========================================================
  // DELETE VOUCHER
  // =========================================================

  Future<void> _deleteVoucher(
      Map<String, dynamic> voucher,
      ) async {
    if (_isSaving || _isDeleting) return;

    final String title =
    voucher['title']?.toString().trim().isNotEmpty == true
        ? voucher['title'].toString().trim()
        : 'this voucher';

    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                Icons.delete_outline,
                color: scheme.error,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Delete Voucher?',
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to delete "$title"?\n\n'
                'The voucher image will also be removed from Storage.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    if (!mounted) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final String id =
          voucher['id']?.toString() ?? '';

      if (id.isEmpty) {
        throw Exception(
          'The voucher ID is missing.',
        );
      }

      final String? imagePath =
      voucher['image_url']?.toString();

      // =====================================================
      // DELETE DATABASE RECORD FIRST
      // =====================================================

      await DatabaseLink.client
          .from('vouchers')
          .delete()
          .eq('id', id);

      // =====================================================
      // DELETE STORAGE IMAGE
      // =====================================================

      if (imagePath != null &&
          imagePath.trim().isNotEmpty) {
        await _deleteVoucherStorageImage(
          imagePath,
        );
      }

      if (!mounted) return;

      _showSuccess(
        'Voucher deleted successfully.',
      );

      // =====================================================
      // REFRESH
      // =====================================================

      await _loadVouchers();
    } catch (e) {
      debugPrint(
        'DELETE VOUCHER ERROR: $e',
      );

      if (!mounted) return;

      _showError(
        'Failed to delete voucher.\n\n'
            '${_friendlyDatabaseError(e)}',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isDeleting = false;
      });
    }
  }

  // =========================================================
  // DATE FORMAT
  // =========================================================

  String _formatDate(
      DateTime date,
      ) {
    final String day =
    date.day.toString().padLeft(2, '0');

    final String month =
    date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  // =========================================================
  // DATABASE DATE
  // =========================================================

  String _dateToString(
      DateTime date,
      ) {
    final String month =
    date.month.toString().padLeft(2, '0');

    final String day =
    date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  // =========================================================
  // DISPLAY DATABASE DATE
  // =========================================================

  String _displayDatabaseDate(
      String date,
      ) {
    final DateTime? parsed =
    DateTime.tryParse(date);

    if (parsed == null) {
      return date;
    }

    return _formatDate(parsed);
  }

  // =========================================================
  // CHECK EXPIRY
  // =========================================================

  bool _isExpired(
      String? expiry,
      ) {
    if (expiry == null ||
        expiry.trim().isEmpty) {
      return false;
    }

    final DateTime? expiryDate =
    DateTime.tryParse(expiry);

    if (expiryDate == null) {
      return false;
    }

    final DateTime today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );

    final DateTime dateOnly = DateTime(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
    );

    return dateOnly.isBefore(today);
  }

  // =========================================================
  // SUCCESS MESSAGE
  // =========================================================

  void _showSuccess(
      String message,
      ) {
    if (!mounted) return;

    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: scheme.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =========================================================
  // ERROR MESSAGE
  // =========================================================

  void _showError(
      String message,
      ) {
    if (!mounted) return;

    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: scheme.error,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(
          seconds: 6,
        ),
      ),
    );
  }

  // =========================================================
  // FRIENDLY DATABASE ERROR
  // =========================================================

  String _friendlyDatabaseError(
      Object error,
      ) {
    final String message =
    error.toString();

    final String lower =
    message.toLowerCase();

    // -------------------------------------------------------
    // Duplicate code
    // -------------------------------------------------------

    if (message == 'DUPLICATE_VOUCHER_CODE' ||
        lower.contains('duplicate') ||
        lower.contains('unique') ||
        lower.contains('23505')) {
      return 'This redeem code already exists. '
          'Please use a different code.';
    }

    // -------------------------------------------------------
    // Image upload
    // -------------------------------------------------------

    if (message == 'VOUCHER_IMAGE_UPLOAD_FAILED') {
      return 'The voucher image could not be uploaded. '
          'Please check the Vouchers Storage bucket and '
          'its admin upload policy.';
    }

    // -------------------------------------------------------
    // RLS / permission
    // -------------------------------------------------------

    if (lower.contains('row-level security') ||
        lower.contains('rls') ||
        lower.contains('permission denied') ||
        lower.contains('not authorized') ||
        lower.contains('unauthorized')) {
      return 'You do not have permission to perform this action. '
          'Please check the Supabase admin policies.';
    }

    // -------------------------------------------------------
    // Storage
    // -------------------------------------------------------

    if (lower.contains('storage') &&
        (lower.contains('permission') ||
            lower.contains('not authorized') ||
            lower.contains('unauthorized'))) {
      return 'Voucher image Storage permission was denied. '
          'Please check the Vouchers Storage policies.';
    }

    return message;
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    final List<Map<String, dynamic>>
    filteredVouchers =
        _filteredVouchers;

    return Scaffold(
      // =======================================================
      // ADD BUTTON
      // =======================================================

      floatingActionButton:
      FloatingActionButton.extended(
        onPressed:
        _isLoading ||
            _isSaving ||
            _isDeleting
            ? null
            : () {
          _showVoucherDialog();
        },
        icon: const Icon(Icons.add),
        label: const Text(
          'Add Voucher',
        ),
      ),

      // =======================================================
      // BODY
      // =======================================================

      body: _isLoading
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : Column(
        children: [
          // =============================================
          // CATEGORY FILTER
          // =============================================

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.symmetric(
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: scheme.surface,
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow
                      .withOpacity(0.06),
                  blurRadius: 4,
                  offset:
                  const Offset(0, 2),
                ),
              ],
            ),
            child:
            SingleChildScrollView(
              scrollDirection:
              Axis.horizontal,
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 16,
              ),
              child: Row(
                children:
                _categories.map(
                      (category) {
                    final bool selected =
                        _selectedCategory ==
                            category;

                    return Padding(
                      padding:
                      const EdgeInsets
                          .only(
                        right: 8,
                      ),
                      child:
                      ChoiceChip(
                        label:
                        Text(
                          category,
                        ),
                        selected:
                        selected,
                        onSelected:
                        _isSaving ||
                            _isDeleting
                            ? null
                            : (value) {
                          if (!value) {
                            return;
                          }

                          setState(
                                () {
                              _selectedCategory =
                                  category;
                            },
                          );
                        },
                      ),
                    );
                  },
                ).toList(),
              ),
            ),
          ),

          // =============================================
          // COUNT
          // =============================================

          Padding(
            padding:
            const EdgeInsets.fromLTRB(
              16,
              12,
              16,
              4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedCategory ==
                        'All'
                        ? 'All Vouchers'
                        : _selectedCategory,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    )
                        .textTheme
                        .titleLarge
                        ?.copyWith(
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 8,
                ),
                Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration:
                  BoxDecoration(
                    color: scheme
                        .primaryContainer,
                    borderRadius:
                    BorderRadius
                        .circular(
                      20,
                    ),
                  ),
                  child: Text(
                    '${filteredVouchers.length}',
                    style: TextStyle(
                      color: scheme
                          .onPrimaryContainer,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // =============================================
          // VOUCHERS
          // =============================================

          Expanded(
            child: filteredVouchers
                .isEmpty
                ? _buildFilteredEmptyState()
                : RefreshIndicator(
              onRefresh:
              _loadVouchers,
              child:
              GridView.builder(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  16,
                  12,
                  16,
                  100,
                ),
                physics:
                const AlwaysScrollableScrollPhysics(),
                gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount:
                  2,
                  crossAxisSpacing:
                  16,
                  mainAxisSpacing:
                  16,
                  mainAxisExtent:
                  440,
                ),
                itemCount:
                filteredVouchers
                    .length,
                itemBuilder:
                    (
                    context,
                    index,
                    ) {
                  return _buildVoucherCard(
                    filteredVouchers[
                    index],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // EMPTY STATE
  // =========================================================

  Widget _buildFilteredEmptyState() {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _loadVouchers,
      child: ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(
            height: 120,
          ),
          Icon(
            Icons.local_offer_outlined,
            size: 70,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(
            height: 16,
          ),
          Center(
            child: Text(
              'No vouchers in this category',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(
            height: 8,
          ),
          Center(
            child: Text(
              'Try another category.',
              style: TextStyle(
                color:
                scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // VOUCHER CARD
  // =========================================================

  Widget _buildVoucherCard(
      Map<String, dynamic> voucher,
      ) {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    final String title =
    voucher['title']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? voucher['title'].toString()
        : 'Untitled Voucher';

    final String business =
        voucher['business_name']
            ?.toString() ??
            '';

    final String description =
        voucher['description']
            ?.toString() ??
            '';

    final String category =
        voucher['category']
            ?.toString() ??
            '';

    final int discount =
        int.tryParse(
          voucher['discount_percent']
              ?.toString() ??
              '',
        ) ??
            0;

    final int pointsRequired =
        int.tryParse(
          voucher['points_required']
              ?.toString() ??
              '',
        ) ??
            0;

    final String code =
        voucher['code']
            ?.toString() ??
            '';

    final String? imagePath =
    voucher['image_url']
        ?.toString();

    final String imageUrl =
    imagePath == null ||
        imagePath.trim().isEmpty
        ? ''
        : StorageHelper.getVoucherUrl(
      imagePath,
    );

    final bool isActive =
        voucher['is_active'] == true;

    final String expiry =
        voucher['expiry_date']
            ?.toString() ??
            '';

    final bool isExpired =
    _isExpired(expiry);

    // =======================================================
    // CARD
    // =======================================================

    return Card(
      clipBehavior:
      Clip.antiAlias,
      elevation: 2,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          // =====================================================
          // IMAGE
          // =====================================================

          SizedBox(
            height: 190,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // -------------------------------------------------
                // IMAGE
                // -------------------------------------------------

                imageUrl.isEmpty
                    ? Container(
                  color: scheme
                      .surfaceContainerHighest,
                  child: Center(
                    child: Icon(
                      Icons
                          .local_offer_outlined,
                      size: 55,
                      color: scheme
                          .onSurfaceVariant,
                    ),
                  ),
                )
                    : Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return Container(
                      color: scheme
                          .surfaceContainerHighest,
                      child:
                      Center(
                        child: Icon(
                          Icons
                              .broken_image_outlined,
                          size: 45,
                          color: scheme
                              .onSurfaceVariant,
                        ),
                      ),
                    );
                  },
                  loadingBuilder: (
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
                      CircularProgressIndicator(),
                    );
                  },
                ),

                // -------------------------------------------------
                // DISCOUNT
                // -------------------------------------------------

                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      scheme.error,
                      borderRadius:
                      BorderRadius
                          .circular(
                        20,
                      ),
                    ),
                    child: Text(
                      '$discount% OFF',
                      style: TextStyle(
                        color:
                        scheme.onError,
                        fontWeight:
                        FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),

                // -------------------------------------------------
                // STATUS
                // -------------------------------------------------

                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration:
                    BoxDecoration(
                      color: isExpired
                          ? scheme
                          .surfaceContainerHighest
                          : isActive
                          ? scheme.primary
                          : scheme
                          .onSurfaceVariant,
                      borderRadius:
                      BorderRadius
                          .circular(
                        20,
                      ),
                    ),
                    child: Text(
                      isExpired
                          ? 'EXPIRED'
                          : isActive
                          ? 'ACTIVE'
                          : 'INACTIVE',
                      style: TextStyle(
                        color: isExpired
                            ? scheme.onSurface
                            : scheme
                            .onPrimary,
                        fontWeight:
                        FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // =====================================================
          // INFORMATION
          // =====================================================

          Expanded(
            child: Padding(
              padding:
              const EdgeInsets.all(
                10,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // BUSINESS
                  Text(
                    business.isEmpty
                        ? 'No business name'
                        : business,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme
                          .onSurfaceVariant,
                      fontWeight:
                      FontWeight.w600,
                    ),
                  ),

                  const SizedBox(
                    height: 2,
                  ),

                  // CATEGORY
                  if (category.isNotEmpty)
                    Text(
                      category,
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme
                            .onSurfaceVariant,
                      ),
                    ),

                  const SizedBox(
                    height: 4,
                  ),

                  // TITLE
                  Text(
                    title,
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),

                  // DESCRIPTION
                  if (description
                      .trim()
                      .isNotEmpty)
                    Padding(
                      padding:
                      const EdgeInsets
                          .only(
                        top: 3,
                      ),
                      child: Text(
                        description,
                        maxLines: 2,
                        overflow:
                        TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme
                              .onSurfaceVariant,
                        ),
                      ),
                    ),

                  const SizedBox(
                    height: 5,
                  ),

                  // XP
                  Row(
                    children: [
                      Icon(
                        Icons.bolt,
                        size: 15,
                        color:
                        scheme.primary,
                      ),
                      const SizedBox(
                        width: 3,
                      ),
                      Text(
                        '$pointsRequired XP',
                        style:
                        const TextStyle(
                          fontSize: 11,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                      const SizedBox(
                        width: 3,
                      ),
                      Flexible(
                        child: Text(
                          'to redeem',
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          TextStyle(
                            fontSize: 9,
                            color: scheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  // CODE
                  Container(
                    width: double.infinity,
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 7,
                      vertical: 5,
                    ),
                    decoration:
                    BoxDecoration(
                      color: scheme
                          .surfaceContainerHighest,
                      borderRadius:
                      BorderRadius
                          .circular(
                        6,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons
                              .confirmation_number_outlined,
                          size: 14,
                          color: scheme
                              .onSurfaceVariant,
                        ),
                        const SizedBox(
                          width: 4,
                        ),
                        Expanded(
                          child: Text(
                            code.isEmpty
                                ? 'No code'
                                : code,
                            maxLines: 1,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              fontSize: 10,
                              fontWeight:
                              FontWeight
                                  .bold,
                              letterSpacing:
                              0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // EXPIRY
                  if (expiry.isNotEmpty)
                    Padding(
                      padding:
                      const EdgeInsets
                          .only(
                        top: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons
                                .calendar_today_outlined,
                            size: 11,
                            color: isExpired
                                ? scheme
                                .error
                                : scheme
                                .onSurfaceVariant,
                          ),
                          const SizedBox(
                            width: 4,
                          ),
                          Expanded(
                            child: Text(
                              _displayDatabaseDate(
                                expiry,
                              ),
                              maxLines: 1,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                color: isExpired
                                    ? scheme
                                    .error
                                    : scheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const Spacer(),

                  // =================================================
                  // ACTIONS
                  // =================================================

                  Row(
                    mainAxisAlignment:
                    MainAxisAlignment.end,
                    children: [
                      // EDIT
                      IconButton(
                        tooltip:
                        'Edit',
                        visualDensity:
                        VisualDensity
                            .compact,
                        padding:
                        EdgeInsets.zero,
                        constraints:
                        const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed:
                        _isSaving ||
                            _isDeleting
                            ? null
                            : () {
                          _showVoucherDialog(
                            voucher:
                            voucher,
                          );
                        },
                        icon: Icon(
                          Icons
                              .edit_outlined,
                          size: 18,
                          color:
                          scheme.primary,
                        ),
                      ),

                      // DELETE
                      IconButton(
                        tooltip:
                        'Delete',
                        visualDensity:
                        VisualDensity
                            .compact,
                        padding:
                        EdgeInsets.zero,
                        constraints:
                        const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed:
                        _isSaving ||
                            _isDeleting
                            ? null
                            : () {
                          _deleteVoucher(
                            voucher,
                          );
                        },
                        icon: Icon(
                          Icons
                              .delete_outline,
                          size: 18,
                          color:
                          scheme.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// VOUCHER FORM RESULT
// ============================================================================

class VoucherFormResult {
  final String businessName;
  final String title;
  final String description;
  final String category;
  final int discountPercent;
  final int pointsRequired;
  final String code;
  final DateTime expiryDate;
  final bool isActive;
  final XFile? selectedImage;

  const VoucherFormResult({
    required this.businessName,
    required this.title,
    required this.description,
    required this.category,
    required this.discountPercent,
    required this.pointsRequired,
    required this.code,
    required this.expiryDate,
    required this.isActive,
    required this.selectedImage,
  });
}

// ============================================================================
// VOUCHER FORM DIALOG
// ============================================================================
//
// IMPORTANT:
//
// This is deliberately a separate StatefulWidget.
//
// It replaces the old StatefulBuilder implementation and prevents the
// dialog from retaining async callbacks that try to update a disposed
// StatefulBuilder after Navigator.pop().
// ============================================================================

class VoucherFormDialog extends StatefulWidget {
  final Map<String, dynamic>? voucher;
  final List<String> categories;

  const VoucherFormDialog({
    super.key,
    required this.voucher,
    required this.categories,
  });

  @override
  State<VoucherFormDialog> createState() =>
      _VoucherFormDialogState();
}

class _VoucherFormDialogState
    extends State<VoucherFormDialog> {
  // =========================================================
  // FORM
  // =========================================================

  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  // =========================================================
  // CONTROLLERS
  // =========================================================

  late final TextEditingController
  _businessController;

  late final TextEditingController
  _titleController;

  late final TextEditingController
  _descriptionController;

  late final TextEditingController
  _discountController;

  late final TextEditingController
  _pointsController;

  late final TextEditingController
  _codeController;

  // =========================================================
  // STATE
  // =========================================================

  late String _selectedCategory;

  DateTime? _selectedExpiryDate;

  late bool _isActive;

  XFile? _selectedImage;

  Uint8List? _selectedImageBytes;

  bool _isPickingImage = false;
  bool _isPickingDate = false;

  // =========================================================
  // EXISTING IMAGE
  // =========================================================

  String? get _existingImage {
    final String? value =
    widget.voucher?['image_url']
        ?.toString();

    if (value == null ||
        value.trim().isEmpty) {
      return null;
    }

    return value.trim();
  }

  // =========================================================
  // EDIT MODE
  // =========================================================

  bool get _isEditing =>
      widget.voucher != null;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    final Map<String, dynamic>? voucher =
        widget.voucher;

    _businessController =
        TextEditingController(
          text: voucher?['business_name']
              ?.toString() ??
              '',
        );

    _titleController =
        TextEditingController(
          text: voucher?['title']
              ?.toString() ??
              '',
        );

    _descriptionController =
        TextEditingController(
          text: voucher?['description']
              ?.toString() ??
              '',
        );

    _discountController =
        TextEditingController(
          text: voucher?['discount_percent']
              ?.toString() ??
              '',
        );

    _pointsController =
        TextEditingController(
          text: voucher?['points_required']
              ?.toString() ??
              '',
        );

    _codeController =
        TextEditingController(
          text: voucher?['code']
              ?.toString() ??
              '',
        );

    // ---------------------------------------------------------
    // CATEGORY
    // ---------------------------------------------------------

    String category =
        voucher?['category']
            ?.toString()
            .trim() ??
            '';

    if (!widget.categories.contains(
      category,
    )) {
      category =
      widget.categories.isNotEmpty
          ? widget.categories.first
          : '';
    }

    _selectedCategory =
        category;

    // ---------------------------------------------------------
    // EXPIRY
    // ---------------------------------------------------------

    final String? expiry =
    voucher?['expiry_date']
        ?.toString();

    if (expiry != null &&
        expiry.trim().isNotEmpty) {
      _selectedExpiryDate =
          DateTime.tryParse(expiry);
    }

    // ---------------------------------------------------------
    // ACTIVE
    // ---------------------------------------------------------

    _isActive =
    voucher?['is_active'] == null
        ? true
        : voucher!['is_active'] == true;
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _businessController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _discountController.dispose();
    _pointsController.dispose();
    _codeController.dispose();

    super.dispose();
  }

  // =========================================================
  // PICK IMAGE
  // =========================================================

  Future<void> _chooseImage() async {
    if (_isPickingImage ||
        _isPickingDate) {
      return;
    }

    setState(() {
      _isPickingImage = true;
    });

    try {
      final ImagePicker picker =
      ImagePicker();

      final XFile? image =
      await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image == null) {
        return;
      }

      final Uint8List bytes =
      await image.readAsBytes();

      if (!mounted) return;

      if (bytes.isEmpty) {
        _showLocalError(
          'The selected image is empty.',
        );
        return;
      }

      setState(() {
        _selectedImage = image;
        _selectedImageBytes = bytes;
      });
    } catch (e) {
      debugPrint(
        'IMAGE PICKER ERROR: $e',
      );

      if (!mounted) return;

      _showLocalError(
        'Unable to select image.\n\n$e',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isPickingImage = false;
      });
    }
  }

  // =========================================================
  // PICK EXPIRY DATE
  // =========================================================

  Future<void> _chooseExpiryDate() async {
    if (_isPickingImage ||
        _isPickingDate) {
      return;
    }

    setState(() {
      _isPickingDate = true;
    });

    try {
      final DateTime now =
      DateTime.now();

      final DateTime today =
      DateTime(
        now.year,
        now.month,
        now.day,
      );

      DateTime initialDate =
          _selectedExpiryDate ??
              today;

      if (initialDate.isBefore(
        today,
      )) {
        initialDate = today;
      }

      final DateTime? picked =
      await showDatePicker(
        context: context,
        initialDate: initialDate,
        firstDate: today,
        lastDate: DateTime(
          now.year + 10,
          now.month,
          now.day,
        ),
        helpText:
        'SELECT EXPIRY DATE',
      );

      if (picked == null) {
        return;
      }

      if (!mounted) return;

      setState(() {
        _selectedExpiryDate =
            DateTime(
              picked.year,
              picked.month,
              picked.day,
            );
      });

      // Remove any previous Form validation error.
      _formKey.currentState
          ?.validate();
    } catch (e) {
      debugPrint(
        'DATE PICKER ERROR: $e',
      );

      if (!mounted) return;

      _showLocalError(
        'Unable to select expiry date.\n\n$e',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isPickingDate = false;
      });
    }
  }

  // =========================================================
  // VALIDATORS
  // =========================================================

  String? _validateBusinessName(
      String? value,
      ) {
    final String text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Business name is required.';
    }

    if (text.length < 2) {
      return 'Business name must be at least 2 characters.';
    }

    if (text.length > 100) {
      return 'Business name must not exceed 100 characters.';
    }

    return null;
  }

  String? _validateTitle(
      String? value,
      ) {
    final String text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Voucher title is required.';
    }

    if (text.length < 3) {
      return 'Voucher title must be at least 3 characters.';
    }

    if (text.length > 120) {
      return 'Voucher title must not exceed 120 characters.';
    }

    return null;
  }

  String? _validateDescription(
      String? value,
      ) {
    final String text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Description is required.';
    }

    if (text.length < 5) {
      return 'Description must be at least 5 characters.';
    }

    if (text.length > 500) {
      return 'Description must not exceed 500 characters.';
    }

    return null;
  }

  String? _validateDiscount(
      String? value,
      ) {
    final String text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Discount is required.';
    }

    final int? discount =
    int.tryParse(text);

    if (discount == null) {
      return 'Discount must be a whole number.';
    }

    if (discount < 0 ||
        discount > 100) {
      return 'Discount must be between 0 and 100.';
    }

    return null;
  }

  String? _validatePoints(
      String? value,
      ) {
    final String text =
        value?.trim() ?? '';

    if (text.isEmpty) {
      return 'XP Required is required.';
    }

    final int? points =
    int.tryParse(text);

    if (points == null) {
      return 'XP Required must be a whole number.';
    }

    if (points < 1) {
      return 'XP Required must be at least 1.';
    }

    if (points > 100000) {
      return 'XP Required must not exceed 100,000.';
    }

    return null;
  }

  String? _validateCode(
      String? value,
      ) {
    final String code =
        value?.trim().toUpperCase() ??
            '';

    if (code.isEmpty) {
      return 'Redeem code is required.';
    }

    if (code.length < 3) {
      return 'Redeem code must be at least 3 characters.';
    }

    if (code.length > 30) {
      return 'Redeem code must not exceed 30 characters.';
    }

    final RegExp validCode =
    RegExp(
      r'^[A-Z0-9_-]+$',
    );

    if (!validCode.hasMatch(code)) {
      return 'Use only letters, numbers, hyphens or underscores.';
    }

    return null;
  }

  String? _validateCategory(
      String? value,
      ) {
    if (value == null ||
        value.trim().isEmpty) {
      return 'Please select a category.';
    }

    if (!widget.categories
        .contains(value)) {
      return 'Please select a valid category.';
    }

    return null;
  }

  String? _validateExpiryDate() {
    final DateTime? date =
        _selectedExpiryDate;

    if (date == null) {
      return 'Please select an expiry date.';
    }

    final DateTime now =
    DateTime.now();

    final DateTime today =
    DateTime(
      now.year,
      now.month,
      now.day,
    );

    final DateTime selected =
    DateTime(
      date.year,
      date.month,
      date.day,
    );

    if (selected.isBefore(
      today,
    )) {
      return 'Expiry date cannot be in the past.';
    }

    return null;
  }

  // =========================================================
  // SAVE FORM
  // =========================================================

  void _submit() {
    // ---------------------------------------------------------
    // Validate normal fields.
    // ---------------------------------------------------------

    final bool valid =
        _formKey.currentState
            ?.validate() ??
            false;

    // ---------------------------------------------------------
    // Validate expiry separately.
    // ---------------------------------------------------------

    final String? expiryError =
    _validateExpiryDate();

    // ---------------------------------------------------------
    // Image required only when creating.
    // ---------------------------------------------------------

    final bool imageRequired =
        !_isEditing &&
            _selectedImage == null;

    if (!valid ||
        expiryError != null ||
        imageRequired) {
      setState(() {});

      if (!valid) {
        return;
      }

      if (expiryError != null) {
        _showLocalError(
          expiryError,
        );
        return;
      }

      if (imageRequired) {
        _showLocalError(
          'Please select a voucher image.',
        );
        return;
      }
    }

    // ---------------------------------------------------------
    // Parse numbers only after validation.
    // ---------------------------------------------------------

    final int discount =
    int.parse(
      _discountController.text.trim(),
    );

    final int points =
    int.parse(
      _pointsController.text.trim(),
    );

    final String code =
    _codeController.text
        .trim()
        .toUpperCase();

    final VoucherFormResult result =
    VoucherFormResult(
      businessName:
      _businessController.text
          .trim(),
      title:
      _titleController.text
          .trim(),
      description:
      _descriptionController.text
          .trim(),
      category:
      _selectedCategory,
      discountPercent:
      discount,
      pointsRequired:
      points,
      code:
      code,
      expiryDate:
      _selectedExpiryDate!,
      isActive:
      _isActive,
      selectedImage:
      _selectedImage,
    );

    Navigator.of(context).pop(
      result,
    );
  }

  // =========================================================
  // LOCAL ERROR
  // =========================================================

  void _showLocalError(
      String message,
      ) {
    if (!mounted) return;

    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        scheme.error,
        behavior:
        SnackBarBehavior.floating,
        duration:
        const Duration(
          seconds: 5,
        ),
      ),
    );
  }

  // =========================================================
  // DATE FORMAT
  // =========================================================

  String _formatDate(
      DateTime date,
      ) {
    final String day =
    date.day
        .toString()
        .padLeft(2, '0');

    final String month =
    date.month
        .toString()
        .padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    final bool busy =
        _isPickingImage ||
            _isPickingDate;

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            _isEditing
                ? Icons.edit_outlined
                : Icons
                .local_offer_outlined,
            color: scheme.primary,
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Text(
              _isEditing
                  ? 'Edit Voucher'
                  : 'Add Voucher',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        height: 650,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            keyboardDismissBehavior:
            ScrollViewKeyboardDismissBehavior
                .onDrag,
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                // =================================================
                // IMAGE
                // =================================================

                Text(
                  'Voucher Image',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                GestureDetector(
                  onTap: busy
                      ? null
                      : _chooseImage,
                  child: Container(
                    width:
                    double.infinity,
                    height: 180,
                    decoration:
                    BoxDecoration(
                      borderRadius:
                      BorderRadius
                          .circular(
                        12,
                      ),
                      border:
                      Border.all(
                        color: scheme
                            .outlineVariant,
                      ),
                      color: scheme
                          .surfaceContainerHighest,
                    ),
                    clipBehavior:
                    Clip.antiAlias,
                    child:
                    _buildImagePreview(),
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                // =================================================
                // BUSINESS NAME
                // =================================================

                TextFormField(
                  controller:
                  _businessController,
                  enabled: !busy,
                  maxLength: 100,
                  textInputAction:
                  TextInputAction.next,
                  validator:
                  _validateBusinessName,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Business Name *',
                    hintText:
                    'e.g. Penang Heritage Cafe',
                    prefixIcon:
                    Icon(
                      Icons
                          .store_outlined,
                    ),
                    border:
                    OutlineInputBorder(),
                    counterText: '',
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // TITLE
                // =================================================

                TextFormField(
                  controller:
                  _titleController,
                  enabled: !busy,
                  maxLength: 120,
                  textInputAction:
                  TextInputAction.next,
                  validator:
                  _validateTitle,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Voucher Title *',
                    hintText:
                    'e.g. 20% Off Local Food',
                    prefixIcon:
                    Icon(
                      Icons
                          .local_offer_outlined,
                    ),
                    border:
                    OutlineInputBorder(),
                    counterText: '',
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // CATEGORY
                // =================================================

                DropdownButtonFormField<
                    String>(
                  initialValue:
                  _selectedCategory,
                  isExpanded:
                  true,
                  validator:
                  _validateCategory,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Category *',
                    prefixIcon:
                    Icon(
                      Icons
                          .category_outlined,
                    ),
                    border:
                    OutlineInputBorder(),
                  ),
                  items: widget.categories
                      .map(
                        (
                        category,
                        ) {
                      return DropdownMenuItem<
                          String>(
                        value:
                        category,
                        child: Text(
                          category,
                          overflow:
                          TextOverflow
                              .ellipsis,
                        ),
                      );
                    },
                  )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (
                      value,
                      ) {
                    if (value ==
                        null) {
                      return;
                    }

                    setState(() {
                      _selectedCategory =
                          value;
                    });
                  },
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // DESCRIPTION
                // =================================================

                TextFormField(
                  controller:
                  _descriptionController,
                  enabled: !busy,
                  maxLength: 500,
                  minLines: 3,
                  maxLines: 5,
                  textInputAction:
                  TextInputAction
                      .newline,
                  validator:
                  _validateDescription,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Description *',
                    hintText:
                    'Describe the voucher offer and terms.',
                    alignLabelWithHint:
                    true,
                    prefixIcon:
                    Icon(
                      Icons
                          .description_outlined,
                    ),
                    border:
                    OutlineInputBorder(),
                    counterText: '',
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // DISCOUNT + XP
                // =================================================

                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Expanded(
                      child:
                      TextFormField(
                        controller:
                        _discountController,
                        enabled: !busy,
                        keyboardType:
                        TextInputType
                            .number,
                        inputFormatters: [
                          FilteringTextInputFormatter
                              .digitsOnly,
                        ],
                        validator:
                        _validateDiscount,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Discount % *',
                          hintText:
                          '0 - 100',
                          prefixIcon:
                          Icon(
                            Icons
                                .percent,
                          ),
                          border:
                          OutlineInputBorder(),
                        ),
                      ),
                    ),

                    const SizedBox(
                      width: 12,
                    ),

                    Expanded(
                      child:
                      TextFormField(
                        controller:
                        _pointsController,
                        enabled: !busy,
                        keyboardType:
                        TextInputType
                            .number,
                        inputFormatters: [
                          FilteringTextInputFormatter
                              .digitsOnly,
                        ],
                        validator:
                        _validatePoints,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'XP Required *',
                          hintText:
                          'Minimum 1',
                          prefixIcon:
                          Icon(
                            Icons
                                .bolt_outlined,
                          ),
                          border:
                          OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // REDEEM CODE
                // =================================================

                TextFormField(
                  controller:
                  _codeController,
                  enabled: !busy,
                  maxLength: 30,
                  textCapitalization:
                  TextCapitalization
                      .characters,
                  inputFormatters: [
                    FilteringTextInputFormatter
                        .allow(
                      RegExp(
                        r'[a-zA-Z0-9_-]',
                      ),
                    ),
                    UpperCaseTextFormatter(),
                  ],
                  validator:
                  _validateCode,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Redeem Code *',
                    hintText:
                    'e.g. PENANG20',
                    prefixIcon:
                    Icon(
                      Icons
                          .confirmation_number_outlined,
                    ),
                    border:
                    OutlineInputBorder(),
                    counterText: '',
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // =================================================
                // EXPIRY DATE
                // =================================================

                InkWell(
                  onTap: busy
                      ? null
                      : _chooseExpiryDate,
                  borderRadius:
                  BorderRadius
                      .circular(4),
                  child:
                  InputDecorator(
                    decoration:
                    InputDecoration(
                      labelText:
                      'Expiry Date *',
                      prefixIcon:
                      const Icon(
                        Icons
                            .calendar_today_outlined,
                      ),
                      errorText:
                      _validateExpiryDate(),
                      border:
                      const OutlineInputBorder(),
                    ),
                    child: Text(
                      _selectedExpiryDate ==
                          null
                          ? 'Select expiry date'
                          : _formatDate(
                        _selectedExpiryDate!,
                      ),
                      style:
                      TextStyle(
                        color:
                        _selectedExpiryDate ==
                            null
                            ? scheme
                            .onSurfaceVariant
                            : scheme
                            .onSurface,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                // =================================================
                // ACTIVE
                // =================================================

                SwitchListTile(
                  contentPadding:
                  EdgeInsets.zero,
                  title:
                  const Text(
                    'Active Voucher',
                  ),
                  subtitle:
                  const Text(
                    'Users can redeem this voucher',
                  ),
                  value:
                  _isActive,
                  onChanged: busy
                      ? null
                      : (
                      value,
                      ) {
                    setState(() {
                      _isActive =
                          value;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy
              ? null
              : () {
            Navigator.of(
              context,
            ).pop();
          },
          child:
          const Text(
            'Cancel',
          ),
        ),
        FilledButton.icon(
          onPressed: busy
              ? null
              : _submit,
          icon: busy
              ? const SizedBox(
            width: 18,
            height: 18,
            child:
            CircularProgressIndicator(
              strokeWidth: 2,
            ),
          )
              : Icon(
            _isEditing
                ? Icons
                .save_outlined
                : Icons.add,
          ),
          label: Text(
            busy
                ? 'Loading...'
                : _isEditing
                ? 'Save Changes'
                : 'Create Voucher',
          ),
        ),
      ],
    );
  }

  // =========================================================
  // IMAGE PREVIEW
  // =========================================================

  Widget _buildImagePreview() {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    // ---------------------------------------------------------
    // New selected image
    // ---------------------------------------------------------

    if (_selectedImageBytes !=
        null &&
        _selectedImageBytes!
            .isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            _selectedImageBytes!,
            fit: BoxFit.cover,
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.black54,
                borderRadius:
                BorderRadius
                    .circular(
                  20,
                ),
              ),
              child:
              const Text(
                'New image',
                style:
                TextStyle(
                  color:
                  Colors.white,
                  fontSize: 11,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      );
    }

    // ---------------------------------------------------------
    // Existing image
    // ---------------------------------------------------------

    final String? existingImage =
        _existingImage;

    if (existingImage != null) {
      final String imageUrl =
      StorageHelper.getVoucherUrl(
        existingImage,
      );

      if (imageUrl.isNotEmpty) {
        return Image.network(
          imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            return _buildEmptyImage(
              broken: true,
            );
          },
          loadingBuilder: (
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
              CircularProgressIndicator(),
            );
          },
        );
      }
    }

    // ---------------------------------------------------------
    // Empty image
    // ---------------------------------------------------------

    return _buildEmptyImage();
  }

  // =========================================================
  // EMPTY IMAGE
  // =========================================================

  Widget _buildEmptyImage({
    bool broken = false,
  }) {
    final ColorScheme scheme =
        Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            broken
                ? Icons
                .broken_image_outlined
                : Icons
                .add_photo_alternate_outlined,
            size: 50,
            color:
            scheme.onSurfaceVariant,
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            broken
                ? 'Unable to load image'
                : 'Tap to select image',
            style: TextStyle(
              color:
              scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// UPPERCASE TEXT FORMATTER
// ============================================================================

class UpperCaseTextFormatter
    extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue,
      TextEditingValue newValue,
      ) {
    final String upperText =
    newValue.text.toUpperCase();

    return TextEditingValue(
      text: upperText,
      selection:
      newValue.selection,
      composing:
      newValue.composing,
    );
  }
}