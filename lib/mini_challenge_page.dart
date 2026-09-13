import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'database/database_link.dart';

class MiniChallengePage extends StatefulWidget {
  const MiniChallengePage({
    super.key,
    this.onCompleted,
  });

  final VoidCallback? onCompleted;

  @override
  State<MiniChallengePage> createState() => _MiniChallengePageState();
}

class _MiniChallengePageState extends State<MiniChallengePage> {
  static const Color _navy = Color(0xFF073B78);
  static const Color _blue = Color(0xFF1D8CF8);
  static const Color _cream = Color(0xFFFFFBF2);

  double _responsiveScale(
      BuildContext context, {
        double min = 0.82,
        double max = 1.16,
      }) {
    final double width =
        MediaQuery.sizeOf(context).width;

    return (width / 390.0)
        .clamp(min, max)
        .toDouble();
  }

  final ImagePicker _picker = ImagePicker();

  XFile? _selectedPhoto;
  bool _isPickingPhoto = false;
  bool _isUploadingSubmission = false;

  bool _isLoadingChallenge = true;
  String? _challengeLoadError;

  Map<String, dynamic>? _activeChallenge;
  String? _activeChallengeImageUrl;

  // ============================================================
  // MINI CHALLENGE SUPABASE SETTINGS
  // ============================================================

  static const String _submissionBucket =
      'mini-challenge-submissions';

  static const String _referenceBucket =
      'mini-challenge-reference';

  String get _challengeId =>
      _activeChallenge?['challenge_code']?.toString() ?? '';

  int get _challengePoints {
    final dynamic raw = _activeChallenge?['points'];

    if (raw is num) {
      return raw.toInt();
    }

    return 10;
  }

  String get _challengeTitle =>
      _activeChallenge?['title']?.toString() ?? 'Mini Challenge';

  String get _challengeLocation =>
      _activeChallenge?['location_name']?.toString() ?? '';

  String get _challengeHint =>
      _activeChallenge?['hint']?.toString() ??
          'Explore the real world and discover this heritage building!';

  String get _challengeBadgeName =>
      _activeChallenge?['badge_name']?.toString() ?? '';

