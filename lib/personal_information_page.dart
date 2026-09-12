import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class PersonalInformationPage extends StatefulWidget {
  const PersonalInformationPage({
    super.key,
  });

  @override
  State<PersonalInformationPage> createState() =>
      _PersonalInformationPageState();
}

class _PersonalInformationPageState
    extends State<PersonalInformationPage> {
  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color yellow =
  Color(0xFFFFB51B);

  static const Color softBlue =
  Color(0xFFF3F8FF);

  static const Color greyText =
  Color(0xFF7A8499);

  // =========================================================
  // SUPABASE STORAGE
  // =========================================================

  static const String avatarBucket = 'avatars';

  // =========================================================
  // CONTROLLERS
  // =========================================================

  final TextEditingController _nameController =
  TextEditingController();

  final ImagePicker _imagePicker =
  ImagePicker();

  // =========================================================
  // STATE
  // =========================================================

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingAvatar = false;

  String _email = '';
  String _role = 'user';
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadInformation();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // =========================================================
  // LOAD INFORMATION
  // =========================================================
  Future<void> _loadInformation() async {
    try {
      final user = DatabaseLink.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        _showMessage(
          'Your session has expired. Please login again.',
          isError: true,
        );

        return;
      }

      final profile = await DatabaseLink.client
          .from('profiles')
          .select('id, full_name, email, role, avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      if (profile == null) {
        setState(() {
          _email = user.email ?? '';
          _role = 'user';
          _avatarUrl = null;
          _isLoading = false;
        });

        return;
      }

      setState(() {
        _nameController.text =
            profile['full_name']?.toString() ?? '';

        _email =
            profile['email']?.toString() ??
                user.email ??
                '';

        _role =
            profile['role']?.toString() ??
                'user';

        _avatarUrl =
            profile['avatar_url']?.toString();

        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      debugPrint(
        'Load profile error: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Unable to load profile: ${e.message}',
        isError: true,
      );
    } catch (e) {
      debugPrint(
        'Load information error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Unable to load profile information: $e',
        isError: true,
      );
    }
  }
  // =========================================================
  // CHANGE PROFILE PICTURE
  // =========================================================

  Future<void> _changeProfilePicture() async {
    if (_isUploadingAvatar) return;

    final ImageSource? source =
    await _showImageSourceDialog();

    if (source == null) return;

    try {
      final XFile? pickedFile =
      await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
        maxHeight: 1200,
      );

      if (pickedFile == null) {
        return;
      }

      final Uint8List imageBytes =
      await pickedFile.readAsBytes();

      if (imageBytes.isEmpty) {
        _showMessage(
          'The selected image could not be read.',
          isError: true,
        );
        return;
      }

      final User? user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        _showMessage(
          'Your session has expired. Please login again.',
          isError: true,
        );
        return;
      }

      if (!mounted) return;

      setState(() {
        _isUploadingAvatar = true;
      });

      // -------------------------------------------------------
      // CREATE UNIQUE FILE PATH
      // -------------------------------------------------------

      final String filePath =
          '${user.id}/profile_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // -------------------------------------------------------
      // UPLOAD IMAGE
      // -------------------------------------------------------

      await DatabaseLink.client.storage
          .from(avatarBucket)
          .uploadBinary(
        filePath,
        imageBytes,
        fileOptions:
        const FileOptions(
          contentType: 'image/jpeg',
          upsert: true,
        ),
      );

      // -------------------------------------------------------
      // GET PUBLIC URL
      // -------------------------------------------------------

      final String publicUrl =
      DatabaseLink.client.storage
          .from(avatarBucket)
          .getPublicUrl(filePath);

      // Add cache-busting parameter so the new picture
      // immediately appears even if the old URL was cached.
      final String avatarUrl =
          '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

      // -------------------------------------------------------
      // UPDATE PROFILE
      // -------------------------------------------------------

      await DatabaseLink.client
          .from('profiles')
          .update({
        'avatar_url': avatarUrl,
      }).eq(
        'id',
        user.id,
      );

      if (!mounted) return;

      setState(() {
        _avatarUrl = avatarUrl;
        _isUploadingAvatar = false;
      });

      _showMessage(
        'Profile picture updated successfully.',
      );
    } on StorageException catch (e) {
      debugPrint(
        'Avatar storage error: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isUploadingAvatar = false;
      });

      _showMessage(
        'Unable to upload your profile picture.',
        isError: true,
      );
    } on PostgrestException catch (e) {
      debugPrint(
        'Avatar database error: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isUploadingAvatar = false;
      });

      _showMessage(
        'Picture uploaded, but your profile could not be updated.',
        isError: true,
      );
    } catch (e) {
      debugPrint(
        'Change avatar error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isUploadingAvatar = false;
      });

      _showMessage(
        'Unable to change your profile picture. Please try again.',
        isError: true,
      );
    }
  }

  // =========================================================
  // IMAGE SOURCE DIALOG
  // =========================================================

  Future<ImageSource?> _showImageSourceDialog() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              12,
              20,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E5EC),
                    borderRadius:
                    BorderRadius.circular(10),
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Change Profile Picture',
                  style: TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Choose how you want to update your picture.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: greyText,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 22),

                Row(
                  children: [
                    Expanded(
                      child: _buildImageSourceButton(
                        icon:
                        Icons.photo_library_rounded,
                        title: 'Gallery',
                        onTap: () {
                          Navigator.pop(
                            context,
                            ImageSource.gallery,
                          );
                        },
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: _buildImageSourceButton(
                        icon:
                        Icons.camera_alt_rounded,
                        title: 'Camera',
                        onTap: () {
                          Navigator.pop(
                            context,
                            ImageSource.camera,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // IMAGE SOURCE BUTTON
  // =========================================================

  Widget _buildImageSourceButton({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius:
      BorderRadius.circular(18),
      child: Container(
        padding:
        const EdgeInsets.symmetric(
          vertical: 18,
        ),
        decoration: BoxDecoration(
          color: softBlue,
          borderRadius:
          BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFE1EAF4),
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: deepBlue,
                size: 24,
              ),
            ),

            const SizedBox(height: 9),

            Text(
              title,
              style: const TextStyle(
                color: navy,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SAVE NAME
  // =========================================================

  Future<void> _saveInformation() async {
    final String name =
    _nameController.text.trim();

    if (name.isEmpty) {
      _showMessage(
        'Please enter your full name.',
        isError: true,
      );

      return;
    }

    if (name.length < 2) {
      _showMessage(
        'Your name must contain at least 2 characters.',
        isError: true,
      );

      return;
    }

    final User? user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Your session has expired. Please login again.',
        isError: true,
      );

      return;
    }

    if (!mounted) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await DatabaseLink.client
          .from('profiles')
          .update({
        'full_name': name,
      })
          .eq(
        'id',
        user.id,
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        'Personal information updated successfully.',
      );
    } on PostgrestException catch (e) {
      debugPrint(
        'Save profile error: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        'Unable to update your information.',
        isError: true,
      );
    } catch (e) {
      debugPrint(
        'Save profile error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage(
        'Something went wrong. Please try again.',
        isError: true,
      );
    }
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          margin:
          const EdgeInsets.all(18),
          backgroundColor:
          isError
              ? const Color(0xFFD64545)
              : deepBlue,
          content: Text(message),
        ),
      );
  }

  // =========================================================
  // AVATAR
  // =========================================================

  Widget _buildAvatar() {
    if (_avatarUrl != null &&
        _avatarUrl!.trim().isNotEmpty) {
      return Image.network(
        _avatarUrl!,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (
            context,
            error,
            stackTrace,
            ) {
          return _defaultAvatar();
        },
      );
    }

    return _defaultAvatar();
  }

  Widget _defaultAvatar() {
    return Container(
      color: softBlue,
      child: Image.asset(
        'assets/images/glossy_tiger_explorer_mascot.png',
        fit: BoxFit.cover,
        errorBuilder: (
            context,
            error,
            stackTrace,
            ) {
          return const Icon(
            Icons.person_rounded,
            color: deepBlue,
            size: 54,
          );
        },
      ),
    );
  }

  // =========================================================
  // INFORMATION CARD
  // =========================================================

  Widget _buildInformationCard({
    required IconData icon,
    required String title,
    required String value,
    bool editable = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5EAF1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: softBlue,
              borderRadius:
              BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: deepBlue,
              size: 23,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: greyText,
                    fontSize: 11.5,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty
                      ? '-'
                      : value,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 14,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (editable)
            const Icon(
              Icons.edit_outlined,
              color: primaryBlue,
              size: 20,
            ),
        ],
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
    return Scaffold(
      backgroundColor:
      const Color(0xFFF7F9FC),
      body: SafeArea(
        child: _isLoading
            ? const Center(
          child:
          CircularProgressIndicator(
            color: deepBlue,
          ),
        )
            : SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
            20,
            14,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              // =====================================================
              // TOP BAR
              // =====================================================

              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration:
                    BoxDecoration(
                      color: Colors.white,
                      shape:
                      BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors
                              .black
                              .withValues(
                            alpha: 0.07,
                          ),
                          blurRadius: 10,
                          offset:
                          const Offset(
                            0,
                            4,
                          ),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                        );
                      },
                      icon: const Icon(
                        Icons
                            .arrow_back_rounded,
                        color: deepBlue,
                      ),
                    ),
                  ),

                  const Expanded(
                    child: Text(
                      'Personal Information',
                      textAlign:
                      TextAlign.center,
                      style: TextStyle(
                        color: navy,
                        fontSize: 20,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),

                  const SizedBox(
                    width: 46,
                  ),
                ],
              ),

              const SizedBox(
                height: 28,
              ),

              // =====================================================
              // PROFILE IMAGE
              // =====================================================

              Center(
                child: GestureDetector(
                  onTap:
                  _isUploadingAvatar
                      ? null
                      : _changeProfilePicture,
                  child: Stack(
                    clipBehavior:
                    Clip.none,
                    children: [
                      Container(
                        width: 108,
                        height: 108,
                        padding:
                        const EdgeInsets
                            .all(4),
                        decoration:
                        BoxDecoration(
                          shape:
                          BoxShape.circle,
                          color:
                          Colors.white,
                          border:
                          Border.all(
                            color:
                            const Color(
                              0xFFB9E3FF,
                            ),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                              deepBlue
                                  .withValues(
                                alpha: 0.12,
                              ),
                              blurRadius: 18,
                              offset:
                              const Offset(
                                0,
                                7,
                              ),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child:
                          _isUploadingAvatar
                              ? Container(
                            color:
                            softBlue,
                            child:
                            const Center(
                              child:
                              CircularProgressIndicator(
                                color:
                                deepBlue,
                                strokeWidth:
                                2.5,
                              ),
                            ),
                          )
                              : _buildAvatar(),
                        ),
                      ),

                      // EDIT BUTTON
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration:
                          BoxDecoration(
                            color:
                            deepBlue,
                            shape:
                            BoxShape.circle,
                            border:
                            Border.all(
                              color:
                              Colors.white,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors
                                    .black
                                    .withValues(
                                  alpha:
                                  0.12,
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
                          child: const Icon(
                            Icons
                                .camera_alt_rounded,
                            color:
                            Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              Center(
                child: Text(
                  'Tap to change profile picture',
                  style:
                  const TextStyle(
                    color: primaryBlue,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              Center(
                child: Text(
                  _nameController.text,
                  textAlign:
                  TextAlign.center,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 22,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(
                height: 6,
              ),

              Center(
                child: Text(
                  'Manage your Malaysia GO account',
                  textAlign:
                  TextAlign.center,
                  style: const TextStyle(
                    color: greyText,
                    fontSize: 13,
                  ),
                ),
              ),

              const SizedBox(
                height: 30,
              ),

              // =====================================================
              // ACCOUNT DETAILS
              // =====================================================

              const Text(
                'Account Details',
                style: TextStyle(
                  color: navy,
                  fontSize: 18,
                  fontWeight:
                  FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(
                height: 14,
              ),

              // NAME
              Container(
                padding:
                const EdgeInsets.all(
                  16,
                ),
                decoration:
                BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(
                    18,
                  ),
                  border: Border.all(
                    color: const Color(
                      0xFFE5EAF1,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    const Text(
                      'Full Name',
                      style: TextStyle(
                        color: greyText,
                        fontSize: 11.5,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    TextField(
                      controller:
                      _nameController,
                      textCapitalization:
                      TextCapitalization
                          .words,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight:
                        FontWeight.w700,
                      ),
                      decoration:
                      InputDecoration(
                        prefixIcon:
                        const Icon(
                          Icons
                              .person_outline_rounded,
                          color:
                          deepBlue,
                        ),
                        filled: true,
                        fillColor:
                        softBlue,
                        border:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius
                              .circular(
                            14,
                          ),
                          borderSide:
                          BorderSide
                              .none,
                        ),
                        enabledBorder:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius
                              .circular(
                            14,
                          ),
                          borderSide:
                          BorderSide
                              .none,
                        ),
                        focusedBorder:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius
                              .circular(
                            14,
                          ),
                          borderSide:
                          const BorderSide(
                            color:
                            primaryBlue,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              _buildInformationCard(
                icon:
                Icons.email_outlined,
                title:
                'Email Address',
                value: _email,
              ),

              const SizedBox(
                height: 12,
              ),

              _buildInformationCard(
                icon: Icons
                    .verified_user_outlined,
                title:
                'Account Type',
                value:
                _role == 'admin'
                    ? 'Administrator'
                    : 'Explorer',
              ),

              const SizedBox(
                height: 28,
              ),

              // =====================================================
              // SAVE BUTTON
              // =====================================================

              SizedBox(
                width:
                double.infinity,
                height: 54,
                child:
                ElevatedButton(
                  onPressed:
                  _isSaving
                      ? null
                      : _saveInformation,
                  style: ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    deepBlue,
                    foregroundColor:
                    Colors.white,
                    disabledBackgroundColor:
                    deepBlue
                        .withValues(
                      alpha: 0.55,
                    ),
                    elevation: 0,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        27,
                      ),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                    width: 21,
                    height: 21,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      2.2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Text(
                    'Save Changes',
                    style:
                    TextStyle(
                      fontSize: 15,
                      fontWeight:
                      FontWeight
                          .w800,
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
}