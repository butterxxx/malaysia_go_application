import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class AdminMiniChallengeManagePage extends StatefulWidget {
  const AdminMiniChallengeManagePage({
    super.key,
  });

  @override
  State<AdminMiniChallengeManagePage> createState() =>
      _AdminMiniChallengeManagePageState();
}

class _AdminMiniChallengeManagePageState
    extends State<AdminMiniChallengeManagePage> {
  static const Color _navy = Color(0xFF102257);
  static const Color _primaryBlue = Color(0xFF2E7CF6);
  static const Color _greyText = Color(0xFF7A8499);
  static const Color _background = Color(0xFFF7F9FC);
  static const Color _border = Color(0xFFE5EAF2);
  static const Color _green = Color(0xFF20A451);

  // Supabase Storage bucket used for challenge reference images.
  //
  // Create this bucket in Supabase:
  // mini-challenge-reference
  //
  // Recommended:
  // - public: false
  // - admin can upload
  // - users can read the active challenge image through a signed URL
  static const String _referenceBucket =
      'mini-challenge-reference';

  final ImagePicker _picker = ImagePicker();

  final TextEditingController _titleController =
  TextEditingController();

  final TextEditingController _locationController =
  TextEditingController();

  final TextEditingController _hintController =
  TextEditingController();

  final TextEditingController _descriptionController =
  TextEditingController();

  final TextEditingController _pointsController =
  TextEditingController(
    text: '10',
  );

  final TextEditingController _badgeNameController =
  TextEditingController();

  final TextEditingController _challengeCodeController =
  TextEditingController();

  bool _isLoading = true;
  bool _isPublishing = false;
  bool _isPickingImage = false;

  String? _errorMessage;

  Map<String, dynamic>? _activeChallenge;

  Uint8List? _newImageBytes;
  String? _newImageName;

  String? _activeImageSignedUrl;

  @override
  void initState() {
    super.initState();
    _loadActiveChallenge();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _hintController.dispose();
    _descriptionController.dispose();
    _pointsController.dispose();
    _badgeNameController.dispose();
    _challengeCodeController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD CURRENT ACTIVE CHALLENGE
  // ============================================================

  Future<void> _loadActiveChallenge() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final raw = await DatabaseLink.client
          .from('mini_challenges')
          .select(
        'id, challenge_code, title, location_name, hint, '
            'description, points, badge_name, image_path, active, created_at',
      )
          .eq('active', true)
          .order(
        'created_at',
        ascending: false,
      )
          .limit(1);

      Map<String, dynamic>? active;

      if (raw.isNotEmpty) {
        active = Map<String, dynamic>.from(
          raw.first as Map,
        );
      }

      String? signedUrl;

      final String imagePath =
          active?['image_path']?.toString() ?? '';

      if (imagePath.isNotEmpty) {
        try {
          signedUrl = await DatabaseLink.client.storage
              .from(_referenceBucket)
              .createSignedUrl(
            imagePath,
            60 * 60,
          );
        } catch (e) {
          debugPrint(
            'Unable to create challenge image signed URL: $e',
          );
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = active;
        _activeImageSignedUrl = signedUrl;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage =
        'Unable to load active challenge: $e';
      });
    }
  }

  // ============================================================
  // IMAGE PICKER
  // ============================================================

  Future<void> _pickImage() async {
    if (_isPickingImage || _isPublishing) {
      return;
    }

    setState(() {
      _isPickingImage = true;
    });

    try {
      final XFile? image =
      await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2200,
      );

      if (image == null) {
        return;
      }

      final Uint8List bytes =
      await image.readAsBytes();

      if (!mounted) {
        return;
      }

      setState(() {
        _newImageBytes = bytes;
        _newImageName = image.name;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to select image: $e',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImage = false;
        });
      }
    }
  }

  void _removeSelectedImage() {
    setState(() {
      _newImageBytes = null;
      _newImageName = null;
    });
  }

  // ============================================================
  // PUBLISH NEW CHALLENGE
  // ============================================================

  Future<void> _publishNewChallenge() async {
    if (_isPublishing) {
      return;
    }

    final String title =
    _titleController.text.trim();

    final String location =
    _locationController.text.trim();

    final String hint =
    _hintController.text.trim();

    final String description =
    _descriptionController.text.trim();

    final String badgeName =
    _badgeNameController.text.trim();

    final String challengeCode =
    _challengeCodeController.text
        .trim()
        .toLowerCase()
        .replaceAll(
      RegExp(r'[^a-z0-9_-]+'),
      '_',
    )
        .replaceAll(
      RegExp(r'_+'),
      '_',
    )
        .replaceAll(
      RegExp(r'^_|_$'),
      '',
    );

    final int? points =
    int.tryParse(
      _pointsController.text.trim(),
    );

    if (title.isEmpty) {
      _showMessage(
        'Please enter a challenge title.',
        error: true,
      );
      return;
    }

    if (challengeCode.isEmpty) {
      _showMessage(
        'Please enter a challenge code.',
        error: true,
      );
      return;
    }

    if (location.isEmpty) {
      _showMessage(
        'Please enter the location.',
        error: true,
      );
      return;
    }

    if (hint.isEmpty) {
      _showMessage(
        'Please enter a hint.',
        error: true,
      );
      return;
    }

    if (badgeName.isEmpty) {
      _showMessage(
        'Please enter the badge name.',
        error: true,
      );
      return;
    }

    if (points == null || points <= 0) {
      _showMessage(
        'Points must be greater than 0.',
        error: true,
      );
      return;
    }

    if (_newImageBytes == null) {
      _showMessage(
        'Please upload the challenge photo.',
        error: true,
      );
      return;
    }

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(22),
          ),
          title: const Text(
            'Publish new challenge?',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'The current active challenge will be replaced. '
                'Users will only see the new challenge after it is published.',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _greyText,
              height: 1.45,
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
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                _primaryBlue,
                foregroundColor:
                Colors.white,
              ),
              child: const Text(
                'Publish',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isPublishing = true;
    });

    String? uploadedPath;

    try {
      final String safeName =
      (_newImageName ?? 'challenge.jpg')
          .replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '_',
      );

      final String timestamp =
      DateTime.now()
          .toUtc()
          .millisecondsSinceEpoch
          .toString();

      uploadedPath =
      'reference/$challengeCode/$timestamp-$safeName';

      await DatabaseLink.client.storage
          .from(_referenceBucket)
          .uploadBinary(
        uploadedPath,
        _newImageBytes!,
        fileOptions:
        const FileOptions(
          upsert: false,
        ),
      );

      // Publish through the database RPC so deactivating the
      // previous challenge and creating the new active challenge
      // happen in one transaction.
      await DatabaseLink.client.rpc(
        'admin_publish_mini_challenge',
        params: {
          'p_challenge_code':
          challengeCode,
          'p_title':
          title,
          'p_location_name':
          location,
          'p_hint':
          hint,
          'p_description':
          description.isEmpty
              ? null
              : description,
          'p_points':
          points,
          'p_badge_name':
          badgeName,
          'p_image_path':
          uploadedPath,
        },
      );

      if (!mounted) {
        return;
      }

      _clearForm();

      _showMessage(
        'New Mini Challenge published successfully.',
      );

      await _loadActiveChallenge();
    } catch (e) {
      debugPrint(
        'PUBLISH MINI CHALLENGE ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to publish challenge: $e',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  void _clearForm() {
    _titleController.clear();
    _locationController.clear();
    _hintController.clear();
    _descriptionController.clear();
    _badgeNameController.clear();
    _challengeCodeController.clear();
    _pointsController.text = '10';

    setState(() {
      _newImageBytes = null;
      _newImageName = null;
    });
  }

  void _showMessage(
      String message, {
        bool error = false,
      }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          backgroundColor:
          error
              ? const Color(
            0xFFD64545,
          )
              : _green,
          content: Text(
            message,
            style: const TextStyle(
              fontFamily: 'Poppins',
            ),
          ),
        ),
      );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        centerTitle: true,
        title: const Text(
          'Manage Challenge',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed:
            _isLoading
                ? null
                : _loadActiveChallenge,
            icon:
            const Icon(
              Icons.refresh_rounded,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body:
      _isLoading
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : _errorMessage != null
          ? _buildErrorState()
          : RefreshIndicator(
        onRefresh:
        _loadActiveChallenge,
        child:
        SingleChildScrollView(
          physics:
          const AlwaysScrollableScrollPhysics(
            parent:
            BouncingScrollPhysics(),
          ),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            36,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _buildCurrentChallengeSection(),
              const SizedBox(
                height: 24,
              ),
              _buildNewChallengeSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(24),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: Color(
                0xFFD64545,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign:
              TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: _greyText,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed:
              _loadActiveChallenge,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label:
              const Text(
                'Retry',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CURRENT CHALLENGE
  // ============================================================

  Widget _buildCurrentChallengeSection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Expanded(
              child: Text(
                'Current Active Challenge',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: _navy,
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
            _ActivePill(),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'This is the challenge currently visible to users.',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _greyText,
            fontSize: 11.2,
            height: 1.4,
            fontWeight:
            FontWeight.w500,
          ),
        ),
        const SizedBox(height: 14),

        if (_activeChallenge == null)
          _buildNoActiveChallenge()
        else
          _buildActiveChallengeCard(),
      ],
    );
  }

  Widget _buildNoActiveChallenge() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        18,
        28,
        18,
        28,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color: _border,
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.photo_outlined,
            size: 42,
            color: Color(
              0xFF9AA7BB,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'No active challenge',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _navy,
              fontSize: 14,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Publish your first Mini Challenge below.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              color: _greyText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveChallengeCard() {
    final Map<String, dynamic>
    challenge =
    _activeChallenge!;

    final String title =
    challenge['title']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? challenge['title']
        .toString()
        : 'Mini Challenge';

    final String challengeCode =
        challenge['challenge_code']
            ?.toString() ??
            '';

    final String location =
        challenge['location_name']
            ?.toString() ??
            '';

    final String hint =
        challenge['hint']
            ?.toString() ??
            '';

    final int points =
    challenge['points'] is num
        ? (challenge['points'] as num)
        .toInt()
        : 10;

    final String badgeName =
        challenge['badge_name']
            ?.toString() ??
            '';

    return Container(
      width: double.infinity,
      clipBehavior:
      Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(24),
        border: Border.all(
          color: _border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(
              0x0D000000,
            ),
            blurRadius: 12,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child:
            _activeImageSignedUrl ==
                null
                ? _imagePlaceholder()
                : Image.network(
              _activeImageSignedUrl!,
              fit: BoxFit.cover,
              errorBuilder:
                  (
                  context,
                  error,
                  stackTrace,
                  ) {
                return _imagePlaceholder();
              },
            ),
          ),
          Padding(
            padding:
            const EdgeInsets.fromLTRB(
              16,
              15,
              16,
              17,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily:
                    'Poppins',
                    color: _navy,
                    fontSize: 15.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                if (challengeCode.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    challengeCode,
                    style: const TextStyle(
                      fontFamily:
                      'Poppins',
                      color: _greyText,
                      fontSize: 10,
                      fontWeight:
                      FontWeight.w600,
                    ),
                  ),
                ],

                if (location.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _InfoRow(
                    icon:
                    Icons.place_rounded,
                    text: location,
                  ),
                ],

                if (hint.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon:
                    Icons.lightbulb_outline_rounded,
                    text: hint,
                  ),
                ],

                const SizedBox(height: 12),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MiniInfoPill(
                      icon:
                      Icons.star_rounded,
                      label:
                      '+$points Points',
                      color:
                      const Color(
                        0xFFE6A100,
                      ),
                    ),
                    if (badgeName.isNotEmpty)
                      _MiniInfoPill(
                        icon:
                        Icons.workspace_premium_rounded,
                        label:
                        badgeName,
                        color:
                        const Color(
                          0xFF8E5BD9,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // NEW CHALLENGE FORM
  // ============================================================

  Widget _buildNewChallengeSection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Text(
          'Publish New Challenge',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _navy,
            fontSize: 16,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Publishing a new challenge automatically makes the old challenge inactive.',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _greyText,
            fontSize: 11.2,
            height: 1.4,
            fontWeight:
            FontWeight.w500,
          ),
        ),
        const SizedBox(height: 14),

        Container(
          width: double.infinity,
          padding:
          const EdgeInsets.fromLTRB(
            16,
            17,
            16,
            18,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(24),
            border: Border.all(
              color: _border,
            ),
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              const _FieldLabel(
                text: 'Challenge Photo',
                requiredField: true,
              ),
              const SizedBox(height: 8),

              _buildImagePicker(),

              const SizedBox(height: 18),

              const _FieldLabel(
                text: 'Challenge Code',
                requiredField: true,
              ),
              const SizedBox(height: 7),
              _buildTextField(
                controller:
                _challengeCodeController,
                hintText:
                'e.g. penang_window_01',
                icon:
                Icons.tag_rounded,
              ),

              const SizedBox(height: 15),

              const _FieldLabel(
                text: 'Challenge Title',
                requiredField: true,
              ),
              const SizedBox(height: 7),
              _buildTextField(
                controller:
                _titleController,
                hintText:
                'e.g. Find This Heritage Window',
                icon:
                Icons.title_rounded,
              ),

              const SizedBox(height: 15),

              const _FieldLabel(
                text: 'Location',
                requiredField: true,
              ),
              const SizedBox(height: 7),
              _buildTextField(
                controller:
                _locationController,
                hintText:
                'e.g. George Town, Penang',
                icon:
                Icons.place_rounded,
              ),

              const SizedBox(height: 15),

              const _FieldLabel(
                text: 'Hint',
                requiredField: true,
              ),
              const SizedBox(height: 7),
              _buildTextField(
                controller:
                _hintController,
                hintText:
                'Give users a clue without revealing the answer',
                icon:
                Icons.lightbulb_outline_rounded,
                maxLines: 3,
              ),

              const SizedBox(height: 15),

              const _FieldLabel(
                text: 'Description',
              ),
              const SizedBox(height: 7),
              _buildTextField(
                controller:
                _descriptionController,
                hintText:
                'Optional challenge description',
                icon:
                Icons.notes_rounded,
                maxLines: 3,
              ),

              const SizedBox(height: 15),

              Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const _FieldLabel(
                          text: 'Points',
                          requiredField:
                          true,
                        ),
                        const SizedBox(height: 7),
                        _buildTextField(
                          controller:
                          _pointsController,
                          hintText: '10',
                          icon:
                          Icons.star_rounded,
                          keyboardType:
                          TextInputType.number,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const _FieldLabel(
                          text: 'Badge Name',
                          requiredField:
                          true,
                        ),
                        const SizedBox(height: 7),
                        _buildTextField(
                          controller:
                          _badgeNameController,
                          hintText:
                          'Heritage Hunter',
                          icon:
                          Icons.workspace_premium_rounded,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              _buildRuleNotice(),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                height: 52,
                child:
                ElevatedButton.icon(
                  onPressed:
                  _isPublishing
                      ? null
                      : _publishNewChallenge,
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    _primaryBlue,
                    foregroundColor:
                    Colors.white,
                    disabledBackgroundColor:
                    const Color(
                      0xFFB8C9E8,
                    ),
                    elevation: 0,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        18,
                      ),
                    ),
                  ),
                  icon:
                  _isPublishing
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons
                        .publish_rounded,
                  ),
                  label: Text(
                    _isPublishing
                        ? 'Publishing...'
                        : 'Publish New Challenge',
                    style: const TextStyle(
                      fontFamily:
                      'Poppins',
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildImagePicker() {
    if (_newImageBytes != null) {
      return Container(
        clipBehavior:
        Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius:
          BorderRadius.circular(18),
          border: Border.all(
            color:
            const Color(
              0xFFCEE0FA,
            ),
          ),
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.memory(
                _newImageBytes!,
                fit: BoxFit.cover,
              ),
            ),
            Container(
              color:
              const Color(
                0xFFF8FBFF,
              ),
              padding:
              const EdgeInsets.fromLTRB(
                12,
                8,
                8,
                8,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons
                        .check_circle_rounded,
                    color: _green,
                    size: 19,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _newImageName ??
                          'Selected image',
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        _greyText,
                        fontSize: 10.5,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip:
                    'Remove image',
                    onPressed:
                    _isPublishing
                        ? null
                        : _removeSelectedImage,
                    icon:
                    const Icon(
                      Icons.close_rounded,
                      color:
                      Color(
                        0xFFD64545,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color:
      const Color(
        0xFFF8FBFF,
      ),
      borderRadius:
      BorderRadius.circular(18),
      child: InkWell(
        onTap:
        _isPickingImage ||
            _isPublishing
            ? null
            : _pickImage,
        borderRadius:
        BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding:
          const EdgeInsets.fromLTRB(
            16,
            28,
            16,
            28,
          ),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              18,
            ),
            border: Border.all(
              color:
              const Color(
                0xFFBCD6F8,
              ),
              width: 1.2,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration:
                const BoxDecoration(
                  color:
                  Color(
                    0xFFEAF3FF,
                  ),
                  shape:
                  BoxShape.circle,
                ),
                child:
                _isPickingImage
                    ? const Padding(
                  padding:
                  EdgeInsets.all(
                    14,
                  ),
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(
                  Icons
                      .add_photo_alternate_rounded,
                  color:
                  _primaryBlue,
                  size: 26,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _isPickingImage
                    ? 'Opening gallery...'
                    : 'Upload Challenge Photo',
                style: const TextStyle(
                  fontFamily:
                  'Poppins',
                  color: _navy,
                  fontSize: 12.5,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Use a clear photo showing a recognisable building detail.',
                textAlign:
                TextAlign.center,
                style: TextStyle(
                  fontFamily:
                  'Poppins',
                  color: _greyText,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      enabled: !_isPublishing,
      style: const TextStyle(
        fontFamily: 'Poppins',
        color: _navy,
        fontSize: 12,
        fontWeight:
        FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: Color(
            0xFFA1AABD,
          ),
          fontSize: 11,
          fontWeight:
          FontWeight.w500,
        ),
        prefixIcon: Icon(
          icon,
          color: const Color(
            0xFF7DA8E8,
          ),
          size: 20,
        ),
        filled: true,
        fillColor:
        const Color(
          0xFFF9FBFE,
        ),
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 13,
        ),
        border:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(15),
          borderSide:
          const BorderSide(
            color:
            Color(
              0xFFDDE6F2,
            ),
          ),
        ),
        enabledBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(15),
          borderSide:
          const BorderSide(
            color:
            Color(
              0xFFDDE6F2,
            ),
          ),
        ),
        focusedBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(15),
          borderSide:
          const BorderSide(
            color:
            _primaryBlue,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildRuleNotice() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFFFFAEC,
        ),
        borderRadius:
        BorderRadius.circular(16),
        border: Border.all(
          color:
          const Color(
            0xFFF1D68B,
          ),
        ),
      ),
      child: const Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color:
            Color(
              0xFFC58A00,
            ),
            size: 19,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Publishing creates a new challenge record. '
                  'The old challenge becomes inactive, but its approved '
                  'submissions remain in history. Each user can only '
                  'successfully unlock the same challenge once.',
              style: TextStyle(
                fontFamily:
                'Poppins',
                color:
                Color(
                  0xFF8A6500,
                ),
                fontSize: 10.3,
                height: 1.45,
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color:
      const Color(
        0xFFF0F3F7,
      ),
      alignment:
      Alignment.center,
      child: const Column(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            Icons
                .broken_image_outlined,
            color:
            Color(
              0xFF9AA7BB,
            ),
            size: 38,
          ),
          SizedBox(height: 7),
          Text(
            'Image unavailable',
            style: TextStyle(
              fontFamily:
              'Poppins',
              color:
              _greyText,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel
    extends StatelessWidget {
  const _FieldLabel({
    required this.text,
    this.requiredField = false,
  });

  final String text;
  final bool requiredField;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Row(
      children: [
        Text(
          text,
          style: const TextStyle(
            fontFamily: 'Poppins',
            color: Color(
              0xFF102257,
            ),
            fontSize: 11.5,
            fontWeight:
            FontWeight.w700,
          ),
        ),
        if (requiredField) ...[
          const SizedBox(width: 3),
          const Text(
            '*',
            style: TextStyle(
              color:
              Color(
                0xFFD64545,
              ),
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ],
      ],
    );
  }
}

class _ActivePill
    extends StatelessWidget {
  const _ActivePill();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFEAF8EF,
        ),
        borderRadius:
        BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color:
            Color(
              0xFF20A451,
            ),
          ),
          SizedBox(width: 5),
          Text(
            'ACTIVE',
            style: TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF20A451,
              ),
              fontSize: 9,
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow
    extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 17,
          color:
          const Color(
            0xFF6F95CF,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF6F7890,
              ),
              fontSize: 10.7,
              height: 1.4,
              fontWeight:
              FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniInfoPill
    extends StatelessWidget {
  const _MiniInfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color:
        color.withValues(
          alpha: 0.10,
        ),
        borderRadius:
        BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color,
            size: 14,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily:
              'Poppins',
              color: color,
              fontSize: 9.5,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
