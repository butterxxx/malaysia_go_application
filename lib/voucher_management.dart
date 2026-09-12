import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'database/database_link.dart';
import 'storage_helper.dart';

class ManageVouchersScreen extends StatefulWidget {
  const ManageVouchersScreen({super.key});

  @override
  State<ManageVouchersScreen> createState() =>
      _ManageVouchersScreenState();
}

class _ManageVouchersScreenState
    extends State<ManageVouchersScreen> {
  bool _isLoading = true;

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
        'Failed to load vouchers.\n\n$e',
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
          voucher['category']?.toString() ?? '';

      return category == _selectedCategory;
    }).toList();
  }

  // =========================================================
  // PICK IMAGE
  // =========================================================

  Future<XFile?> _pickVoucherImage() async {
    try {
      final ImagePicker picker = ImagePicker();

      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      return image;
    } catch (e) {
      debugPrint('IMAGE PICKER ERROR: $e');

      if (mounted) {
        _showError(
          'Unable to select image.\n\n$e',
        );
      }

      return null;
    }
  }

  // =========================================================
  // DELETE STORAGE IMAGE
  // =========================================================

  Future<void> _deleteVoucherStorageImage(
      String? imagePath,
      ) async {
    if (imagePath == null) return;

    final String path = imagePath.trim();

    if (path.isEmpty) return;

    String storagePath = path;

    if (storagePath.startsWith('http://') ||
        storagePath.startsWith('https://')) {
      final Uri? uri = Uri.tryParse(storagePath);

      if (uri != null) {
        const String marker = '/Vouchers/';

        final int index =
        uri.path.indexOf(marker);

        if (index != -1) {
          storagePath =
              uri.path.substring(
                index + marker.length,
              );
        }
      }
    }

    try {
      debugPrint(
        'Deleting Voucher Storage image: $storagePath',
      );

      await DatabaseLink.client.storage
          .from(StorageHelper.vouchersBucket)
          .remove([storagePath]);

      debugPrint(
        'Voucher Storage image deleted.',
      );
    } catch (e) {
      debugPrint(
        'Voucher Storage delete error: $e',
      );
    }
  }

  // =========================================================
  // ADD / EDIT VOUCHER
  // =========================================================

  Future<void> _showVoucherDialog({
    Map<String, dynamic>? voucher,
  }) async {
    final bool isEditing = voucher != null;

    final TextEditingController businessController =
    TextEditingController(
      text:
      voucher?['business_name']?.toString() ?? '',
    );

    final TextEditingController titleController =
    TextEditingController(
      text:
      voucher?['title']?.toString() ?? '',
    );

    final TextEditingController descriptionController =
    TextEditingController(
      text:
      voucher?['description']?.toString() ?? '',
    );

    final TextEditingController discountController =
    TextEditingController(
      text:
      voucher?['discount_percent']?.toString() ??
          '0',
    );

    final TextEditingController pointsController =
    TextEditingController(
      text:
      voucher?['points_required']?.toString() ??
          '300',
    );

    final TextEditingController codeController =
    TextEditingController(
      text:
      voucher?['code']?.toString() ?? '',
    );

    DateTime? selectedExpiryDate;

    final String? existingExpiry =
    voucher?['expiry_date']?.toString();

    if (existingExpiry != null &&
        existingExpiry.isNotEmpty) {
      selectedExpiryDate =
          DateTime.tryParse(existingExpiry);
    }

    bool isActive =
    voucher?['is_active'] == null
        ? true
        : voucher!['is_active'] == true;

    String selectedCategory =
        voucher?['category']?.toString() ??
            'Food & Dining';

    if (!_formCategories.contains(
      selectedCategory,
    )) {
      selectedCategory = 'Food & Dining';
    }

    String? existingImage =
    voucher?['image_url']?.toString();

    XFile? selectedImage;

    bool isSaving = false;

    await showDialog(
      context: context,
      barrierDismissible: !isSaving,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
            Future<void> chooseImage() async {
              final XFile? image =
              await _pickVoucherImage();

              if (image != null) {
                setDialogState(() {
                  selectedImage = image;
                });
              }
            }

            Future<void> chooseExpiryDate() async {
              final DateTime now =
              DateTime.now();

              final DateTime initialDate =
                  selectedExpiryDate ?? now;

              final DateTime? picked =
              await showDatePicker(
                context: context,
                initialDate:
                initialDate.isBefore(now)
                    ? now
                    : initialDate,
                firstDate: now,
                lastDate: DateTime(
                  now.year + 10,
                ),
              );

              if (picked != null) {
                setDialogState(() {
                  selectedExpiryDate =
                      picked;
                });
              }
            }

            return AlertDialog(
              title: Text(
                isEditing
                    ? 'Edit Voucher'
                    : 'Add Voucher',
              ),
              content: SizedBox(
                width: 500,
                height: 600,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [

                      // =================================================
                      // IMAGE
                      // =================================================

                      GestureDetector(
                        onTap:
                        isSaving
                            ? null
                            : chooseImage,
                        child: Container(
                          width:
                          double.infinity,
                          height: 160,
                          decoration:
                          BoxDecoration(
                            borderRadius:
                            BorderRadius.circular(
                              12,
                            ),
                            border:
                            Border.all(
                              color:
                              Colors.grey.shade300,
                            ),
                            color:
                            Colors.grey.shade100,
                          ),
                          clipBehavior:
                          Clip.antiAlias,
                          child:
                          selectedImage !=
                              null
                              ? FutureBuilder<
                              Uint8List>(
                            future:
                            selectedImage!
                                .readAsBytes(),
                            builder:
                                (
                                context,
                                snapshot,
                                ) {
                              if (snapshot
                                  .connectionState ==
                                  ConnectionState
                                      .waiting) {
                                return const Center(
                                  child:
                                  CircularProgressIndicator(),
                                );
                              }

                              if (snapshot
                                  .hasError ||
                                  !snapshot
                                      .hasData ||
                                  snapshot
                                      .data!
                                      .isEmpty) {
                                return const Center(
                                  child:
                                  Icon(
                                    Icons
                                        .broken_image,
                                    size:
                                    50,
                                  ),
                                );
                              }

                              return Image.memory(
                                snapshot
                                    .data!,
                                fit:
                                BoxFit.cover,
                              );
                            },
                          )
                              : existingImage !=
                              null &&
                              existingImage!
                                  .trim()
                                  .isNotEmpty
                              ? Image.network(
                            StorageHelper
                                .getVoucherUrl(
                              existingImage!,
                            ),
                            fit:
                            BoxFit.cover,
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
                                      .broken_image,
                                  size:
                                  50,
                                ),
                              );
                            },
                          )
                              : const Center(
                            child:
                            Icon(
                              Icons
                                  .add_photo_alternate,
                              size:
                              50,
                              color:
                              Colors.grey,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      // =================================================
                      // BUSINESS
                      // =================================================

                      TextField(
                        controller:
                        businessController,
                        enabled:
                        !isSaving,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Business Name',
                          border:
                          OutlineInputBorder(),
                          prefixIcon:
                          Icon(
                            Icons.store,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // TITLE
                      // =================================================

                      TextField(
                        controller:
                        titleController,
                        enabled:
                        !isSaving,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Voucher Title',
                          border:
                          OutlineInputBorder(),
                          prefixIcon:
                          Icon(
                            Icons.local_offer,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // CATEGORY
                      // =================================================

                      DropdownButtonFormField<String>(
                        value: selectedCategory,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                        ),
                        items: _categories
                            .where((c) => c != 'All')
                            .map(
                              (category) => DropdownMenuItem<String>(
                            value: category,
                            child: Text(
                              category,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;

                          setState(() {
                            selectedCategory = value;
                          });
                        },
                      ),
                      // =================================================
                      // DESCRIPTION
                      // =================================================

                      TextField(
                        controller:
                        descriptionController,
                        enabled:
                        !isSaving,
                        maxLines:
                        3,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Description',
                          border:
                          OutlineInputBorder(),
                          prefixIcon:
                          Icon(
                            Icons.description,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // DISCOUNT + XP
                      // =================================================

                      Row(
                        children: [
                          Expanded(
                            child:
                            TextField(
                              controller:
                              discountController,
                              enabled:
                              !isSaving,
                              keyboardType:
                              TextInputType
                                  .number,
                              decoration:
                              const InputDecoration(
                                labelText:
                                'Discount',
                                suffixText:
                                '%',
                                border:
                                OutlineInputBorder(),
                                prefixIcon:
                                Icon(
                                  Icons.percent,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(
                            width: 12,
                          ),

                          Expanded(
                            child:
                            TextField(
                              controller:
                              pointsController,
                              enabled:
                              !isSaving,
                              keyboardType:
                              TextInputType
                                  .number,
                              decoration:
                              const InputDecoration(
                                labelText:
                                'XP Required',
                                suffixText:
                                'XP',
                                border:
                                OutlineInputBorder(),
                                prefixIcon:
                                Icon(
                                  Icons.bolt,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // CODE
                      // =================================================

                      TextField(
                        controller:
                        codeController,
                        enabled:
                        !isSaving,
                        textCapitalization:
                        TextCapitalization
                            .characters,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Redeem Code',
                          border:
                          OutlineInputBorder(),
                          prefixIcon:
                          Icon(
                            Icons.password,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // EXPIRY
                      // =================================================

                      InkWell(
                        onTap:
                        isSaving
                            ? null
                            : chooseExpiryDate,
                        child:
                        InputDecorator(
                          decoration:
                          const InputDecoration(
                            labelText:
                            'Expiry Date',
                            border:
                            OutlineInputBorder(),
                            prefixIcon:
                            Icon(
                              Icons
                                  .calendar_today,
                            ),
                          ),
                          child:
                          Text(
                            selectedExpiryDate ==
                                null
                                ? 'No expiry date'
                                : _formatDate(
                              selectedExpiryDate!,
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
                        isActive,
                        onChanged:
                        isSaving
                            ? null
                            : (
                            value,
                            ) {
                          setDialogState(() {
                            isActive =
                                value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                  isSaving
                      ? null
                      : () {
                    Navigator.of(
                      dialogContext,
                    ).pop();
                  },
                  child:
                  const Text(
                    'Cancel',
                  ),
                ),
                ElevatedButton.icon(
                  onPressed:
                  isSaving
                      ? null
                      : () async {
                    final String
                    businessName =
                    businessController
                        .text
                        .trim();

                    final String
                    title =
                    titleController
                        .text
                        .trim();

                    final String
                    description =
                    descriptionController
                        .text
                        .trim();

                    final String
                    discountText =
                    discountController
                        .text
                        .trim();

                    final String
                    pointsText =
                    pointsController
                        .text
                        .trim();

                    final String
                    code =
                    codeController
                        .text
                        .trim()
                        .toUpperCase();

                    // =================================================
                    // VALIDATION
                    // =================================================

                    if (businessName
                        .isEmpty) {
                      _showError(
                        'Please enter the business name.',
                      );
                      return;
                    }

                    if (title.isEmpty) {
                      _showError(
                        'Please enter the voucher title.',
                      );
                      return;
                    }

                    if (code.isEmpty) {
                      _showError(
                        'Please enter a redeem code.',
                      );
                      return;
                    }

                    final int?
                    discount =
                    int.tryParse(
                      discountText,
                    );

                    if (discount ==
                        null ||
                        discount <
                            0 ||
                        discount >
                            100) {
                      _showError(
                        'Discount must be between 0 and 100.',
                      );
                      return;
                    }

                    final int?
                    pointsRequired =
                    int.tryParse(
                      pointsText,
                    );

                    if (pointsRequired ==
                        null ||
                        pointsRequired <
                            1) {
                      _showError(
                        'XP Required must be at least 1.',
                      );
                      return;
                    }

                    if (!isEditing &&
                        selectedImage ==
                            null) {
                      _showError(
                        'Please select a voucher image.',
                      );
                      return;
                    }

                    setDialogState(() {
                      isSaving =
                      true;
                    });

                    String?
                    newImagePath;

                    try {
                      // =================================================
                      // UPLOAD IMAGE
                      // =================================================

                      if (selectedImage !=
                          null) {
                        newImagePath =
                        await StorageHelper
                            .uploadVoucherImage(
                          selectedImage!,
                        );

                        if (newImagePath ==
                            null) {
                          throw Exception(
                            'Voucher image upload failed.',
                          );
                        }
                      }

                      // =================================================
                      // DATABASE DATA
                      // =================================================

                      final Map<
                          String,
                          dynamic>
                      voucherData = {
                        'business_name':
                        businessName,
                        'title':
                        title,
                        'description':
                        description
                            .isEmpty
                            ? null
                            : description,
                        'category':
                        selectedCategory,
                        'discount_percent':
                        discount,
                        'points_required':
                        pointsRequired,
                        'code':
                        code,
                        'expiry_date':
                        selectedExpiryDate ==
                            null
                            ? null
                            : _dateToString(
                          selectedExpiryDate!,
                        ),
                        'is_active':
                        isActive,
                      };

                      if (newImagePath !=
                          null) {
                        voucherData[
                        'image_url'] =
                            newImagePath;
                      }

                      // =================================================
                      // CREATE
                      // =================================================

                      if (!isEditing) {
                        await DatabaseLink
                            .client
                            .from(
                          'vouchers',
                        )
                            .insert(
                          voucherData,
                        );

                        if (!mounted) {
                          return;
                        }

                        Navigator.of(
                          dialogContext,
                        ).pop();

                        _showSuccess(
                          'Voucher created successfully.',
                        );
                      }

                      // =================================================
                      // UPDATE
                      // =================================================

                      else {
                        final String
                        id =
                        voucher![
                        'id']
                            .toString();

                        await DatabaseLink
                            .client
                            .from(
                          'vouchers',
                        )
                            .update(
                          voucherData,
                        )
                            .eq(
                          'id',
                          id,
                        );

                        if (newImagePath !=
                            null &&
                            existingImage !=
                                null &&
                            existingImage!
                                .trim()
                                .isNotEmpty) {
                          await _deleteVoucherStorageImage(
                            existingImage,
                          );
                        }

                        if (!mounted) {
                          return;
                        }

                        Navigator.of(
                          dialogContext,
                        ).pop();

                        _showSuccess(
                          'Voucher updated successfully.',
                        );
                      }

                      await _loadVouchers();
                    } catch (e) {
                      debugPrint(
                        'SAVE VOUCHER ERROR: $e',
                      );

                      if (newImagePath !=
                          null) {
                        await _deleteVoucherStorageImage(
                          newImagePath,
                        );
                      }

                      if (!mounted) {
                        return;
                      }

                      setDialogState(() {
                        isSaving =
                        false;
                      });

                      _showError(
                        'Failed to save voucher.\n\n$e',
                      );
                    }
                  },
                  icon:
                  isSaving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : Icon(
                    isEditing
                        ? Icons.save
                        : Icons.add,
                  ),
                  label:
                  Text(
                    isSaving
                        ? 'Saving...'
                        : isEditing
                        ? 'Save Changes'
                        : 'Create Voucher',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    businessController.dispose();
    titleController.dispose();
    descriptionController.dispose();
    discountController.dispose();
    pointsController.dispose();
    codeController.dispose();
  }

  // =========================================================
  // DELETE
  // =========================================================

  Future<void> _deleteVoucher(
      Map<String, dynamic> voucher,
      ) async {
    final String title =
        voucher['title']?.toString() ??
            'this voucher';

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title:
          const Text(
            'Delete Voucher?',
          ),
          content:
          Text(
            'Are you sure you want to delete "$title"?\n\n'
                'The voucher image will also be removed from Storage.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child:
              const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                Colors.red,
                foregroundColor:
                Colors.white,
              ),
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child:
              const Text(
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
      final String id =
      voucher['id'].toString();

      final String? imagePath =
      voucher['image_url']?.toString();

      await DatabaseLink.client
          .from('vouchers')
          .delete()
          .eq('id', id);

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

      await _loadVouchers();
    } catch (e) {
      debugPrint(
        'DELETE VOUCHER ERROR: $e',
      );

      if (!mounted) return;

      _showError(
        'Failed to delete voucher.\n\n$e',
      );
    }
  }

  // =========================================================
  // DATE
  // =========================================================

  String _formatDate(
      DateTime date,
      ) {
    final String day =
    date.day.toString().padLeft(
      2,
      '0',
    );

    final String month =
    date.month.toString().padLeft(
      2,
      '0',
    );

    return '$day/$month/${date.year}';
  }

  String _dateToString(
      DateTime date,
      ) {
    final String month =
    date.month.toString().padLeft(
      2,
      '0',
    );

    final String day =
    date.day.toString().padLeft(
      2,
      '0',
    );

    return '${date.year}-$month-$day';
  }

  // =========================================================
  // SUCCESS
  // =========================================================

  void _showSuccess(
      String message,
      ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content:
        Text(message),
        backgroundColor:
        Colors.green,
      ),
    );
  }

  // =========================================================
  // ERROR
  // =========================================================

  void _showError(
      String message,
      ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content:
        Text(message),
        backgroundColor:
        Colors.red,
        duration:
        const Duration(
          seconds: 5,
        ),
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
    final List<Map<String, dynamic>>
    filteredVouchers =
        _filteredVouchers;

    return Scaffold(
      // =====================================================
      // ADD BUTTON
      // =====================================================

      floatingActionButton:
      FloatingActionButton.extended(
        onPressed:
        _isLoading
            ? null
            : () {
          _showVoucherDialog();
        },
        icon:
        const Icon(
          Icons.add,
        ),
        label:
        const Text(
          'Add Voucher',
        ),
      ),

      // =====================================================
      // BODY
      // =====================================================

      body:
      _isLoading
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : Column(
        children: [

          // =================================================
          // CATEGORY FILTER
          // =================================================

          Container(
            width:
            double.infinity,
            padding:
            const EdgeInsets
                .symmetric(
              vertical: 10,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black
                      .withOpacity(
                    0.05,
                  ),
                  blurRadius:
                  4,
                  offset:
                  const Offset(
                    0,
                    2,
                  ),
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
              child:
              Row(
                children:
                _categories
                    .map(
                      (
                      category,
                      ) {
                    final bool
                    selected =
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
                            (
                            value,
                            ) {
                          if (value) {
                            setState(() {
                              _selectedCategory =
                                  category;
                            });
                          }
                        },
                      ),
                    );
                  },
                ).toList(),
              ),
            ),
          ),

          // =================================================
          // VOUCHER COUNT
          // =================================================

          Padding(
            padding:
            const EdgeInsets
                .fromLTRB(
              16,
              12,
              16,
              4,
            ),
            child:
            Row(
              children: [
                Expanded(
                  child:
                  Text(
                    _selectedCategory ==
                        'All'
                        ? 'All Vouchers'
                        : _selectedCategory,
                    maxLines:
                    1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      fontSize:
                      18,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 8,
                ),
                Text(
                  '${filteredVouchers.length}',
                  style:
                  TextStyle(
                    color:
                    Colors.grey.shade600,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          // =================================================
          // VOUCHERS
          // =================================================

          Expanded(
            child:
            filteredVouchers.isEmpty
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

                  // =================================================
                  // FIXED CARD HEIGHT
                  // =================================================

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
  // FILTER EMPTY STATE
  // =========================================================

  Widget _buildFilteredEmptyState() {
    return RefreshIndicator(
      onRefresh:
      _loadVouchers,
      child:
      ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(
            height: 120,
          ),
          const Icon(
            Icons
                .local_offer_outlined,
            size: 70,
            color: Colors.grey,
          ),
          const SizedBox(
            height: 16,
          ),
          Center(
            child:
            Text(
              'No vouchers in this category',
              style:
              const TextStyle(
                fontSize: 18,
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(
            height: 8,
          ),
          Center(
            child:
            Text(
              'Try another category.',
              style:
              TextStyle(
                color:
                Colors.grey.shade600,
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
    final String title =
        voucher['title']?.toString() ??
            'Untitled Voucher';

    final String business =
        voucher['business_name']
            ?.toString() ??
            '';

    final String description =
        voucher['description']
            ?.toString() ??
            '';

    final String category =
        voucher['category']?.toString() ??
            '';

    final int discount =
        int.tryParse(
          voucher['discount_percent']
              ?.toString() ??
              '0',
        ) ??
            0;

    final int pointsRequired =
        int.tryParse(
          voucher['points_required']
              ?.toString() ??
              '300',
        ) ??
            300;

    final String code =
        voucher['code']?.toString() ??
            '';

    final String? imagePath =
    voucher['image_url']
        ?.toString();

    final String imageUrl =
    imagePath == null ||
        imagePath.trim().isEmpty
        ? ''
        : StorageHelper
        .getVoucherUrl(
      imagePath,
    );

    debugPrint(
      'Voucher Storage URL: $imageUrl',
    );

    final bool isActive =
        voucher['is_active'] == true;

    final String expiry =
        voucher['expiry_date']
            ?.toString() ??
            '';

    bool isExpired = false;

    if (expiry.isNotEmpty) {
      final DateTime? expiryDate =
      DateTime.tryParse(
        expiry,
      );

      if (expiryDate != null) {
        final DateTime today =
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
        );

        isExpired =
            expiryDate.isBefore(
              today,
            );
      }
    }

    return Card(
      clipBehavior:
      Clip.antiAlias,
      elevation:
      3,
      margin:
      EdgeInsets.zero,
      child:
      Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [

          // =================================================
          // IMAGE
          // =================================================

          SizedBox(
            height: 190,
            width:
            double.infinity,
            child:
            Stack(
              fit:
              StackFit.expand,
              children: [

                // IMAGE

                imageUrl.isEmpty
                    ? Container(
                  color:
                  Colors.grey.shade200,
                  child:
                  const Center(
                    child:
                    Icon(
                      Icons.local_offer,
                      size:
                      55,
                      color:
                      Colors.grey,
                    ),
                  ),
                )
                    : Image.network(
                  imageUrl,
                  fit:
                  BoxFit.cover,
                  errorBuilder:
                      (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return Container(
                      color:
                      Colors.grey.shade200,
                      child:
                      const Center(
                        child:
                        Icon(
                          Icons.broken_image,
                          size:
                          45,
                        ),
                      ),
                    );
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
                      CircularProgressIndicator(),
                    );
                  },
                ),

                // =================================================
                // DISCOUNT
                // =================================================

                Positioned(
                  top:
                  8,
                  left:
                  8,
                  child:
                  Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal:
                      9,
                      vertical:
                      5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      Colors.red,
                      borderRadius:
                      BorderRadius.circular(
                        20,
                      ),
                    ),
                    child:
                    Text(
                      '$discount% OFF',
                      style:
                      const TextStyle(
                        color:
                        Colors.white,
                        fontWeight:
                        FontWeight.bold,
                        fontSize:
                        12,
                      ),
                    ),
                  ),
                ),

                // =================================================
                // STATUS
                // =================================================

                Positioned(
                  top:
                  8,
                  right:
                  8,
                  child:
                  Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal:
                      8,
                      vertical:
                      5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      isActive &&
                          !isExpired
                          ? Colors.green
                          : Colors.grey,
                      borderRadius:
                      BorderRadius.circular(
                        20,
                      ),
                    ),
                    child:
                    Text(
                      isExpired
                          ? 'EXPIRED'
                          : isActive
                          ? 'ACTIVE'
                          : 'INACTIVE',
                      style:
                      const TextStyle(
                        color:
                        Colors.white,
                        fontWeight:
                        FontWeight.bold,
                        fontSize:
                        10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // =================================================
          // INFORMATION
          // =================================================

          Expanded(
            child:
            Padding(
              padding:
              const EdgeInsets.all(
                10,
              ),
              child:
              Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  // BUSINESS

                  Text(
                    business,
                    maxLines:
                    1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    TextStyle(
                      fontSize:
                      11,
                      color:
                      Colors.grey.shade600,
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
                      maxLines:
                      1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      TextStyle(
                        fontSize:
                        10,
                        color:
                        Colors.grey.shade500,
                      ),
                    ),

                  const SizedBox(
                    height: 4,
                  ),

                  // TITLE

                  Text(
                    title,
                    maxLines:
                    2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      fontSize:
                      14,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),

                  // DESCRIPTION

                  if (description.isNotEmpty)
                    Padding(
                      padding:
                      const EdgeInsets
                          .only(
                        top:
                        3,
                      ),
                      child:
                      Text(
                        description,
                        maxLines:
                        2,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        TextStyle(
                          fontSize:
                          10,
                          color:
                          Colors.grey.shade600,
                        ),
                      ),
                    ),

                  const SizedBox(
                    height: 5,
                  ),

                  // XP

                  Row(
                    children: [
                      const Icon(
                        Icons.bolt,
                        size:
                        15,
                        color:
                        Colors.orange,
                      ),
                      const SizedBox(
                        width:
                        3,
                      ),
                      Text(
                        '$pointsRequired XP',
                        style:
                        const TextStyle(
                          fontSize:
                          11,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                      const SizedBox(
                        width:
                        3,
                      ),
                      Flexible(
                        child:
                        Text(
                          'to redeem',
                          maxLines:
                          1,
                          overflow:
                          TextOverflow.ellipsis,
                          style:
                          TextStyle(
                            fontSize:
                            9,
                            color:
                            Colors.grey.shade600,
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
                    width:
                    double.infinity,
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal:
                      7,
                      vertical:
                      5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      Colors.grey.shade100,
                      borderRadius:
                      BorderRadius.circular(
                        6,
                      ),
                    ),
                    child:
                    Row(
                      children: [
                        const Icon(
                          Icons
                              .confirmation_number_outlined,
                          size:
                          14,
                        ),
                        const SizedBox(
                          width:
                          4,
                        ),
                        Expanded(
                          child:
                          Text(
                            code,
                            maxLines:
                            1,
                            overflow:
                            TextOverflow.ellipsis,
                            style:
                            const TextStyle(
                              fontSize:
                              10,
                              fontWeight:
                              FontWeight.bold,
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
                        top:
                        4,
                      ),
                      child:
                      Row(
                        children: [
                          const Icon(
                            Icons
                                .calendar_today,
                            size:
                            11,
                          ),
                          const SizedBox(
                            width:
                            4,
                          ),
                          Expanded(
                            child:
                            Text(
                              _displayDatabaseDate(
                                expiry,
                              ),
                              maxLines:
                              1,
                              overflow:
                              TextOverflow.ellipsis,
                              style:
                              TextStyle(
                                fontSize:
                                9,
                                color:
                                isExpired
                                    ? Colors.red
                                    : Colors.grey.shade600,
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
                        VisualDensity.compact,
                        padding:
                        EdgeInsets.zero,
                        constraints:
                        const BoxConstraints(
                          minWidth:
                          32,
                          minHeight:
                          32,
                        ),
                        onPressed: () {
                          _showVoucherDialog(
                            voucher:
                            voucher,
                          );
                        },
                        icon:
                        const Icon(
                          Icons.edit,
                          size:
                          18,
                        ),
                      ),

                      // DELETE

                      IconButton(
                        tooltip:
                        'Delete',
                        visualDensity:
                        VisualDensity.compact,
                        padding:
                        EdgeInsets.zero,
                        constraints:
                        const BoxConstraints(
                          minWidth:
                          32,
                          minHeight:
                          32,
                        ),
                        onPressed: () {
                          _deleteVoucher(
                            voucher,
                          );
                        },
                        icon:
                        const Icon(
                          Icons.delete,
                          size:
                          18,
                          color:
                          Colors.red,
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

  // =========================================================
  // DISPLAY DATE
  // =========================================================

  String _displayDatabaseDate(
      String date,
      ) {
    final DateTime? parsed =
    DateTime.tryParse(
      date,
    );

    if (parsed == null) {
      return date;
    }

    return _formatDate(
      parsed,
    );
  }
}