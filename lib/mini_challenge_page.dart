import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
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

  // Current user's status for the active challenge.
  // null      = no previous submission / may start
  // pending   = waiting for admin review
  // approved  = already completed
  // rejected  = may try again
  String? _currentSubmissionStatus;
  bool _isLoadingSubmissionStatus = false;

  Map<String, dynamic>? _activeChallenge;
  String? _activeChallengeImageUrl;
  String? _activeBadgeImageUrl;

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

    // Safety re-check after the first frame.
    // Sometimes the page can be created just before Supabase has restored
    // the signed-in user into auth.currentUser.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshSubmissionStatusAfterEntry();
    });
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
            'description, points, badge_name, badge_image_path, image_path, active, created_at',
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
      String? badgeSignedUrl;

      final String imagePath =
          challenge?['image_path']?.toString() ?? '';

      final String badgeImagePath =
          challenge?['badge_image_path']?.toString() ?? '';

      if (imagePath.isNotEmpty) {
        signedUrl = await DatabaseLink.client.storage
            .from(_referenceBucket)
            .createSignedUrl(
          imagePath,
          60 * 60,
        );
      }

      if (badgeImagePath.isNotEmpty) {
        badgeSignedUrl = await DatabaseLink.client.storage
            .from(_referenceBucket)
            .createSignedUrl(
          badgeImagePath,
          60 * 60,
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = challenge;
        _activeChallengeImageUrl = signedUrl;
        _activeBadgeImageUrl = badgeSignedUrl;
        _isLoadingChallenge = false;
      });

      // Load the signed-in user's status for this active challenge
      // so the UI can immediately show Pending / Completed instead
      // of still looking like another upload is available.
      await _loadCurrentSubmissionStatus();
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = null;
        _activeChallengeImageUrl = null;
        _activeBadgeImageUrl = null;
        _isLoadingChallenge = false;
        _challengeLoadError =
        'Unable to load Mini Challenge: $e';
      });
    }
  }

  // ============================================================
  // LOAD CURRENT USER SUBMISSION STATUS
  // ============================================================

  Future<void> _refreshSubmissionStatusAfterEntry() async {
    // Give Supabase Auth a short moment to restore the saved session,
    // then check again. This does not replace the normal first load.
    for (int attempt = 0; attempt < 6; attempt++) {
      if (!mounted) {
        return;
      }

      if (_hasActiveChallenge &&
          DatabaseLink.client.auth.currentUser != null) {
        await _loadCurrentSubmissionStatus();
        return;
      }

      await Future<void>.delayed(
        const Duration(
          milliseconds: 250,
        ),
      );
    }
  }

  Future<void> _loadCurrentSubmissionStatus() async {
    if (!_hasActiveChallenge) {
      if (mounted) {
        setState(() {
          _currentSubmissionStatus = null;
          _isLoadingSubmissionStatus = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingSubmissionStatus = true;
      });
    }

    try {
      // --------------------------------------------------------
      // Wait briefly for Supabase to restore the signed-in user.
      //
      // Previously, if currentUser was still null for a moment when
      // the page first opened, the UI immediately assumed there was
      // no previous submission and kept showing Start Hunt.
      // --------------------------------------------------------
      var user =
          DatabaseLink.client.auth.currentUser;

      for (int attempt = 0;
      attempt < 8 && user == null;
      attempt++) {
        await Future<void>.delayed(
          const Duration(
            milliseconds: 200,
          ),
        );

        user =
            DatabaseLink.client.auth.currentUser;
      }

      if (user == null) {
        if (!mounted) {
          return;
        }

        setState(() {
          _currentSubmissionStatus = null;
          _isLoadingSubmissionStatus = false;
        });

        debugPrint(
          'Mini Challenge status check skipped: no signed-in user available.',
        );

        return;
      }

      // --------------------------------------------------------
      // Load every submission for THIS user + THIS active challenge.
      //
      // Priority:
      // approved > pending > rejected > none
      //
      // This means an old approved row can never be hidden by a later
      // rejected row. Once approved, the reward is permanently claimed.
      // --------------------------------------------------------
      final List<dynamic> existing =
      await DatabaseLink.client
          .from('mini_challenge_submissions')
          .select(
        'id, user_id, challenge_id, status, points, created_at',
      )
          .eq(
        'user_id',
        user.id,
      )
          .eq(
        'challenge_id',
        _challengeId,
      )
          .order(
        'created_at',
        ascending: false,
      );

      debugPrint(
        'Mini Challenge status rows for ${user.id} / $_challengeId: $existing',
      );

      bool hasApproved = false;
      bool hasPending = false;
      bool hasRejected = false;

      for (final dynamic raw in existing) {
        final Map<String, dynamic> row =
        Map<String, dynamic>.from(
          raw as Map,
        );

        final String status =
            row['status']
                ?.toString()
                .trim()
                .toLowerCase() ??
                '';

        if (status == 'approved') {
          hasApproved = true;
        } else if (status == 'pending') {
          hasPending = true;
        } else if (status == 'rejected') {
          hasRejected = true;
        }
      }

      String? resolvedStatus;

      if (hasApproved) {
        resolvedStatus = 'approved';
      } else if (hasPending) {
        resolvedStatus = 'pending';
      } else if (hasRejected) {
        resolvedStatus = 'rejected';
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _currentSubmissionStatus = resolvedStatus;
        _isLoadingSubmissionStatus = false;
      });

      debugPrint(
        'Mini Challenge resolved status: $_currentSubmissionStatus',
      );
    } catch (e) {
      debugPrint(
        'Unable to load Mini Challenge submission status: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        // UI falls back safely. The original checks inside
        // _startHunt() and _submitChallengePhoto() remain unchanged
        // and still prevent duplicate approved/pending submissions.
        _currentSubmissionStatus = null;
        _isLoadingSubmissionStatus = false;
      });
    }
  }

  bool get _hasPendingSubmission =>
      _currentSubmissionStatus == 'pending';

  bool get _hasApprovedSubmission =>
      _currentSubmissionStatus == 'approved';

  bool get _hasRejectedSubmission =>
      _currentSubmissionStatus == 'rejected';

  Future<void> _handleChallengeAction() async {
    if (_isPickingPhoto ||
        _isLoadingChallenge ||
        _isLoadingSubmissionStatus ||
        !_hasActiveChallenge) {
      return;
    }

    if (_hasPendingSubmission) {
      await _showPendingReviewDialog(
        alreadySubmitted: true,
      );
      return;
    }

    if (_hasApprovedSubmission) {
      await _showAlreadyCompletedDialog();
      return;
    }

    // No submission yet, or the latest result was rejected.
    await _startHunt();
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

  // Approved Mini Challenge button
  static const String _rewardClaimedButtonAsset =
      'assets/images/ky/reward_claimed.png';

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

    if (!mounted) {
      return;
    }

    // MiniChallengePage is opened from Game Hub.
    // After the user dismisses the Pending Review message,
    // close this page so the user returns to game_hub_page.dart.
    Navigator.of(context).pop();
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
    if (!mounted) {
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Reward',
      barrierColor: Colors.black.withValues(
        alpha: 0.72,
      ),
      transitionDuration: const Duration(
        milliseconds: 260,
      ),
      pageBuilder: (
          dialogContext,
          animation,
          secondaryAnimation,
          ) {
        return _ApprovedRewardDialog(
          badgeImageUrl: _activeBadgeImageUrl,
          points: _challengePoints,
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
                          'Admin will review your photo. Once approved, you earn the reward once and must wait for the next Mini Challenge.',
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

                                  _buildChallengeStatusCard(),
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

                          // CHALLENGE ACTION BUTTON
                          //
                          // UI now reflects the user's real submission
                          // status immediately:
                          // - no submission -> Start Hunt
                          // - rejected      -> Try Again
                          // - pending       -> Pending Review
                          // - approved      -> Reward Claimed image
                          Positioned(
                            left: 38,
                            right: 38,
                            top: 748,
                            height: 72,
                            child: GestureDetector(
                              onTap:
                              _isPickingPhoto ||
                                  _isLoadingChallenge ||
                                  _isLoadingSubmissionStatus ||
                                  !_hasActiveChallenge
                                  ? null
                                  : _handleChallengeAction,
                              behavior:
                              HitTestBehavior.opaque,
                              child: AnimatedOpacity(
                                duration:
                                const Duration(
                                  milliseconds: 150,
                                ),
                                opacity:
                                _isPickingPhoto ||
                                    _isLoadingChallenge ||
                                    _isLoadingSubmissionStatus ||
                                    !_hasActiveChallenge
                                    ? 0.55
                                    : 1.0,
                                child:
                                _buildChallengeActionButton(),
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

  Widget _buildChallengeStatusCard() {
    // ------------------------------------------------------------
    // FIRST-SCREEN REWARD STATUS
    //
    // The user can immediately see whether the reward for this
    // active Mini Challenge has already been earned.
    // ------------------------------------------------------------

    if (_isLoadingSubmissionStatus) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(
            alpha: 0.88,
          ),
          borderRadius: BorderRadius.circular(
            16,
          ),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Color(
                  0xFF1786E8,
                ),
              ),
            ),
            SizedBox(
              width: 10,
            ),
            Expanded(
              child: Text(
                'Checking your reward status...',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10.2,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: Color(
                    0xFF42527A,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_hasApprovedSubmission) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 11,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: const Color(
            0xFFEAF8EF,
          ),
          borderRadius: BorderRadius.circular(
            16,
          ),
          border: Border.all(
            color: const Color(
              0xFFB8E7C7,
            ),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Color(
                  0xFFD8F4E1,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Color(
                  0xFF20A451,
                ),
                size: 23,
              ),
            ),
            const SizedBox(
              width: 9,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_challengePoints Points Earned!',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(
                        0xFF126B32,
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 1,
                  ),
                  const Text(
                    'You completed this challenge. Wait for the next Mini Challenge.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9.2,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: Color(
                        0xFF4D7659,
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

    if (_hasPendingSubmission) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 11,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: const Color(
            0xFFFFF6DB,
          ),
          borderRadius: BorderRadius.circular(
            16,
          ),
          border: Border.all(
            color: const Color(
              0xFFFFD56A,
            ),
          ),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 17,
              backgroundColor: Color(
                0xFFFFEDB8,
              ),
              child: Icon(
                Icons.hourglass_top_rounded,
                color: Color(
                  0xFFE6A100,
                ),
                size: 20,
              ),
            ),
            const SizedBox(
              width: 9,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_challengePoints Points Pending',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(
                        0xFF805800,
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 1,
                  ),
                  const Text(
                    'Your photo is waiting for admin review.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9.2,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: Color(
                        0xFF8A6A1A,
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

    if (_hasRejectedSubmission) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 11,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: const Color(
            0xFFFFF1EE,
          ),
          borderRadius: BorderRadius.circular(
            16,
          ),
          border: Border.all(
            color: const Color(
              0xFFFFC8BE,
            ),
          ),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 17,
              backgroundColor: Color(
                0xFFFFDED8,
              ),
              child: Icon(
                Icons.refresh_rounded,
                color: Color(
                  0xFFE45C48,
                ),
                size: 21,
              ),
            ),
            const SizedBox(
              width: 9,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    'Earn $_challengePoints Points',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(
                        0xFFA23A2B,
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 1,
                  ),
                  const Text(
                    'Previous submission was not approved. You can try again.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9.2,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: Color(
                        0xFF9A5A50,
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

    // No submission yet: show the reward amount together with the
    // original hint/location so the user knows what they can earn.
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(
          alpha: 0.82,
        ),
        borderRadius: BorderRadius.circular(
          16,
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.center,
        children: [
          const _MiniChallengeLocationIcon(),
          const SizedBox(
            width: 8,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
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
                    color: Color(
                      0xFF6B3412,
                    ),
                  ),
                ),
                if (_hasActiveChallenge) ...[
                  const SizedBox(
                    height: 4,
                  ),
                  Text(
                    'Reward: $_challengePoints points',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9.4,
                      fontWeight: FontWeight.w800,
                      color: Color(
                        0xFFE08A00,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildChallengeActionButton() {
    if (_isLoadingSubmissionStatus) {
      return Container(
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            30,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFF9CCAF4,
            ),
            width: 2,
          ),
        ),
        child:
        const SizedBox(
          width: 24,
          height: 24,
          child:
          CircularProgressIndicator(
            strokeWidth: 2.5,
            color:
            Color(
              0xFF0D79E8,
            ),
          ),
        ),
      );
    }

    if (_hasPendingSubmission) {
      return Container(
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFFFE7A8,
          ),
          borderRadius:
          BorderRadius.circular(
            30,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFE7A400,
            ),
            width: 3,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x22000000,
              ),
              blurRadius: 7,
              offset:
              Offset(
                0,
                4,
              ),
            ),
          ],
        ),
        child:
        const Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              Icons
                  .hourglass_top_rounded,
              color:
              Color(
                0xFF8A5B00,
              ),
              size: 27,
            ),
            SizedBox(
              width: 9,
            ),
            Text(
              'Pending Review',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                fontSize: 20,
                fontWeight:
                FontWeight.w800,
                color:
                Color(
                  0xFF7A4D00,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_hasApprovedSubmission) {
      return Image.asset(
        _rewardClaimedButtonAsset,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) {
          return Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(
                0xFF36D38B,
              ),
              borderRadius: BorderRadius.circular(
                30,
              ),
              border: Border.all(
                color: const Color(
                  0xFF13824F,
                ),
                width: 3,
              ),
            ),
            child: const Row(
              mainAxisAlignment:
              MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                SizedBox(
                  width: 9,
                ),
                Text(
                  'Reward Claimed',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    if (_hasRejectedSubmission) {
      return Container(
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFFFB20F,
          ),
          borderRadius:
          BorderRadius.circular(
            30,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFE48A00,
            ),
            width: 3,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x22000000,
              ),
              blurRadius: 7,
              offset:
              Offset(
                0,
                4,
              ),
            ),
          ],
        ),
        child:
        const Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              Icons
                  .refresh_rounded,
              color:
              Color(
                0xFF6A3500,
              ),
              size: 28,
            ),
            SizedBox(
              width: 8,
            ),
            Text(
              'Try Again  ›',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                fontSize: 22,
                fontWeight:
                FontWeight.w800,
                color:
                Color(
                  0xFF6A3500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Original Start Hunt artwork remains unchanged for users who
    // have never submitted this active challenge.
    return Image.asset(
      _startButtonAsset,
      fit: BoxFit.contain,
      errorBuilder:
          (_, __, ___) {
        return Container(
          alignment:
          Alignment.center,
          decoration:
          BoxDecoration(
            color:
            const Color(
              0xFFFFB20F,
            ),
            borderRadius:
            BorderRadius.circular(
              30,
            ),
            border:
            Border.all(
              color:
              const Color(
                0xFFE48A00,
              ),
              width: 3,
            ),
          ),
          child:
          const Text(
            'Start Hunt  ›',
            style:
            TextStyle(
              fontFamily:
              'Poppins',
              fontSize: 25,
              fontWeight:
              FontWeight.w800,
              color:
              Color(
                0xFF6A3500,
              ),
            ),
          ),
        );
      },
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

class _ApprovedRewardDialog extends StatefulWidget {
  const _ApprovedRewardDialog({
    required this.badgeImageUrl,
    required this.points,
  });

  final String? badgeImageUrl;
  final int points;

  @override
  State<_ApprovedRewardDialog> createState() =>
      _ApprovedRewardDialogState();
}

class _ApprovedRewardDialogState
    extends State<_ApprovedRewardDialog>
    with TickerProviderStateMixin {
  static const Color _blue = Color(0xFF1D8CF8);
  static const Color _gold = Color(0xFFFFBE2E);

  late final ConfettiController _confettiController;
  late final AnimationController _entranceController;
  late final AnimationController _glowController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();

    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);

    _scaleAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(
        0.0,
        0.55,
        curve: Curves.easeOut,
      ),
    );

    _glowAnimation = Tween<double>(
      begin: 0.25,
      end: 0.62,
    ).animate(
      CurvedAnimation(
        parent: _glowController,
        curve: Curves.easeInOut,
      ),
    );

    _entranceController.forward();

    Future<void>.delayed(
      const Duration(milliseconds: 160),
          () {
        if (mounted) {
          _confettiController.play();
        }
      },
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _entranceController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);

    final double badgeSize =
    (screen.width * 0.52).clamp(170.0, 230.0);

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConfettiWidget(
                    confettiController: _confettiController,
                    blastDirectionality:
                    BlastDirectionality.explosive,
                    emissionFrequency: 0.045,
                    numberOfParticles: 22,
                    maxBlastForce: 24,
                    minBlastForce: 10,
                    gravity: 0.24,
                    shouldLoop: false,
                    colors: const [
                      Color(0xFFFFC83D),
                      Color(0xFF1D8CF8),
                      Color(0xFFFF6E6E),
                      Color(0xFF44C77D),
                      Colors.white,
                    ],
                  ),
                ),
              ),
            ),

            FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).pop();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 34,
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      24,
                      28,
                      24,
                      24,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFEFB),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: const Color(0xFFFFE4A0),
                        width: 1.4,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x3D000000),
                          blurRadius: 30,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _glowAnimation,
                          builder: (context, child) {
                            return Container(
                              width: badgeSize,
                              height: badgeSize,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const RadialGradient(
                                  colors: [
                                    Color(0xFFFFF7D8),
                                    Color(0xFFFFE8A0),
                                    Color(0x00FFFFFF),
                                  ],
                                  stops: [0.0, 0.62, 1.0],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _gold.withValues(
                                      alpha:
                                      _glowAnimation.value,
                                    ),
                                    blurRadius: 34,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: child,
                            );
                          },
                          child: _buildBadgeImage(),
                        ),

                        const SizedBox(height: 22),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4D1),
                            borderRadius:
                            BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFFFDF78),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x18000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFF3A900),
                                size: 27,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '+${widget.points}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF8A5700),
                                  height: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeImage() {
    final String url =
        widget.badgeImageUrl?.trim() ?? '';

    if (url.isEmpty) {
      return Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.workspace_premium_rounded,
          size: 92,
          color: Color(0xFFFFB82E),
        ),
      );
    }

    return ClipOval(
      child: Container(
        color: Colors.white,
        child: Image.network(
          url,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.contain,
          loadingBuilder: (
              context,
              child,
              progress,
              ) {
            if (progress == null) {
              return child;
            }

            return const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: _blue,
              ),
            );
          },
          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            return const Center(
              child: Icon(
                Icons.workspace_premium_rounded,
                size: 92,
                color: Color(0xFFFFB82E),
              ),
            );
          },
        ),
      ),
    );
  }
}