  bool get _hasActiveChallenge =>
      _activeChallenge != null && _challengeId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadActiveChallenge();
  }

  // ============================================================
  // LOAD ACTIVE CHALLENGE FROM SUPABASE
  // ============================================================

  Future<void> _loadActiveChallenge() async {
    if (mounted) {
      setState(() {
        _isLoadingChallenge = true;
        _challengeLoadError = null;
      });
    }

    try {
      final List<dynamic> raw =
      await DatabaseLink.client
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

      Map<String, dynamic>? challenge;

      if (raw.isNotEmpty) {
        challenge = Map<String, dynamic>.from(
          raw.first as Map,
        );
      }

      String? signedUrl;

      final String imagePath =
          challenge?['image_path']?.toString() ?? '';

      if (imagePath.isNotEmpty) {
        signedUrl = await DatabaseLink.client.storage
            .from(_referenceBucket)
            .createSignedUrl(
          imagePath,
          60 * 60,
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = challenge;
        _activeChallengeImageUrl = signedUrl;
        _isLoadingChallenge = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = null;
        _activeChallengeImageUrl = null;
        _isLoadingChallenge = false;
        _challengeLoadError =
        'Unable to load Mini Challenge: $e';
      });
    }
  }

  // ============================================================
  // ASSET PATHS
  // ============================================================

  static const String _backgroundAsset =
      'assets/images/ky/quiz_question_background.png';

  static const String _backIconAsset =
      'assets/images/ky/back_icon.png';

  static const String _ruleIconAsset =
      'assets/images/ky/rule_icon.png';

  static const String _logoAsset =
      'assets/images/ky/miniChallenge_logo.png';

  static const String _bannerAsset =
      'assets/images/ky/miniC_banner.png';

  static const String _tipsAsset =
      'assets/images/ky/miniC_tips.png';

  static const String _tigerAsset =
      'assets/images/ky/miniC_tiger.png';

  static const String _startButtonAsset =
      'assets/images/ky/miniC_startButton.png';

  // Mini Challenge rule icons
  static const String _ruleFindAsset =
      'assets/images/ky/miniC_rule_find.png';

  static const String _ruleCameraAsset =
      'assets/images/ky/miniC_rule_camera.png';

  static const String _ruleUploadAsset =
      'assets/images/ky/miniC_rule_upload.png';

  static const String _ruleWaitAsset =
      'assets/images/ky/miniC_rule_wait.png';

  // ============================================================
  // PICK PHOTO
  // ============================================================

  Future<void> _pickPhoto(ImageSource source) async {
    if (_isPickingPhoto) {
      return;
    }

    setState(() {
      _isPickingPhoto = true;
    });

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1800,
      );

      if (!mounted) {
        return;
      }

      if (image != null) {
        setState(() {
          _selectedPhoto = image;
        });

        _showPhotoPreview();
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to open camera/gallery: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingPhoto = false;
        });
      }
    }
  }

  // ============================================================
  // START HUNT
  // ============================================================

  Future<void> _startHunt() async {
    if (!_hasActiveChallenge) {
      _showMessage(
        'No active Mini Challenge is available right now.',
      );
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user != null) {
      try {
        final List<dynamic> existing =
        await DatabaseLink.client
            .from('mini_challenge_submissions')
            .select('id, status')
            .eq('user_id', user.id)
            .eq('challenge_id', _challengeId)
            .order(
          'created_at',
          ascending: false,
        );

        final bool alreadyApproved =
        existing.any(
              (dynamic raw) {
            final Map<String, dynamic> row =
            Map<String, dynamic>.from(
              raw as Map,
            );

            return row['status']
                ?.toString()
                .toLowerCase() ==
                'approved';
          },
        );

        if (alreadyApproved) {
          if (!mounted) {
            return;
          }

          await _showAlreadyCompletedDialog();
          return;
        }

        final bool hasPending =
        existing.any(
              (dynamic raw) {
            final Map<String, dynamic> row =
            Map<String, dynamic>.from(
              raw as Map,
            );

            return row['status']
                ?.toString()
                .toLowerCase() ==
                'pending';
          },
        );

        if (hasPending) {
          if (!mounted) {
            return;
          }

          await _showPendingReviewDialog(
            alreadySubmitted: true,
          );
          return;
        }
      } catch (e) {
        debugPrint(
          'Unable to check Mini Challenge status: $e',
        );
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.fromLTRB(
              18,
              16,
              18,
              18,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DFE9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Start Your Hunt',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Find the heritage building, then take a photo and upload it.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF60709B),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _SourceButton(
                        icon: Icons.photo_camera_rounded,
                        label: 'Take Photo',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickPhoto(ImageSource.camera);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SourceButton(
                        icon: Icons.photo_library_rounded,
                        label: 'Gallery',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickPhoto(ImageSource.gallery);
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

  // ============================================================
  // PHOTO PREVIEW
  // ============================================================

  Future<void> _showPhotoPreview() async {
    final XFile? selected = _selectedPhoto;

    if (selected == null || !mounted) {
      return;
    }

    final bool? submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final double maxHeight =
            MediaQuery.sizeOf(sheetContext).height * 0.78;

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(14),
            constraints: BoxConstraints(
              maxHeight: maxHeight,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DFE9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Text(
                    'Your Heritage Photo',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.file(
                        File(selected.path),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    18,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                              false,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _navy,
                            side: const BorderSide(
                              color: Color(0xFFC7D8F4),
                            ),
                            minimumSize:
                            const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(15),
                            ),
                          ),
                          child: const Text(
                            'Retake',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                              true,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                            const Color(0xFFFFB20F),
                            foregroundColor:
                            const Color(0xFF6B3500),
                            elevation: 0,
                            minimumSize:
                            const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(15),
                            ),
                          ),
                          child: const Text(
                            'Upload',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (submitted == true) {
      await _submitChallengePhoto(selected);
    } else if (submitted == false) {
      await _startHunt();
    }
  }

  // ============================================================
  // SUBMIT MINI CHALLENGE TO SUPABASE
  // ============================================================

  Future<void> _submitChallengePhoto(
      XFile selected,
      ) async {
    if (_isUploadingSubmission) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Please log in before submitting the challenge.',
            ),
          ),
        );

      return;
    }

    setState(() {
      _isUploadingSubmission = true;
    });

    try {
      if (!_hasActiveChallenge) {
        throw Exception(
          'No active Mini Challenge is available.',
        );
      }

      // --------------------------------------------------------
      // 1. A user can only successfully unlock the same
      //    challenge once.
      //
      // Rejected -> may try again.
      // Pending  -> wait for review.
      // Approved -> cannot submit again.
      // --------------------------------------------------------
      final List<dynamic> existing =
      await DatabaseLink.client
          .from('mini_challenge_submissions')
          .select('id, status')
          .eq('user_id', user.id)
          .eq('challenge_id', _challengeId);

      final bool alreadyApproved =
      existing.any(
            (dynamic raw) {
          final Map<String, dynamic> row =
          Map<String, dynamic>.from(
            raw as Map,
          );

          return row['status']
              ?.toString()
              .toLowerCase() ==
              'approved';
        },
      );

      if (alreadyApproved) {
        if (!mounted) {
          return;
        }

        await _showAlreadyCompletedDialog();
        return;
      }

      final bool hasPending =
      existing.any(
            (dynamic raw) {
          final Map<String, dynamic> row =
          Map<String, dynamic>.from(
            raw as Map,
          );

          return row['status']
              ?.toString()
              .toLowerCase() ==
              'pending';
        },
      );

      if (hasPending) {
        if (!mounted) {
          return;
        }

        await _showPendingReviewDialog(
          alreadySubmitted: true,
        );

        return;
      }

      // --------------------------------------------------------
      // 2. Upload photo into Supabase Storage.
      //
      // Storage path:
      // userId / challengeId / timestamp.ext
      // --------------------------------------------------------
      final String extension =
      _getFileExtension(
        selected.path,
      );

      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}.$extension';

      final String imagePath =
          '${user.id}/$_challengeId/$fileName';

      await DatabaseLink.client.storage
          .from(
        _submissionBucket,
      )
          .upload(
        imagePath,
        File(
          selected.path,
        ),
      );

      // --------------------------------------------------------
      // 3. Create a PENDING submission record.
      //
      // Important:
      // points are NOT added to profiles here.
      // Admin approval will award the points later.
      // --------------------------------------------------------
      try {
        await DatabaseLink.client
            .from(
          'mini_challenge_submissions',
        )
            .insert({
          'user_id': user.id,
          'challenge_id': _challengeId,
          'image_path': imagePath,
          'status': 'pending',
          'points': _challengePoints,
        });
      } catch (e) {
        // Database insert failed after Storage upload.
        // Remove the uploaded image so no orphan file remains.
        try {
          await DatabaseLink.client.storage
              .from(
            _submissionBucket,
          )
              .remove([
            imagePath,
          ]);
        } catch (_) {}

        rethrow;
      }

      if (!mounted) {
        return;
      }

      // --------------------------------------------------------
      // 4. Tell user the submission is waiting for admin review.
      // --------------------------------------------------------
      await _showPendingReviewDialog(
        alreadySubmitted: false,
      );

      // DO NOT call widget.onCompleted here.
      // Mini Challenge is completed only after admin approval.
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior:
            SnackBarBehavior.floating,
            content: Text(
              'Unable to submit challenge: $e',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingSubmission = false;
        });
      }
    }
  }

  // ============================================================
  // FILE EXTENSION
  // ============================================================

  String _getFileExtension(
      String path,
      ) {
    final int dotIndex =
    path.lastIndexOf('.');

    if (dotIndex == -1 ||
        dotIndex ==
            path.length - 1) {
      return 'jpg';
    }

    final String extension =
    path
        .substring(
      dotIndex + 1,
    )
        .toLowerCase();

    const allowedExtensions = {
      'jpg',
      'jpeg',
      'png',
      'webp',
    };

    return allowedExtensions
        .contains(
      extension,
    )
        ? extension
        : 'jpg';
  }

  // ============================================================
  // PENDING REVIEW DIALOG
  // ============================================================

  Future<void>
  _showPendingReviewDialog({
    required bool alreadySubmitted,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
          ),
          title: const Row(
            children: [
              CircleAvatar(
                backgroundColor:
                Color(
                  0xFFFFF4D9,
                ),
                child: Icon(
                  Icons
                      .hourglass_top_rounded,
                  color: Color(
                    0xFFE6A100,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pending Review',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 17,
                    fontWeight:
                    FontWeight.w700,
                    color: _navy,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            alreadySubmitted
                ? 'You already have a photo waiting for admin review. '
                'You will receive points only after it is approved.'
                : 'Your photo has been uploaded successfully. '
                'Please wait for admin review. '
                'You will receive $_challengePoints points after approval.',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              height: 1.45,
              color:
              Color(0xFF42527A),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                );
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                _blue,
                foregroundColor:
                Colors.white,
                elevation: 0,
              ),
              child: const Text(
                'Done',
                style: TextStyle(
                  fontFamily:
                  'Poppins',
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          content: Text(
            message,
          ),
        ),
      );
  }

  Future<void> _showAlreadyCompletedDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
          ),
          title: const Row(
            children: [
              CircleAvatar(
                backgroundColor:
                Color(
                  0xFFEAF8EF,
                ),
                child: Icon(
                  Icons
                      .check_circle_rounded,
                  color:
                  Color(
                    0xFF20A451,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Challenge Completed',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 17,
                    fontWeight:
                    FontWeight.w700,
                    color: _navy,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            _challengeBadgeName.isNotEmpty
                ? 'You already completed this challenge and unlocked the ${_challengeBadgeName} badge.'
                : 'You already completed this challenge. You cannot unlock the same challenge twice.',
            style: const TextStyle(
              fontFamily:
              'Poppins',
              fontSize: 11.5,
              height: 1.45,
              color:
              Color(
                0xFF42527A,
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                );
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                _blue,
                foregroundColor:
                Colors.white,
                elevation: 0,
              ),
              child: const Text(
                'Done',
                style: TextStyle(
                  fontFamily:
                  'Poppins',
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // RULES
  // ============================================================

  Future<void> _showRules() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor:
      Colors.black.withValues(alpha: 0.70),
      builder: (dialogContext) {
        final Size screen =
        MediaQuery.sizeOf(dialogContext);

        final double scale =
        (screen.width / 390.0)
            .clamp(0.82, 1.12)
            .toDouble();

        final double horizontalInset =
        (screen.width * 0.06)
            .clamp(18.0, 30.0);

        return Dialog(
          backgroundColor:
          Colors.transparent,
          elevation: 0,
          insetPadding:
          EdgeInsets.symmetric(
            horizontal:
            horizontalInset,
            vertical:
            (screen.height * 0.025)
                .clamp(
              16.0,
              26.0,
            ),
          ),
          child: ConstrainedBox(
            constraints:
            BoxConstraints(
              maxHeight:
              screen.height *
                  0.86,
              maxWidth: 430,
            ),
            child: Stack(
              clipBehavior:
              Clip.none,
              children: [
                Container(
                  padding:
                  EdgeInsets.fromLTRB(
                    18 * scale,
                    30 * scale,
                    18 * scale,
                    18 * scale,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFFFFCF5,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      30 * scale,
                    ),
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFF0D79E8,
                      ),
                      width:
                      4 * scale,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                        const Color(
                          0x55000000,
                        ),
                        blurRadius:
                        18 * scale,
                        offset:
                        Offset(
                          0,
                          8 * scale,
                        ),
                      ),
                    ],
                  ),
                  child:
                  SingleChildScrollView(
                    physics:
                    const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        Container(
                          width:
                          double.infinity,
                          padding:
                          EdgeInsets.symmetric(
                            vertical:
                            12 * scale,
                            horizontal:
                            18 * scale,
                          ),
                          decoration:
                          BoxDecoration(
                            gradient:
                            const LinearGradient(
                              colors: [
                                Color(
                                  0xFF1593F4,
                                ),
                                Color(
                                  0xFF075ED2,
                                ),
                              ],
                            ),
                            borderRadius:
                            BorderRadius
                                .circular(
                              18 * scale,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                const Color(
                                  0x33000000,
                                ),
                                blurRadius:
                                6 * scale,
                                offset:
                                Offset(
                                  0,
                                  3 * scale,
                                ),
                              ),
                            ],
                          ),
                          child: Text(
                            'HOW TO PLAY',
                            textAlign:
                            TextAlign.center,
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize:
                              25 * scale,
                              fontWeight:
                              FontWeight
                                  .w900,
                              letterSpacing:
                              0.6,
                              color:
                              Colors.white,
                              shadows: const [
                                Shadow(
                                  color:
                                  Color(
                                    0x55000000,
                                  ),
                                  offset:
                                  Offset(
                                    0,
                                    2,
                                  ),
                                  blurRadius:
                                  2,
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(
                          height:
                          20 * scale,
                        ),

                        const _MiniChallengeRuleRow(
                          imagePath:
                          _ruleFindAsset,
                          title:
                          '1. FIND',
                          subtitle:
                          'Find the real heritage building.',
                        ),
                        const _RuleDivider(),
                        const _MiniChallengeRuleRow(
                          imagePath:
                          _ruleCameraAsset,
                          title:
                          '2. TAKE PHOTO',
                          subtitle:
                          'Take a clear photo of the full building.',
                        ),
                        const _RuleDivider(),
                        const _MiniChallengeRuleRow(
                          imagePath:
                          _ruleUploadAsset,
                          title:
                          '3. UPLOAD',
                          subtitle:
                          'Upload your photo and submit.',
                        ),
                        const _RuleDivider(),
                        const _MiniChallengeRuleRow(
                          imagePath:
                          _ruleWaitAsset,
                          title:
                          '4. WAIT',
                          subtitle:
                          'Admin will review. Approved = Badge!',
                        ),

                        SizedBox(
                          height:
                          14 * scale,
                        ),

                        Row(
                          mainAxisAlignment:
                          MainAxisAlignment
                              .center,
                          children: [
                            Icon(
                              Icons
                                  .star_rounded,
                              color:
                              const Color(
                                0xFFFFB300,
                              ),
                              size:
                              24 * scale,
                            ),
                            SizedBox(
                              width:
                              8 * scale,
                            ),
                            Flexible(
                              child:
                              Text(
                                'EXPLORE. DISCOVER. EARN!',
                                textAlign:
                                TextAlign
                                    .center,
                                style:
                                TextStyle(
                                  fontFamily:
                                  'Poppins',
                                  fontSize:
                                  13.5 *
                                      scale,
                                  fontWeight:
                                  FontWeight
                                      .w900,
                                  color:
                                  const Color(
                                    0xFF0B57B7,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width:
                              8 * scale,
                            ),
                            Icon(
                              Icons
                                  .star_rounded,
                              color:
                              const Color(
                                0xFFFFB300,
                              ),
                              size:
                              24 * scale,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  top:
                  -14 * scale,
                  right:
                  -10 * scale,
                  child:
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(
                        dialogContext,
                      );
                    },
                    behavior:
                    HitTestBehavior
                        .opaque,
                    child:
                    Container(
                      width:
                      54 * scale,
                      height:
                      54 * scale,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFF126EDC,
                        ),
                        shape:
                        BoxShape.circle,
                        border:
                        Border.all(
                          color:
                          Colors.white,
                          width:
                          4 * scale,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                            const Color(
                              0x55000000,
                            ),
                            blurRadius:
                            6 * scale,
                            offset:
                            Offset(
                              0,
                              3 * scale,
                            ),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons
                            .close_rounded,
                        color:
                        Colors.white,
                        size:
                        34 * scale,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }


  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      const Color(0xFF16A7F4),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              _backgroundAsset,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, __, ___) {
                return Container(
                  color: const Color(0xFF18A8F7),
                );
              },
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Exact reference composition, scaled as one responsive canvas.
                // No scrolling and no phone-specific dimensions.
                const double designWidth = 390.0;
                const double designHeight = 840.0;

                return SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: designWidth,
                      height: designHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // BACK BUTTON
                          Positioned(
                            left: 14,
                            top: 8,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(context).maybePop();
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x33000000),
                                      blurRadius: 7,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Color(0xFF0868DE),
                                  size: 33,
                                ),
                              ),
                            ),
                          ),

                          // RULE BUTTON
                          // Uses your rule_icon.png.
                          // Move the whole icon slightly to the right.
                          Positioned(
                            right: 1,
                            top: 3,
                            child: GestureDetector(
                              onTap: _showRules,
                              behavior: HitTestBehavior.opaque,
                              child: Transform.translate(
                                offset: const Offset(8, 0),
                                child: SizedBox(
                                  width: 80,
                                  height: 80,
                                  child: Transform.scale(
                                    scale: 1.12,
                                    child: Image.asset(
                                      _ruleIconAsset,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) {
                                        return Container(
                                          width: 50,
                                          height: 50,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.question_mark_rounded,
                                            color: Color(0xFF0868DE),
                                            size: 31,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // LARGE MINI CHALLENGE LOGO
                          Positioned(
                            left: 28,
                            right: 28,
                            top: 34,
                            height: 164,
                            child: Center(
                              child: Image.asset(
                                _logoAsset,
                                width: 330,
                                height: 164,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) {
                                  return const Text(
                                    'MINI\nCHALLENGE',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 44,
                                      height: 0.92,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          // MAIN HERITAGE CARD
                          Positioned(
                            left: 18,
                            right: 18,
                            top: 201,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                13,
                                11,
                                13,
                                12,
                              ),
                              decoration: BoxDecoration(
                                color: _cream,
                                borderRadius: BorderRadius.circular(25),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.10),
                                    blurRadius: 9,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: 50,
                                    child: Center(
                                      child: Image.asset(
                                        _bannerAsset,
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) {
                                          return Container(
                                            width: double.infinity,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFBDE8FF),
                                              borderRadius:
                                              BorderRadius.circular(18),
                                            ),
                                            child: const Text(
                                              'CAN YOU FIND THIS\nHERITAGE BUILDING?',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 14,
                                                height: 1.05,
                                                fontWeight: FontWeight.w800,
                                                color: _navy,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 7),

                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: SizedBox(
                                        height: 236,
                                        child:
                                        _activeChallengeImageUrl ==
                                            null
                                            ? _buildChallengeImagePlaceholder()
                                            : Image.network(
                                          _activeChallengeImageUrl!,
                                          width:
                                          double.infinity,
                                          fit:
                                          BoxFit.cover,
                                          alignment:
                                          Alignment.center,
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
                                          errorBuilder:
                                              (
                                              context,
                                              error,
                                              stackTrace,
                                              ) {
                                            return _buildChallengeImagePlaceholder();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 7),

                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.82),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        const _MiniChallengeLocationIcon(),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            !_hasActiveChallenge
                                                ? 'A new Mini Challenge is coming soon.'
                                                : _challengeLocation.isNotEmpty
                                                ? '${_challengeHint}\n${_challengeLocation}'
                                                : _challengeHint,
                                            style: const TextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 10.2,
                                              height: 1.25,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF6B3412),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // TIP NOTE - LOWER LEFT
                          Positioned(
                            left: 24,
                            top: 626,
                            width: 166,
                            height: 112,
                            child: Image.asset(
                              _tipsAsset,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) {
                                return Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(17),
                                  ),
                                  child: const Text(
                                    'Take a photo when you find it and upload it here!',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w700,
                                      color: _navy,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          // LARGE TIGER - RIGHT, OVERLAPPING THE CARD
                          Positioned(
                            right: -2,
                            top: 574,
                            width: 202,
                            height: 178,
                            child: Image.asset(
                              _tigerAsset,
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                              errorBuilder: (_, __, ___) {
                                return const SizedBox.shrink();
                              },
                            ),
                          ),

                          // START HUNT BUTTON
                          Positioned(
                            left: 38,
                            right: 38,
                            top: 748,
                            height: 72,
                            child: GestureDetector(
                              onTap:
                              _isPickingPhoto ||
                                  _isLoadingChallenge ||
                                  !_hasActiveChallenge
                                  ? null
                                  : _startHunt,
                              behavior: HitTestBehavior.opaque,
                              child: AnimatedOpacity(
                                duration:
                                const Duration(milliseconds: 150),
                                opacity:
                                _isPickingPhoto ||
                                    _isLoadingChallenge ||
                                    !_hasActiveChallenge
                                    ? 0.55
                                    : 1.0,
                                child: Image.asset(
                                  _startButtonAsset,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) {
                                    return Container(
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFB20F),
                                        borderRadius:
                                        BorderRadius.circular(30),
                                        border: Border.all(
                                          color: const Color(0xFFE48A00),
                                          width: 3,
                                        ),
                                      ),
                                      child: const Text(
                                        'Start Hunt  ›',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 25,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF6A3500),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          if (_isLoadingChallenge)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(
                  alpha: 0.72,
                ),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(),
              ),
            ),

          if (!_isLoadingChallenge &&
              _challengeLoadError != null)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(
                  alpha: 0.94,
                ),
                alignment: Alignment.center,
                padding:
                const EdgeInsets.all(
                  28,
                ),
                child: Column(
                  mainAxisSize:
                  MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons
                          .cloud_off_rounded,
                      size: 48,
                      color:
                      Color(
                        0xFF7A8CA6,
                      ),
                    ),
                    const SizedBox(
                      height: 12,
                    ),
                    Text(
                      _challengeLoadError!,
                      textAlign:
                      TextAlign.center,
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color: _navy,
                        fontSize: 12,
                        height: 1.45,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    ),
                    const SizedBox(
                      height: 16,
                    ),
                    ElevatedButton.icon(
                      onPressed:
                      _loadActiveChallenge,
                      icon:
                      const Icon(
                        Icons
                            .refresh_rounded,
                      ),
                      label:
                      const Text(
                        'Retry',
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_isPickingPhoto ||
              _isUploadingSubmission)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: Colors.black.withValues(
                    alpha: 0.08,
                  ),
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChallengeImagePlaceholder() {
    if (!_hasActiveChallenge) {
      return Container(
        width: double.infinity,
        color: const Color(
          0xFFF5FAFF,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(
                color: Color(
                  0xFFE2F1FF,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.upcoming_rounded,
                size: 30,
                color: Color(
                  0xFF1786E8,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'COMING SOON',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: _navy,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'A new heritage challenge will appear here soon.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: Color(
                  0xFF60709B,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: const Color(
        0xFFE9F0F4,
      ),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_city_rounded,
            size: 42,
            color: Color(
              0xFF7A8CA6,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Challenge image unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10.5,
              color: Color(
                0xFF60709B,
              ),
            ),
          ),
        ],
      ),
    );
  }

}


class _MiniChallengeLocationIcon extends StatelessWidget {
  const _MiniChallengeLocationIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 31,
      height: 31,
      decoration:
      const BoxDecoration(
        color:
        Color(0xFFFFE4E8),
        shape:
        BoxShape.circle,
      ),
      child:
      const Icon(
        Icons.location_on_rounded,
        color:
        Color(0xFFF25267),
        size: 20,
      ),
    );
  }
}


// ================================================================
// SOURCE BUTTON
// ================================================================

class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double scale =
    (MediaQuery.sizeOf(context).width /
        390.0)
        .clamp(
      0.82,
      1.12,
    )
        .toDouble();

    return Material(
      color:
      const Color(0xFFF1F6FF),
      borderRadius:
      BorderRadius.circular(
        16 * scale,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(
          16 * scale,
        ),
        child: Padding(
          padding:
          EdgeInsets.symmetric(
            horizontal:
            10 * scale,
            vertical:
            14 * scale,
          ),
          child: Column(
            children: [
              SizedBox(
                height:
                2 * scale,
              ),
              Icon(
                icon,
                size:
                28 * scale,
                color:
                const Color(
                  0xFF1D8CF8,
                ),
              ),
              SizedBox(
                height:
                7 * scale,
              ),
              Text(
                label,
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  const Color(
                    0xFF073B78,
                  ),
                  fontSize:
                  12 * scale,
                  fontWeight:
                  FontWeight
                      .w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


// ================================================================
// RULE ROW
// ================================================================

class _MiniChallengeRuleRow extends StatelessWidget {
  const _MiniChallengeRuleRow({
    required this.imagePath,
    required this.title,
    required this.subtitle,
  });

  final String imagePath;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final double scale =
    (MediaQuery.sizeOf(context).width /
        390.0)
        .clamp(
      0.82,
      1.12,
    )
        .toDouble();

    return Padding(
      padding:
      EdgeInsets.symmetric(
        vertical: 8 * scale,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.center,
        children: [
          Container(
            width: 88 * scale,
            height: 88 * scale,
            padding:
            EdgeInsets.all(
              5 * scale,
            ),
            decoration:
            const BoxDecoration(
              color:
              Color(0xFFDDF1FF),
              shape:
              BoxShape.circle,
            ),
            child: Image.asset(
              imagePath,
              fit: BoxFit.contain,
              errorBuilder:
                  (_, __, ___) {
                return Icon(
                  Icons
                      .image_not_supported_outlined,
                  color:
                  const Color(
                    0xFF0D79E8,
                  ),
                  size: 34 * scale,
                );
              },
            ),
          ),

          SizedBox(
            width: 16 * scale,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Text(
                  title,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize:
                    17 * scale,
                    fontWeight:
                    FontWeight
                        .w900,
                    color:
                    const Color(
                      0xFF073B78,
                    ),
                  ),
                ),
                SizedBox(
                  height: 4 * scale,
                ),
                Text(
                  subtitle,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize:
                    12.5 * scale,
                    height: 1.35,
                    fontWeight:
                    FontWeight
                        .w600,
                    color:
                    const Color(
                      0xFF182744,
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
}

class _RuleDivider extends StatelessWidget {
  const _RuleDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      color: Color(0xFFE6E0D8),
      indent: 10,
      endIndent: 10,
    );
  }
}
