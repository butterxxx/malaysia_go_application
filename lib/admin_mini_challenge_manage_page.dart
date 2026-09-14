import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'admin_mini_challenge_history_page.dart';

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
  static const Color _red = Color(0xFFD64545);
  static const Color _gold = Color(0xFFE6A100);

  // OpenStreetMap location search uses the public Photon API.
  // No API key, terminal setup or extra package is required.

  // Existing Storage bucket.
  static const String _referenceBucket =
      'mini-challenge-reference';

  // Image validation.
  static const int _challengePhotoMaxBytes =
      10 * 1024 * 1024;

  static const int _badgeImageMaxBytes =
      5 * 1024 * 1024;

  static const Set<String> _allowedImageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  // Keys used to automatically scroll to the first invalid field.
  final GlobalKey _challengePhotoFieldKey = GlobalKey();
  final GlobalKey _challengeCodeFieldKey = GlobalKey();
  final GlobalKey _titleFieldKey = GlobalKey();
  final GlobalKey _locationFieldKey = GlobalKey();
  final GlobalKey _pointsFieldKey = GlobalKey();
  final GlobalKey _badgeImageFieldKey = GlobalKey();
  final GlobalKey _badgeNameFieldKey = GlobalKey();

  final ImagePicker _picker =
  ImagePicker();

  final TextEditingController _challengeCodeController =
  TextEditingController();

  final TextEditingController _titleController =
  TextEditingController();

  final TextEditingController _locationController =
  TextEditingController();

  final TextEditingController _pointsController =
  TextEditingController(
    text: '10',
  );

  final TextEditingController _badgeNameController =
  TextEditingController();

  bool _isLoading = true;
  bool _isPublishing = false;
  bool _isDeactivating = false;
  bool _isLoadingChallengeCode = false;

  String? _latestChallengeCode;
  String _nextChallengeCode = 'heritage_building_01';

  bool _isPickingChallengeImage = false;
  bool _isPickingBadgeImage = false;

  bool _isSearchingLocation = false;
  bool _isLoadingPlaceDetails = false;

  String? _errorMessage;
  String? _challengeCodeDbError;
  String? _challengePhotoError;
  String? _badgeImageError;
  String? _locationSelectionError;

  Map<String, dynamic>? _activeChallenge;

  String? _activeImageSignedUrl;
  String? _activeBadgeSignedUrl;

  Uint8List? _newImageBytes;
  String? _newImageName;

  Uint8List? _newBadgeBytes;
  String? _newBadgeName;

  Timer? _locationDebounce;

  int _autocompleteRequestSerial = 0;

  List<_PhotonPlacePrediction> _locationPredictions = [];

  _SelectedPhotonPlace? _selectedLocation;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadActiveChallenge(),
      _loadChallengeCodeSequence(
        forceFill: true,
      ),
    ]);
  }

  Future<void> _refreshPageData() async {
    await Future.wait([
      _loadActiveChallenge(),
      _loadChallengeCodeSequence(),
    ]);
  }

  Future<void> _loadChallengeCodeSequence({
    bool forceFill = false,
  }) async {
    if (mounted) {
      setState(() {
        _isLoadingChallengeCode = true;
      });
    }

    try {
      final List<dynamic> rows =
      await DatabaseLink.client
          .from('mini_challenges')
          .select('challenge_code');

      int largestNumber = 0;
      String? largestCode;

      final RegExp pattern = RegExp(
        r'^heritage_building_(\d+)$',
      );

      for (final dynamic raw in rows) {
        if (raw is! Map) {
          continue;
        }

        final String code =
            raw['challenge_code']
                ?.toString()
                .trim() ??
                '';

        final RegExpMatch? match =
        pattern.firstMatch(code);

        if (match == null) {
          continue;
        }

        final int? number =
        int.tryParse(
          match.group(1) ?? '',
        );

        if (number == null) {
          continue;
        }

        if (number > largestNumber) {
          largestNumber = number;
          largestCode = code;
        }
      }

      final String nextCode =
          'heritage_building_${(largestNumber + 1).toString().padLeft(2, '0')}';

      if (!mounted) {
        return;
      }

      final bool shouldFill =
          forceFill ||
              _challengeCodeController.text.trim().isEmpty;

      setState(() {
        _latestChallengeCode = largestCode;
        _nextChallengeCode = nextCode;
        _isLoadingChallengeCode = false;

        if (shouldFill) {
          _challengeCodeController.text = nextCode;
          _challengeCodeController.selection =
              TextSelection.collapsed(
                offset: nextCode.length,
              );
        }
      });
    } catch (e, stackTrace) {
      debugPrint(
        'LOAD CHALLENGE CODE SEQUENCE ERROR: $e',
      );
      debugPrint(
        'LOAD CHALLENGE CODE SEQUENCE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingChallengeCode = false;
      });
    }
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();

    _challengeCodeController.dispose();
    _titleController.dispose();
    _locationController.dispose();
    _pointsController.dispose();
    _badgeNameController.dispose();

    super.dispose();
  }

  // ============================================================
  // CURRENT ACTIVE CHALLENGE
  // ============================================================

  Future<void> _loadActiveChallenge() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final List<dynamic> raw =
      await DatabaseLink.client
          .from('mini_challenges')
          .select(
        'id, challenge_code, title, location_name, location_address, '
            'latitude, longitude, place_id, points, badge_name, '
            'badge_image_path, image_path, active, created_at',
      )
          .eq(
        'active',
        true,
      )
          .order(
        'created_at',
        ascending: false,
      )
          .limit(1);

      Map<String, dynamic>? active;

      if (raw.isNotEmpty) {
        active =
        Map<String, dynamic>.from(
          raw.first as Map,
        );
      }

      String? challengeImageUrl;
      String? badgeImageUrl;

      final String challengeImagePath =
          active?['image_path']
              ?.toString()
              .trim() ??
              '';

      final String badgeImagePath =
          active?['badge_image_path']
              ?.toString()
              .trim() ??
              '';

      if (challengeImagePath.isNotEmpty) {
        try {
          challengeImageUrl =
          await DatabaseLink.client.storage
              .from(
            _referenceBucket,
          )
              .createSignedUrl(
            challengeImagePath,
            60 * 60,
          );
        } catch (e) {
          debugPrint(
            'ACTIVE CHALLENGE IMAGE URL ERROR: $e',
          );
        }
      }

      if (badgeImagePath.isNotEmpty) {
        try {
          badgeImageUrl =
          await DatabaseLink.client.storage
              .from(
            _referenceBucket,
          )
              .createSignedUrl(
            badgeImagePath,
            60 * 60,
          );
        } catch (e) {
          debugPrint(
            'ACTIVE BADGE IMAGE URL ERROR: $e',
          );
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = active;
        _activeImageSignedUrl =
            challengeImageUrl;
        _activeBadgeSignedUrl =
            badgeImageUrl;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'LOAD ACTIVE MINI CHALLENGE ERROR: $e',
      );
      debugPrint(
        'LOAD ACTIVE MINI CHALLENGE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage =
        'Unable to load the active challenge.';
      });
    }
  }

  // ============================================================
  // DEACTIVATE ACTIVE CHALLENGE
  // ============================================================

  Future<void> _deactivateActiveChallenge() async {
    if (_isDeactivating ||
        _isPublishing ||
        _activeChallenge == null) {
      return;
    }

    final Map<String, dynamic> challenge =
    _activeChallenge!;

    final dynamic rawId =
    challenge['id'];

    final String challengeTitle =
        challenge['title']
            ?.toString()
            .trim() ??
            'this challenge';

    if (rawId == null) {
      _showMessage(
        'Unable to identify the active challenge.',
        error: true,
      );
      return;
    }

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          const EdgeInsets.symmetric(
            horizontal: 28,
          ),
          child: Container(
            width: double.infinity,
            constraints:
            const BoxConstraints(
              maxWidth: 430,
            ),
            padding:
            const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              18,
            ),
            decoration:
            BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(
                22,
              ),
              border: Border.all(
                color: _border,
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x18000000,
                  ),
                  blurRadius: 22,
                  offset:
                  Offset(
                    0,
                    10,
                  ),
                ),
              ],
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration:
                      const BoxDecoration(
                        color:
                        Color(
                          0xFFFFECEC,
                        ),
                        shape:
                        BoxShape.circle,
                      ),
                      child:
                      const Icon(
                        Icons
                            .pause_circle_outline_rounded,
                        color: _red,
                        size: 23,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    const Expanded(
                      child: Text(
                        'Deactivate Challenge?',
                        style:
                        TextStyle(
                          fontFamily:
                          'Poppins',
                          color: _navy,
                          fontSize: 17,
                          fontWeight:
                          FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 14,
                ),
                Text(
                  '"$challengeTitle" will no longer be visible to users as the active Mini Challenge.',
                  style:
                  const TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize: 11,
                    height: 1.5,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                const Text(
                  'The challenge record, submissions, points and earned badges will not be deleted.',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize: 10.5,
                    height: 1.45,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child:
                        OutlinedButton(
                          onPressed:
                              () {
                            Navigator.pop(
                              dialogContext,
                              false,
                            );
                          },
                          style:
                          OutlinedButton.styleFrom(
                            foregroundColor:
                            _navy,
                            side:
                            const BorderSide(
                              color:
                              _border,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                          ),
                          child:
                          const Text(
                            'Cancel',
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize:
                              11.5,
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child:
                        ElevatedButton(
                          onPressed:
                              () {
                            Navigator.pop(
                              dialogContext,
                              true,
                            );
                          },
                          style:
                          ElevatedButton.styleFrom(
                            backgroundColor:
                            _red,
                            foregroundColor:
                            Colors.white,
                            elevation: 0,
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                          ),
                          child:
                          const Text(
                            'Deactivate',
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize:
                              11.5,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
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

    if (confirmed != true ||
        !mounted) {
      return;
    }

    setState(() {
      _isDeactivating = true;
    });

    try {
      await DatabaseLink.client
          .from('mini_challenges')
          .update({
        'active': false,
        'deactivated_at':
        DateTime.now().toUtc().toIso8601String(),
      }).eq(
        'id',
        rawId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _activeChallenge = null;
        _activeImageSignedUrl = null;
        _activeBadgeSignedUrl = null;
      });

      await _loadActiveChallenge();
      await _loadChallengeCodeSequence();

      if (!mounted) {
        return;
      }

      await _showAdminSuccessDialog(
        title: 'Challenge Deactivated',
        message:
        'This Mini Challenge is no longer visible to users, but its records and rewards are still safely kept.',
        primaryLabel: 'Challenge',
        primaryValue: challengeTitle,
      );
    } catch (e, stackTrace) {
      debugPrint(
        'DEACTIVATE MINI CHALLENGE ERROR: $e',
      );
      debugPrint(
        'DEACTIVATE MINI CHALLENGE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to deactivate the challenge.',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeactivating = false;
        });
      }
    }
  }

  // ============================================================
  // IMAGE VALIDATION
  // ============================================================

  String? _validatePickedImage({
    required XFile image,
    required Uint8List bytes,
    required int maxBytes,
    required String label,
  }) {
    final String extension =
    _fileExtension(
      image.name,
    );

    if (!_allowedImageExtensions.contains(
      extension,
    )) {
      return '$label must be JPG, JPEG, PNG or WebP.';
    }

    if (bytes.isEmpty) {
      return '$label is empty or unreadable.';
    }

    if (bytes.lengthInBytes > maxBytes) {
      final int maxMb =
          maxBytes ~/ (1024 * 1024);

      return '$label must be $maxMb MB or smaller.';
    }

    return null;
  }

  String _fileExtension(
      String fileName,
      ) {
    final int dot =
    fileName.lastIndexOf('.');

    if (dot == -1 ||
        dot == fileName.length - 1) {
      return '';
    }

    return fileName
        .substring(
      dot + 1,
    )
        .toLowerCase();
  }

  String _safeFileName(
      String name,
      ) {
    return name.replaceAll(
      RegExp(
        r'[^a-zA-Z0-9._-]',
      ),
      '_',
    );
  }

  // ============================================================
  // CHALLENGE PHOTO
  // ============================================================

  Future<void> _pickChallengeImage() async {
    if (_isPickingChallengeImage ||
        _isPublishing) {
      return;
    }

    setState(() {
      _isPickingChallengeImage = true;
      _challengePhotoError = null;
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

      final String? validationError =
      _validatePickedImage(
        image: image,
        bytes: bytes,
        maxBytes:
        _challengePhotoMaxBytes,
        label: 'Challenge photo',
      );

      if (!mounted) {
        return;
      }

      if (validationError != null) {
        setState(() {
          _newImageBytes = null;
          _newImageName = null;
          _challengePhotoError =
              validationError;
        });

        return;
      }

      setState(() {
        _newImageBytes = bytes;
        _newImageName = image.name;
        _challengePhotoError = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _challengePhotoError =
        'Unable to read the selected challenge photo.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPickingChallengeImage = false;
        });
      }
    }
  }

  void _removeChallengeImage() {
    setState(() {
      _newImageBytes = null;
      _newImageName = null;
      _challengePhotoError =
      'Challenge photo is required.';
    });
  }

  // ============================================================
  // BADGE IMAGE
  // ============================================================

  Future<void> _pickBadgeImage() async {
    if (_isPickingBadgeImage ||
        _isPublishing) {
      return;
    }

    setState(() {
      _isPickingBadgeImage = true;
      _badgeImageError = null;
    });

    try {
      final XFile? image =
      await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
        maxWidth: 1200,
      );

      if (image == null) {
        return;
      }

      final Uint8List bytes =
      await image.readAsBytes();

      final String? validationError =
      _validatePickedImage(
        image: image,
        bytes: bytes,
        maxBytes:
        _badgeImageMaxBytes,
        label: 'Badge image',
      );

      if (!mounted) {
        return;
      }

      if (validationError != null) {
        setState(() {
          _newBadgeBytes = null;
          _newBadgeName = null;
          _badgeImageError =
              validationError;
        });

        return;
      }

      setState(() {
        _newBadgeBytes = bytes;
        _newBadgeName = image.name;
        _badgeImageError = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _badgeImageError =
        'Unable to read the selected badge image.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPickingBadgeImage = false;
        });
      }
    }
  }

  void _removeBadgeImage() {
    setState(() {
      _newBadgeBytes = null;
      _newBadgeName = null;
      _badgeImageError =
      'Badge image is required.';
    });
  }

  // ============================================================
  // OPENSTREETMAP / PHOTON AUTOCOMPLETE
  //
  // Direct client version:
  // Flutter -> photon.komoot.io -> OpenStreetMap data
  //
  // No API key, Supabase Edge Function, terminal command,
  // package installation or billing setup is required.
  // ============================================================

  void _onLocationChanged(
      String value,
      ) {
    _locationDebounce?.cancel();

    final String query =
    value.trim();

    final bool stillMatchesSelected =
        _selectedLocation != null &&
            (query ==
                _selectedLocation!
                    .displayName ||
                query ==
                    _selectedLocation!
                        .formattedAddress);

    if (!stillMatchesSelected) {
      _selectedLocation = null;
    }

    _locationSelectionError = null;

    final int requestSerial =
    ++_autocompleteRequestSerial;

    if (query.length < 3) {
      setState(() {
        _isSearchingLocation = false;
        _locationPredictions = [];
      });

      return;
    }

    setState(() {
      _isSearchingLocation = true;
      _locationPredictions = [];
    });

    // Search-as-you-type, but debounced so we do not send a request
    // for every single keystroke.
    _locationDebounce =
        Timer(
          const Duration(
            milliseconds: 650,
          ),
              () {
            _loadPhotonPredictions(
              query: query,
              requestSerial:
              requestSerial,
            );
          },
        );
  }

  Future<Map<String, dynamic>> _getJson(
      Uri uri,
      ) async {
    final HttpClient client =
    HttpClient();

    try {
      final HttpClientRequest request =
      await client
          .getUrl(
        uri,
      )
          .timeout(
        const Duration(
          seconds: 12,
        ),
      );

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json',
      );

      // Identifies the app politely to the public service.
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'MalaysiaGO/1.0',
      );

      final HttpClientResponse response =
      await request
          .close()
          .timeout(
        const Duration(
          seconds: 12,
        ),
      );

      final String rawText =
      await response
          .transform(
        utf8.decoder,
      )
          .join();

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw Exception(
          'Location search returned HTTP ${response.statusCode}.',
        );
      }

      if (rawText.trim().isEmpty) {
        return {};
      }

      final dynamic decoded =
      jsonDecode(
        rawText,
      );

      if (decoded is! Map) {
        throw Exception(
          'Invalid location search response.',
        );
      }

      return Map<String, dynamic>.from(
        decoded,
      );
    } finally {
      client.close(
        force: true,
      );
    }
  }

  Future<void> _loadPhotonPredictions({
    required String query,
    required int requestSerial,
  }) async {
    try {
      final Uri uri =
      Uri.https(
        'photon.komoot.io',
        '/api/',
        {
          'q': query,
          'limit': '5',
          'lang': 'en',
          'countrycode': 'MY',
        },
      );

      final Map<String, dynamic> payload =
      await _getJson(
        uri,
      );

      if (!mounted ||
          requestSerial !=
              _autocompleteRequestSerial) {
        return;
      }

      final dynamic rawFeatures =
      payload['features'];

      final List<_PhotonPlacePrediction>
      predictions = [];

      if (rawFeatures is List) {
        for (final dynamic raw
        in rawFeatures) {
          if (raw is! Map) {
            continue;
          }

          final prediction =
          _PhotonPlacePrediction.fromGeoJson(
            Map<String, dynamic>.from(
              raw,
            ),
          );

          if (prediction.displayName
              .isNotEmpty &&
              prediction.latitude != null &&
              prediction.longitude != null) {
            predictions.add(
              prediction,
            );
          }

          if (predictions.length >= 5) {
            break;
          }
        }
      }

      setState(() {
        _isSearchingLocation = false;
        _locationPredictions =
            predictions;

        if (predictions.isEmpty) {
          _locationSelectionError =
          'No matching Malaysian location found. Try a more specific name.';
        } else {
          _locationSelectionError =
          null;
        }
      });
    } catch (e, stackTrace) {
      debugPrint(
        'PHOTON LOCATION SEARCH ERROR: $e',
      );
      debugPrint(
        'PHOTON LOCATION SEARCH STACK: $stackTrace',
      );

      if (!mounted ||
          requestSerial !=
              _autocompleteRequestSerial) {
        return;
      }

      setState(() {
        _isSearchingLocation = false;
        _locationPredictions = [];
        _locationSelectionError =
        'Unable to search locations. Check your internet connection and try again.';
      });
    }
  }

  Future<void> _selectPlacePrediction(
      _PhotonPlacePrediction prediction,
      ) async {
    _locationDebounce?.cancel();

    setState(() {
      _selectedLocation =
          _SelectedPhotonPlace(
            placeId:
            prediction.placeId,
            displayName:
            prediction.displayName,
            formattedAddress:
            prediction.formattedAddress,
            latitude:
            prediction.latitude,
            longitude:
            prediction.longitude,
          );

      _locationController.text =
          prediction.displayName;

      _locationController.selection =
          TextSelection.collapsed(
            offset:
            _locationController.text.length,
          );

      _locationSelectionError =
      null;
      _locationPredictions =
      [];
    });

    _formKey.currentState
        ?.validate();
  }

  void _clearSelectedLocation() {
    _locationDebounce?.cancel();

    setState(() {
      _selectedLocation = null;
      _locationController.clear();
      _locationPredictions = [];
      _locationSelectionError = null;
      ++_autocompleteRequestSerial;
    });

    _formKey.currentState
        ?.validate();
  }

  // ============================================================
  // FIELD VALIDATORS
  // ============================================================

  String? _validateChallengeCode(
      String? value,
      ) {
    final String code =
        value?.trim() ?? '';

    if (code.isEmpty) {
      return 'Challenge code is required.';
    }

    if (code.length < 3) {
      return 'Use at least 3 characters.';
    }

    if (code.length > 50) {
      return 'Maximum 50 characters.';
    }

    if (!RegExp(
      r'^[a-z0-9][a-z0-9_-]*$',
    ).hasMatch(code)) {
      return 'Use lowercase letters, numbers, _ or - only.';
    }

    if (!RegExp(r'[a-z]').hasMatch(code)) {
      return 'Challenge code must contain at least one letter.';
    }

    if (_challengeCodeDbError != null) {
      return _challengeCodeDbError;
    }

    return null;
  }

  String? _validateTitle(
      String? value,
      ) {
    final String title =
        value?.trim() ?? '';

    if (title.isEmpty) {
      return 'Challenge title is required.';
    }

    if (title.length < 3) {
      return 'Title must be at least 3 characters.';
    }

    if (title.length > 80) {
      return 'Maximum 80 characters.';
    }

    if (RegExp(r'^\d+$').hasMatch(title)) {
      return 'Challenge title cannot contain numbers only.';
    }

    if (!RegExp(r'[A-Za-z]').hasMatch(title)) {
      return 'Challenge title must contain at least one letter.';
    }

    return null;
  }

  String? _validateLocation(
      String? value,
      ) {
    if ((value?.trim() ?? '').isEmpty) {
      return 'Location is required.';
    }

    if (_selectedLocation == null) {
      return 'Select a valid location from the suggestions.';
    }

    if (_selectedLocation!.placeId.isEmpty) {
      return 'Selected location has no valid place ID.';
    }

    if (_selectedLocation!.latitude ==
        null ||
        _selectedLocation!.longitude ==
            null) {
      return 'Selected place has no valid coordinates.';
    }

    return null;
  }

  String? _validatePoints(
      String? value,
      ) {
    final String raw =
        value?.trim() ?? '';

    if (raw.isEmpty) {
      return 'Points are required.';
    }

    final int? points =
    int.tryParse(
      raw,
    );

    if (points == null) {
      return 'Enter a whole number.';
    }

    if (points < 1 ||
        points > 100) {
      return 'Points must be between 1 and 100.';
    }

    return null;
  }

  String? _validateBadgeName(
      String? value,
      ) {
    final String name =
        value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Badge name is required.';
    }

    if (name.length < 2) {
      return 'Badge name must be at least 2 characters.';
    }

    if (name.length > 40) {
      return 'Maximum 40 characters.';
    }

    if (!RegExp(r'^[A-Za-z ]+$').hasMatch(name)) {
      return 'Badge name can contain letters and spaces only.';
    }

    return null;
  }

  Future<bool> _validateUniqueChallengeCode(
      String code,
      ) async {
    try {
      final List<dynamic> rows =
      await DatabaseLink.client
          .from(
        'mini_challenges',
      )
          .select(
        'id',
      )
          .eq(
        'challenge_code',
        code,
      )
          .limit(1);

      if (rows.isNotEmpty) {
        if (mounted) {
          setState(() {
            _challengeCodeDbError =
            'This challenge code already exists.';
          });

          _formKey.currentState
              ?.validate();
        }

        return false;
      }

      return true;
    } catch (e) {
      // Database UNIQUE constraint remains the final protection.
      debugPrint(
        'CHALLENGE CODE UNIQUE CHECK ERROR: $e',
      );

      return true;
    }
  }

  bool _validateImages() {
    bool valid = true;

    setState(() {
      if (_newImageBytes == null) {
        _challengePhotoError =
        'Challenge photo is required.';
        valid = false;
      } else {
        _challengePhotoError = null;
      }

      if (_newBadgeBytes == null) {
        _badgeImageError =
        'Badge image is required.';
        valid = false;
      } else {
        _badgeImageError = null;
      }
    });

    return valid;
  }

  bool _isChallengeCodeInvalid() {
    return _validateChallengeCode(
      _challengeCodeController.text,
    ) !=
        null;
  }

  bool _isTitleInvalid() {
    return _validateTitle(
      _titleController.text,
    ) !=
        null;
  }

  bool _isLocationInvalid() {
    return _validateLocation(
      _locationController.text,
    ) !=
        null;
  }

  bool _isPointsInvalid() {
    return _validatePoints(
      _pointsController.text,
    ) !=
        null;
  }

  bool _isBadgeNameInvalid() {
    return _validateBadgeName(
      _badgeNameController.text,
    ) !=
        null;
  }

  Future<void> _scrollToField(
      GlobalKey key,
      ) async {
    await Future<void>.delayed(
      const Duration(
        milliseconds: 80,
      ),
    );

    if (!mounted) {
      return;
    }

    final BuildContext? fieldContext =
        key.currentContext;

    if (fieldContext == null) {
      return;
    }

    await Scrollable.ensureVisible(
      fieldContext,
      duration:
      const Duration(
        milliseconds: 450,
      ),
      curve:
      Curves.easeInOutCubic,
      alignment:
      0.16,
      alignmentPolicy:
      ScrollPositionAlignmentPolicy.explicit,
    );
  }

  Future<void> _scrollToFirstInvalidField() async {
    GlobalKey? targetKey;

    // Keep the same order as the form on screen.
    if (_newImageBytes == null ||
        _challengePhotoError != null) {
      targetKey =
          _challengePhotoFieldKey;
    } else if (_isChallengeCodeInvalid()) {
      targetKey =
          _challengeCodeFieldKey;
    } else if (_isTitleInvalid()) {
      targetKey =
          _titleFieldKey;
    } else if (_isLocationInvalid() ||
        _locationSelectionError != null) {
      targetKey =
          _locationFieldKey;
    } else if (_isPointsInvalid()) {
      targetKey =
          _pointsFieldKey;
    } else if (_newBadgeBytes == null ||
        _badgeImageError != null) {
      targetKey =
          _badgeImageFieldKey;
    } else if (_isBadgeNameInvalid()) {
      targetKey =
          _badgeNameFieldKey;
    }

    if (targetKey != null) {
      await _scrollToField(
        targetKey,
      );
    }
  }

  // ============================================================
  // PUBLISH
  // ============================================================

  Future<void> _publishNewChallenge() async {
    if (_isPublishing) {
      return;
    }

    FocusScope.of(context)
        .unfocus();

    setState(() {
      _challengeCodeDbError = null;
    });

    final bool formValid =
        _formKey.currentState
            ?.validate() ??
            false;

    final bool imagesValid =
    _validateImages();

    if (!formValid ||
        !imagesValid) {
      _showMessage(
        'Please correct the highlighted fields before publishing.',
        error: true,
      );

      await _scrollToFirstInvalidField();

      return;
    }

    final String challengeCode =
    _challengeCodeController.text.trim();

    final bool codeIsUnique =
    await _validateUniqueChallengeCode(
      challengeCode,
    );

    if (!codeIsUnique) {
      await _scrollToField(
        _challengeCodeFieldKey,
      );
      return;
    }

    final String title =
    _titleController.text.trim();

    final int points =
    int.parse(
      _pointsController.text.trim(),
    );

    final String badgeName =
    _badgeNameController.text.trim();

    final _SelectedPhotonPlace selectedLocation =
    _selectedLocation!;

    final dynamic previouslyActiveChallengeId =
    _activeChallenge?['id'];

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (
          dialogContext,
          ) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          const EdgeInsets.symmetric(
            horizontal: 28,
          ),
          child: Container(
            width: double.infinity,
            constraints:
            const BoxConstraints(
              maxWidth: 430,
            ),
            padding:
            const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              18,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              borderRadius:
              BorderRadius.circular(
                22,
              ),
              border:
              Border.all(
                color: _border,
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x18000000,
                  ),
                  blurRadius: 22,
                  offset:
                  Offset(
                    0,
                    10,
                  ),
                ),
              ],
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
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
                      const Icon(
                        Icons.publish_rounded,
                        color:
                        _primaryBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    const Expanded(
                      child: Text(
                        'Publish New Challenge',
                        style:
                        TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          _navy,
                          fontSize: 17,
                          fontWeight:
                          FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 18,
                ),
                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets.all(
                    13,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFF8FAFD,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      14,
                    ),
                    border:
                    Border.all(
                      color:
                      _border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      _ConfirmInfoRow(
                        icon:
                        Icons.star_rounded,
                        label:
                        'Reward',
                        value:
                        '+$points points',
                      ),
                      const SizedBox(
                        height: 10,
                      ),
                      _ConfirmInfoRow(
                        icon:
                        Icons.place_rounded,
                        label:
                        'Location',
                        value:
                        selectedLocation.displayName,
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 13,
                ),
                const Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color:
                      _greyText,
                      size: 17,
                    ),
                    SizedBox(
                      width: 7,
                    ),
                    Expanded(
                      child: Text(
                        'The current active challenge will become inactive after publishing.',
                        style:
                        TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          _greyText,
                          fontSize: 10.5,
                          height: 1.45,
                          fontWeight:
                          FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 20,
                ),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(
                              dialogContext,
                              false,
                            );
                          },
                          style:
                          OutlinedButton.styleFrom(
                            foregroundColor:
                            _navy,
                            side:
                            const BorderSide(
                              color:
                              _border,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                          ),
                          child:
                          const Text(
                            'Cancel',
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize: 11.5,
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(
                              dialogContext,
                              true,
                            );
                          },
                          style:
                          ElevatedButton.styleFrom(
                            backgroundColor:
                            _primaryBlue,
                            foregroundColor:
                            Colors.white,
                            elevation: 0,
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                          ),
                          child:
                          const Text(
                            'Publish',
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize: 11.5,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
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

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isPublishing = true;
    });

    String? challengePath;
    String? badgePath;

    try {
      final String timestamp =
      DateTime.now()
          .toUtc()
          .millisecondsSinceEpoch
          .toString();

      final String challengeFileName =
      _safeFileName(
        _newImageName ??
            'challenge.jpg',
      );

      final String badgeFileName =
      _safeFileName(
        _newBadgeName ??
            'badge.png',
      );

      challengePath =
      'reference/$challengeCode/'
          '$timestamp-$challengeFileName';

      badgePath =
      'badges/$challengeCode/'
          '$timestamp-$badgeFileName';

      await DatabaseLink.client.storage
          .from(
        _referenceBucket,
      )
          .uploadBinary(
        challengePath,
        _newImageBytes!,
        fileOptions:
        const FileOptions(
          upsert: false,
        ),
      );

      try {
        await DatabaseLink.client.storage
            .from(
          _referenceBucket,
        )
            .uploadBinary(
          badgePath,
          _newBadgeBytes!,
          fileOptions:
          const FileOptions(
            upsert: false,
          ),
        );
      } catch (_) {
        try {
          await DatabaseLink.client.storage
              .from(
            _referenceBucket,
          )
              .remove(
            [
              challengePath,
            ],
          );
        } catch (_) {}

        rethrow;
      }

      await DatabaseLink.client.rpc(
        'admin_publish_mini_challenge',
        params: {
          'p_challenge_code':
          challengeCode,
          'p_title':
          title,
          'p_location_name':
          selectedLocation
              .displayName,
          'p_location_address':
          selectedLocation
              .formattedAddress,
          'p_latitude':
          selectedLocation
              .latitude,
          'p_longitude':
          selectedLocation
              .longitude,
          'p_place_id':
          selectedLocation
              .placeId,
          'p_points':
          points,
          'p_badge_name':
          badgeName,
          'p_badge_image_path':
          badgePath,
          'p_image_path':
          challengePath,
        },
      );

      if (previouslyActiveChallengeId != null) {
        try {
          await DatabaseLink.client
              .from('mini_challenges')
              .update({
            'deactivated_at':
            DateTime.now().toUtc().toIso8601String(),
          }).eq(
            'id',
            previouslyActiveChallengeId,
          );
        } catch (e, stackTrace) {
          debugPrint(
            'STAMP PREVIOUS CHALLENGE DEACTIVATED TIME ERROR: $e',
          );
          debugPrint(
            'STAMP PREVIOUS CHALLENGE DEACTIVATED TIME STACK: $stackTrace',
          );
        }
      }

      if (!mounted) {
        return;
      }

      _clearForm();

      await _loadActiveChallenge();
      await _loadChallengeCodeSequence(
        forceFill: true,
      );

      if (!mounted) {
        return;
      }

      await _showAdminSuccessDialog(
        title: 'Challenge Published!',
        message:
        'Your new Mini Challenge is now active and visible to users.',
        primaryLabel: 'Reward',
        primaryValue: '+$points points',
        secondaryLabel: 'Badge',
        secondaryValue: badgeName,
      );
    } catch (e, stackTrace) {
      debugPrint(
        'PUBLISH MINI CHALLENGE ERROR: $e',
      );
      debugPrint(
        'PUBLISH MINI CHALLENGE STACK: $stackTrace',
      );

      final List<String> cleanup = [];

      if (challengePath != null) {
        cleanup.add(
          challengePath,
        );
      }

      if (badgePath != null) {
        cleanup.add(
          badgePath,
        );
      }

      if (cleanup.isNotEmpty) {
        try {
          await DatabaseLink.client.storage
              .from(
            _referenceBucket,
          )
              .remove(
            cleanup,
          );
        } catch (_) {}
      }

      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to publish the challenge. No new challenge was activated.',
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
    _locationDebounce?.cancel();

    _challengeCodeController.clear();
    _titleController.clear();
    _locationController.clear();
    _pointsController.text = '10';
    _badgeNameController.clear();

    setState(() {
      _newImageBytes = null;
      _newImageName = null;
      _newBadgeBytes = null;
      _newBadgeName = null;

      _challengePhotoError = null;
      _badgeImageError = null;
      _locationSelectionError = null;
      _challengeCodeDbError = null;

      _selectedLocation = null;
      _locationPredictions = [];

      ++_autocompleteRequestSerial;
    });

    _formKey.currentState
        ?.reset();
  }

  Future<void> _showAdminSuccessDialog({
    required String title,
    required String message,
    required String primaryLabel,
    required String primaryValue,
    String? secondaryLabel,
    String? secondaryValue,
  }) async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.58),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 24,
          ),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 430),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 142,
                  height: 118,
                  child: Image.asset(
                    'assets/images/ky/reminder_success.png',
                    fit: BoxFit.contain,
                    errorBuilder: (
                        context,
                        error,
                        stackTrace,
                        ) {
                      return const Icon(
                        Icons.check_circle_rounded,
                        size: 86,
                        color: Color(0xFF24B85A),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: _navy,
                    fontSize: 23,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Color(0xFF61708F),
                    fontSize: 11.5,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(
                    15,
                    13,
                    15,
                    13,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FD),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    children: [
                      _SuccessInfoRow(
                        label: primaryLabel,
                        value: primaryValue,
                      ),
                      if ((secondaryLabel?.trim().isNotEmpty ?? false) &&
                          (secondaryValue?.trim().isNotEmpty ?? false)) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(
                            height: 1,
                            color: Color(0xFFE7ECF4),
                          ),
                        ),
                        _SuccessInfoRow(
                          label: secondaryLabel!.trim(),
                          value: secondaryValue!.trim(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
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
              ? _red
              : _green,
          content:
          Text(
            message,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
            ),
          ),
        ),
      );
  }

  Future<void> _openChallengeHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminMiniChallengeHistoryPage(),
      ),
    );

    if (!mounted) {
      return;
    }

    await _refreshPageData();
  }

  // ============================================================
  // PAGE
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      _background,
      appBar:
      AppBar(
        backgroundColor:
        Colors.white,
        foregroundColor:
        _navy,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        centerTitle:
        true,
        title:
        const Text(
          'Manage Challenge',
          style:
          TextStyle(
            fontFamily:
            'Poppins',
            color:
            _navy,
            fontSize:
            20,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed:
            _isPublishing ||
                _isDeactivating
                ? null
                : _openChallengeHistory,
            icon:
            const Icon(
              Icons.history_rounded,
              size: 19,
            ),
            label:
            const Text(
              'History',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                fontSize:
                11.5,
                fontWeight:
                FontWeight.w700,
              ),
            ),
            style:
            TextButton.styleFrom(
              foregroundColor:
              _primaryBlue,
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                10,
              ),
            ),
          ),
          const SizedBox(
            width:
            4,
          ),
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
        _refreshPageData,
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
          child:
          Align(
            alignment:
            Alignment.topCenter,
            child:
            ConstrainedBox(
              constraints:
              const BoxConstraints(
                maxWidth:
                760,
              ),
              child:
              Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  _buildCurrentChallengeSection(),
                  const SizedBox(
                    height:
                    24,
                  ),
                  _buildNewChallengeSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child:
      Padding(
        padding:
        const EdgeInsets.all(
          24,
        ),
        child:
        Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            const Icon(
              Icons
                  .error_outline_rounded,
              size:
              48,
              color:
              _red,
            ),
            const SizedBox(
              height:
              12,
            ),
            Text(
              _errorMessage!,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                fontFamily:
                'Poppins',
                color:
                _greyText,
                height:
                1.45,
              ),
            ),
            const SizedBox(
              height:
              18,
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
    );
  }

  // ============================================================
  // ACTIVE CHALLENGE
  // ============================================================

  Widget _buildCurrentChallengeSection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child:
              Text(
                'Current Active Challenge',
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  _navy,
                  fontSize:
                  16,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
            if (_activeChallenge !=
                null)
              const _ActivePill(),
          ],
        ),
        const SizedBox(
          height:
          6,
        ),
        const Text(
          'This is the challenge currently visible to users.',
          style:
          TextStyle(
            fontFamily:
            'Poppins',
            color:
            _greyText,
            fontSize:
            11.2,
            height:
            1.4,
            fontWeight:
            FontWeight.w500,
          ),
        ),
        const SizedBox(
          height:
          12,
        ),
        if (_activeChallenge ==
            null)
          _buildNoActiveChallenge()
        else
          _buildActiveChallengeCard(),
      ],
    );
  }

  Widget _buildNoActiveChallenge() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        16,
        18,
        16,
        18,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        border:
        Border.all(
          color:
          _border,
        ),
      ),
      child:
      const Row(
        children: [
          Icon(
            Icons
                .photo_outlined,
            size:
            30,
            color:
            Color(
              0xFF9AA7BB,
            ),
          ),
          SizedBox(
            width:
            12,
          ),
          Expanded(
            child:
            Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'No active challenge',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _navy,
                    fontSize:
                    13,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
                SizedBox(
                  height:
                  3,
                ),
                Text(
                  'Publish your first Mini Challenge below.',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize:
                    10.5,
                  ),
                ),
              ],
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

    final String code =
        challenge['challenge_code']
            ?.toString() ??
            '';

    final String locationName =
        challenge['location_name']
            ?.toString() ??
            '';

    final String address =
        challenge['location_address']
            ?.toString() ??
            '';

    final int points =
    challenge['points'] is num
        ? (challenge['points']
    as num)
        .toInt()
        : 10;

    final String badgeName =
        challenge['badge_name']
            ?.toString() ??
            '';

    return Container(
      width:
      double.infinity,
      clipBehavior:
      Clip.antiAlias,
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        border:
        Border.all(
          color:
          _border,
        ),
        boxShadow:
        const [
          BoxShadow(
            color:
            Color(
              0x0D000000,
            ),
            blurRadius:
            10,
            offset:
            Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child:
      Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio:
            16 / 7.5,
            child:
            _activeImageSignedUrl ==
                null
                ? _imagePlaceholder()
                : Image.network(
              _activeImageSignedUrl!,
              fit:
              BoxFit.cover,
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
              15,
              13,
              15,
              15,
            ),
            child:
            Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style:
                  const TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _navy,
                    fontSize:
                    14.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
                if (code.isNotEmpty) ...[
                  const SizedBox(
                    height:
                    3,
                  ),
                  Text(
                    code,
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      _greyText,
                      fontSize:
                      9.7,
                      fontWeight:
                      FontWeight.w600,
                    ),
                  ),
                ],
                if (locationName
                    .isNotEmpty) ...[
                  const SizedBox(
                    height:
                    9,
                  ),
                  _InfoRow(
                    icon:
                    Icons.place_rounded,
                    text:
                    locationName,
                  ),
                ],
                if (address.isNotEmpty &&
                    address !=
                        locationName) ...[
                  const SizedBox(
                    height:
                    5,
                  ),
                  _InfoRow(
                    icon:
                    Icons.signpost_outlined,
                    text:
                    address,
                  ),
                ],
                const SizedBox(
                  height:
                  11,
                ),
                Wrap(
                  spacing:
                  8,
                  runSpacing:
                  8,
                  crossAxisAlignment:
                  WrapCrossAlignment.center,
                  children: [
                    _MiniInfoPill(
                      icon:
                      Icons.star_rounded,
                      label:
                      '+$points Points',
                      color:
                      _gold,
                    ),
                    if (badgeName
                        .isNotEmpty)
                      Row(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          if (_activeBadgeSignedUrl !=
                              null) ...[
                            ClipOval(
                              child:
                              Image.network(
                                _activeBadgeSignedUrl!,
                                width:
                                28,
                                height:
                                28,
                                fit:
                                BoxFit.cover,
                                errorBuilder:
                                    (
                                    context,
                                    error,
                                    stackTrace,
                                    ) {
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                            const SizedBox(
                              width:
                              6,
                            ),
                          ],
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
                const SizedBox(
                  height: 14,
                ),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed:
                    _isDeactivating ||
                        _isPublishing
                        ? null
                        : _deactivateActiveChallenge,
                    icon:
                    _isDeactivating
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _red,
                      ),
                    )
                        : const Icon(
                      Icons
                          .pause_circle_outline_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _isDeactivating
                          ? 'Deactivating...'
                          : 'Deactivate Challenge',
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        fontSize:
                        11.5,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                    style:
                    OutlinedButton.styleFrom(
                      foregroundColor:
                      _red,
                      side:
                      const BorderSide(
                        color:
                        Color(
                          0xFFF1B9B9,
                        ),
                      ),
                      backgroundColor:
                      const Color(
                        0xFFFFFAFA,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          14,
                        ),
                      ),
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

  // ============================================================
  // FORM
  // ============================================================

  Widget _buildNewChallengeSection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Text(
          'Publish New Challenge',
          style:
          TextStyle(
            fontFamily:
            'Poppins',
            color:
            _navy,
            fontSize:
            16,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        const SizedBox(
          height:
          6,
        ),
        const Text(
          'Publishing a new challenge automatically makes the old challenge inactive.',
          style:
          TextStyle(
            fontFamily:
            'Poppins',
            color:
            _greyText,
            fontSize:
            11.2,
            height:
            1.4,
            fontWeight:
            FontWeight.w500,
          ),
        ),
        const SizedBox(
          height:
          14,
        ),
        Container(
          width:
          double.infinity,
          padding:
          const EdgeInsets.fromLTRB(
            16,
            17,
            16,
            18,
          ),
          decoration:
          BoxDecoration(
            color:
            Colors.white,
            borderRadius:
            BorderRadius.circular(
              24,
            ),
            border:
            Border.all(
              color:
              _border,
            ),
          ),
          child:
          Form(
            key:
            _formKey,
            autovalidateMode:
            AutovalidateMode.onUserInteraction,
            child:
            Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                _FieldLabel(
                  key:
                  _challengePhotoFieldKey,
                  text:
                  'Challenge Photo',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  8,
                ),
                _buildPhotoPicker(
                  bytes:
                  _newImageBytes,
                  fileName:
                  _newImageName,
                  isPicking:
                  _isPickingChallengeImage,
                  uploadTitle:
                  'Upload Challenge Photo',
                  uploadSubtitle:
                  'JPG, PNG or WebP • max 10 MB',
                  onPick:
                  _pickChallengeImage,
                  onRemove:
                  _removeChallengeImage,
                  compact:
                  false,
                ),
                if (_challengePhotoError !=
                    null)
                  _buildFieldError(
                    _challengePhotoError!,
                  ),
                const SizedBox(
                  height:
                  18,
                ),
                _FieldLabel(
                  key:
                  _challengeCodeFieldKey,
                  text:
                  'Challenge Code',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  5,
                ),
                Text(
                  _isLoadingChallengeCode
                      ? 'Latest code: checking...'
                      : _latestChallengeCode == null
                      ? 'Latest code: none yet'
                      : 'Latest code: $_latestChallengeCode',
                  style:
                  const TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize:
                    9.7,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
                const SizedBox(
                  height:
                  7,
                ),
                _buildTextField(
                  controller:
                  _challengeCodeController,
                  hintText:
                  _nextChallengeCode,
                  icon:
                  Icons.tag_rounded,
                  validator:
                  _validateChallengeCode,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(
                        r'[a-z0-9_-]',
                      ),
                    ),
                  ],
                  onChanged:
                      (
                      _,
                      ) {
                    if (_challengeCodeDbError !=
                        null) {
                      setState(() {
                        _challengeCodeDbError =
                        null;
                      });
                    }
                  },
                ),
                const SizedBox(
                  height:
                  15,
                ),
                _FieldLabel(
                  key:
                  _titleFieldKey,
                  text:
                  'Challenge Title',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  7,
                ),
                _buildTextField(
                  controller:
                  _titleController,
                  hintText:
                  'e.g. Find This Heritage Building',
                  icon:
                  Icons.title_rounded,
                  validator:
                  _validateTitle,
                  maxLength:
                  80,
                ),
                const SizedBox(
                  height:
                  15,
                ),
                _FieldLabel(
                  key:
                  _locationFieldKey,
                  text:
                  'Location',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  5,
                ),
                const Text(
                  'Start typing. OpenStreetMap suggestions appear automatically after 3 characters.',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize:
                    9.8,
                    height:
                    1.4,
                  ),
                ),
                const SizedBox(
                  height:
                  8,
                ),
                _buildLocationField(),
                const SizedBox(
                  height:
                  5,
                ),
                const Text(
                  'Location data © OpenStreetMap contributors • Search powered by Photon',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize:
                    8.8,
                    height:
                    1.35,
                  ),
                ),
                const SizedBox(
                  height:
                  16,
                ),
                _FieldLabel(
                  key:
                  _pointsFieldKey,
                  text:
                  'Points',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  5,
                ),
                const Text(
                  'This exact reward is stored in the challenge and used for approved submissions.',
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _greyText,
                    fontSize:
                    9.8,
                    height:
                    1.4,
                  ),
                ),
                const SizedBox(
                  height:
                  7,
                ),
                _buildTextField(
                  controller:
                  _pointsController,
                  hintText:
                  'e.g. 20',
                  icon:
                  Icons.star_rounded,
                  keyboardType:
                  TextInputType.number,
                  validator:
                  _validatePoints,
                  inputFormatters: [
                    FilteringTextInputFormatter
                        .digitsOnly,
                    LengthLimitingTextInputFormatter(
                      3,
                    ),
                  ],
                ),
                const SizedBox(
                  height:
                  16,
                ),
                _FieldLabel(
                  key:
                  _badgeImageFieldKey,
                  text:
                  'Badge Image',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  8,
                ),
                _buildPhotoPicker(
                  bytes:
                  _newBadgeBytes,
                  fileName:
                  _newBadgeName,
                  isPicking:
                  _isPickingBadgeImage,
                  uploadTitle:
                  'Upload Badge Image',
                  uploadSubtitle:
                  'JPG, PNG or WebP • max 5 MB',
                  onPick:
                  _pickBadgeImage,
                  onRemove:
                  _removeBadgeImage,
                  compact:
                  true,
                ),
                if (_badgeImageError !=
                    null)
                  _buildFieldError(
                    _badgeImageError!,
                  ),
                const SizedBox(
                  height:
                  15,
                ),
                _FieldLabel(
                  key:
                  _badgeNameFieldKey,
                  text:
                  'Badge Name',
                  requiredField:
                  true,
                ),
                const SizedBox(
                  height:
                  7,
                ),
                _buildTextField(
                  controller:
                  _badgeNameController,
                  hintText:
                  'e.g. Heritage Hunter',
                  icon:
                  Icons.workspace_premium_rounded,
                  validator:
                  _validateBadgeName,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(
                        r'[A-Za-z ]',
                      ),
                    ),
                  ],
                  maxLength:
                  40,
                ),
                const SizedBox(
                  height:
                  20,
                ),
                _buildValidationNotice(),
                const SizedBox(
                  height:
                  18,
                ),
                SizedBox(
                  width:
                  double.infinity,
                  height:
                  52,
                  child:
                  ElevatedButton.icon(
                    onPressed:
                    _isPublishing ||
                        _isLoadingPlaceDetails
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
                      elevation:
                      0,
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
                      width:
                      18,
                      height:
                      18,
                      child:
                      CircularProgressIndicator(
                        strokeWidth:
                        2,
                        color:
                        Colors.white,
                      ),
                    )
                        : const Icon(
                      Icons.publish_rounded,
                    ),
                    label:
                    Text(
                      _isPublishing
                          ? 'Publishing...'
                          : 'Publish New Challenge',
                      style:
                      const TextStyle(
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
        ),
      ],
    );
  }

  // ============================================================
  // OPENSTREETMAP LOCATION UI
  // ============================================================

  Widget _buildLocationField() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller:
          _locationController,
          enabled:
          !_isPublishing &&
              !_isLoadingPlaceDetails,
          textInputAction:
          TextInputAction.search,
          validator:
          _validateLocation,
          onChanged:
          _onLocationChanged,
          style:
          const TextStyle(
            fontFamily:
            'Poppins',
            color:
            _navy,
            fontSize:
            12,
            fontWeight:
            FontWeight.w600,
          ),
          decoration:
          InputDecoration(
            hintText:
            'Start typing a place or address',
            hintStyle:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFFA1AABD,
              ),
              fontSize:
              11,
              fontWeight:
              FontWeight.w500,
            ),
            prefixIcon:
            const Icon(
              Icons.place_rounded,
              color:
              Color(
                0xFF7DA8E8,
              ),
              size:
              20,
            ),
            suffixIcon:
            _isSearchingLocation ||
                _isLoadingPlaceDetails
                ? const Padding(
              padding:
              EdgeInsets.all(
                14,
              ),
              child:
              SizedBox(
                width:
                18,
                height:
                18,
                child:
                CircularProgressIndicator(
                  strokeWidth:
                  2,
                ),
              ),
            )
                : _selectedLocation != null
                ? IconButton(
              tooltip:
              'Clear location',
              onPressed:
              _clearSelectedLocation,
              icon:
              const Icon(
                Icons.check_circle_rounded,
                color:
                _green,
              ),
            )
                : const Icon(
              Icons.search_rounded,
              color:
              _primaryBlue,
            ),
            filled:
            true,
            fillColor:
            const Color(
              0xFFF9FBFE,
            ),
            contentPadding:
            const EdgeInsets.symmetric(
              horizontal:
              13,
              vertical:
              13,
            ),
            border:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(
                15,
              ),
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
              BorderRadius.circular(
                15,
              ),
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
              BorderRadius.circular(
                15,
              ),
              borderSide:
              const BorderSide(
                color:
                _primaryBlue,
                width:
                1.4,
              ),
            ),
            errorMaxLines:
            2,
          ),
        ),
        if (_locationSelectionError !=
            null)
          _buildFieldError(
            _locationSelectionError!,
          ),
        if (_locationPredictions
            .isNotEmpty) ...[
          const SizedBox(
            height:
            8,
          ),
          Container(
            width:
            double.infinity,
            constraints:
            const BoxConstraints(
              maxHeight:
              260,
            ),
            clipBehavior:
            Clip.antiAlias,
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              borderRadius:
              BorderRadius.circular(
                15,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFDDE6F2,
                ),
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x10000000,
                  ),
                  blurRadius:
                  12,
                  offset:
                  Offset(
                    0,
                    5,
                  ),
                ),
              ],
            ),
            child:
            ListView.separated(
              shrinkWrap:
              true,
              padding:
              EdgeInsets.zero,
              itemCount:
              _locationPredictions.length,
              separatorBuilder:
                  (
                  context,
                  index,
                  ) =>
              const Divider(
                height:
                1,
                color:
                Color(
                  0xFFEDF1F7,
                ),
              ),
              itemBuilder:
                  (
                  context,
                  index,
                  ) {
                final prediction =
                _locationPredictions[
                index];

                return InkWell(
                  onTap:
                      () {
                    _selectPlacePrediction(
                      prediction,
                    );
                  },
                  child:
                  Padding(
                    padding:
                    const EdgeInsets.fromLTRB(
                      12,
                      11,
                      10,
                      11,
                    ),
                    child:
                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Container(
                          width:
                          34,
                          height:
                          34,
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
                          const Icon(
                            Icons.location_on_rounded,
                            color:
                            _primaryBlue,
                            size:
                            19,
                          ),
                        ),
                        const SizedBox(
                          width:
                          10,
                        ),
                        Expanded(
                          child:
                          Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                prediction.mainText,
                                style:
                                const TextStyle(
                                  fontFamily:
                                  'Poppins',
                                  color:
                                  _navy,
                                  fontSize:
                                  10.8,
                                  fontWeight:
                                  FontWeight.w700,
                                ),
                              ),
                              if (prediction
                                  .secondaryText
                                  .isNotEmpty) ...[
                                const SizedBox(
                                  height:
                                  2,
                                ),
                                Text(
                                  prediction.secondaryText,
                                  maxLines:
                                  2,
                                  overflow:
                                  TextOverflow.ellipsis,
                                  style:
                                  const TextStyle(
                                    fontFamily:
                                    'Poppins',
                                    color:
                                    _greyText,
                                    fontSize:
                                    9.4,
                                    height:
                                    1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(
                          width:
                          6,
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color:
                          Color(
                            0xFF9AA7BB,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        if (_selectedLocation !=
            null) ...[
          const SizedBox(
            height:
            8,
          ),
          Container(
            width:
            double.infinity,
            padding:
            const EdgeInsets.fromLTRB(
              11,
              10,
              8,
              10,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFEAF8EF,
              ),
              borderRadius:
              BorderRadius.circular(
                14,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFC8EBD5,
                ),
              ),
            ),
            child:
            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_rounded,
                  color:
                  _green,
                  size:
                  20,
                ),
                const SizedBox(
                  width:
                  8,
                ),
                Expanded(
                  child:
                  Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedLocation!
                            .displayName,
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          _navy,
                          fontSize:
                          10.6,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                      const SizedBox(
                        height:
                        2,
                      ),
                      Text(
                        _selectedLocation!
                            .formattedAddress,
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          _greyText,
                          fontSize:
                          9.3,
                          height:
                          1.35,
                        ),
                      ),
                      const SizedBox(
                        height:
                        3,
                      ),
                      Text(
                        '${_selectedLocation!.latitude!.toStringAsFixed(6)}, '
                            '${_selectedLocation!.longitude!.toStringAsFixed(6)}',
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          Color(
                            0xFF67917A,
                          ),
                          fontSize:
                          8.8,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity:
                  VisualDensity.compact,
                  tooltip:
                  'Clear location',
                  onPressed:
                  _clearSelectedLocation,
                  icon:
                  const Icon(
                    Icons.close_rounded,
                    color:
                    _greyText,
                    size:
                    19,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ============================================================
  // IMAGE PICKER UI
  // ============================================================

  Widget _buildPhotoPicker({
    required Uint8List? bytes,
    required String? fileName,
    required bool isPicking,
    required String uploadTitle,
    required String uploadSubtitle,
    required VoidCallback onPick,
    required VoidCallback onRemove,
    required bool compact,
  }) {
    if (bytes != null) {
      return Container(
        clipBehavior:
        Clip.antiAlias,
        decoration:
        BoxDecoration(
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFCEE0FA,
            ),
          ),
        ),
        child:
        Column(
          children: [
            SizedBox(
              width:
              double.infinity,
              height:
              compact
                  ? 150
                  : 220,
              child:
              Container(
                color:
                const Color(
                  0xFFF8FBFF,
                ),
                padding:
                compact
                    ? const EdgeInsets.all(
                  16,
                )
                    : EdgeInsets.zero,
                child:
                Image.memory(
                  bytes,
                  fit:
                  compact
                      ? BoxFit.contain
                      : BoxFit.cover,
                ),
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
              child:
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color:
                    _green,
                    size:
                    19,
                  ),
                  const SizedBox(
                    width:
                    7,
                  ),
                  Expanded(
                    child:
                    Text(
                      fileName ??
                          'Selected image',
                      maxLines:
                      1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        _greyText,
                        fontSize:
                        10.5,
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
                        : onRemove,
                    icon:
                    const Icon(
                      Icons.close_rounded,
                      color:
                      _red,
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
      BorderRadius.circular(
        18,
      ),
      child:
      InkWell(
        onTap:
        isPicking ||
            _isPublishing
            ? null
            : onPick,
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        child:
        Container(
          width:
          double.infinity,
          padding:
          EdgeInsets.fromLTRB(
            16,
            compact
                ? 20
                : 26,
            16,
            compact
                ? 20
                : 26,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              18,
            ),
            border:
            Border.all(
              color:
              const Color(
                0xFFBCD6F8,
              ),
              width:
              1.2,
            ),
          ),
          child:
          Column(
            children: [
              Container(
                width:
                compact
                    ? 46
                    : 50,
                height:
                compact
                    ? 46
                    : 50,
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
                isPicking
                    ? const Padding(
                  padding:
                  EdgeInsets.all(
                    13,
                  ),
                  child:
                  CircularProgressIndicator(
                    strokeWidth:
                    2,
                  ),
                )
                    : Icon(
                  compact
                      ? Icons.workspace_premium_rounded
                      : Icons.add_photo_alternate_rounded,
                  color:
                  _primaryBlue,
                  size:
                  compact
                      ? 24
                      : 26,
                ),
              ),
              const SizedBox(
                height:
                9,
              ),
              Text(
                isPicking
                    ? 'Opening gallery...'
                    : uploadTitle,
                style:
                const TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  _navy,
                  fontSize:
                  12.2,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
              const SizedBox(
                height:
                4,
              ),
              Text(
                uploadSubtitle,
                textAlign:
                TextAlign.center,
                style:
                const TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  _greyText,
                  fontSize:
                  10,
                  height:
                  1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // GENERIC FIELD UI
  // ============================================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller:
      controller,
      keyboardType:
      keyboardType,
      inputFormatters:
      inputFormatters,
      maxLength:
      maxLength,
      enabled:
      !_isPublishing,
      validator:
      validator,
      onChanged:
      onChanged,
      style:
      const TextStyle(
        fontFamily:
        'Poppins',
        color:
        _navy,
        fontSize:
        12,
        fontWeight:
        FontWeight.w600,
      ),
      decoration:
      InputDecoration(
        counterText:
        '',
        hintText:
        hintText,
        hintStyle:
        const TextStyle(
          fontFamily:
          'Poppins',
          color:
          Color(
            0xFFA1AABD,
          ),
          fontSize:
          11,
          fontWeight:
          FontWeight.w500,
        ),
        prefixIcon:
        Icon(
          icon,
          color:
          const Color(
            0xFF7DA8E8,
          ),
          size:
          20,
        ),
        filled:
        true,
        fillColor:
        const Color(
          0xFFF9FBFE,
        ),
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal:
          13,
          vertical:
          13,
        ),
        border:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            15,
          ),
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
          BorderRadius.circular(
            15,
          ),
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
          BorderRadius.circular(
            15,
          ),
          borderSide:
          const BorderSide(
            color:
            _primaryBlue,
            width:
            1.4,
          ),
        ),
        errorMaxLines:
        2,
      ),
    );
  }

  Widget _buildFieldError(
      String text,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        top:
        6,
        left:
        2,
      ),
      child:
      Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color:
            _red,
            size:
            15,
          ),
          const SizedBox(
            width:
            5,
          ),
          Expanded(
            child:
            Text(
              text,
              style:
              const TextStyle(
                fontFamily:
                'Poppins',
                color:
                _red,
                fontSize:
                9.8,
                height:
                1.35,
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValidationNotice() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.all(
        13,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFFFFAEC,
        ),
        borderRadius:
        BorderRadius.circular(
          16,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFF1D68B,
          ),
        ),
      ),
      child:
      const Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_user_outlined,
            color:
            Color(
              0xFFC58A00,
            ),
            size:
            19,
          ),
          SizedBox(
            width:
            9,
          ),
          Expanded(
            child:
            Text(
              'Validation is applied before publishing: required fields, '
                  'image type/size, unique challenge code, selected OpenStreetMap location, '
                  'coordinates, point range and badge details. The database RPC '
                  'validates important values again.',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                Color(
                  0xFF8A6500,
                ),
                fontSize:
                10.2,
                height:
                1.45,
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
      child:
      const Column(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            color:
            Color(
              0xFF9AA7BB,
            ),
            size:
            38,
          ),
          SizedBox(
            height:
            7,
          ),
          Text(
            'Image unavailable',
            style:
            TextStyle(
              fontFamily:
              'Poppins',
              color:
              _greyText,
              fontSize:
              10.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PHOTON / OPENSTREETMAP PLACE MODELS
// ============================================================

class _PhotonPlacePrediction {
  const _PhotonPlacePrediction({
    required this.placeId,
    required this.displayName,
    required this.formattedAddress,
    required this.latitude,
    required this.longitude,
  });

  final String placeId;
  final String displayName;
  final String formattedAddress;
  final double? latitude;
  final double? longitude;

  String get mainText =>
      displayName;

  String get secondaryText =>
      formattedAddress;

  factory _PhotonPlacePrediction.fromGeoJson(
      Map<String, dynamic> json,
      ) {
    final dynamic propertiesRaw =
    json['properties'];

    final dynamic geometryRaw =
    json['geometry'];

    final Map<String, dynamic> properties =
    propertiesRaw is Map
        ? Map<String, dynamic>.from(
      propertiesRaw,
    )
        : <String, dynamic>{};

    final Map<String, dynamic> geometry =
    geometryRaw is Map
        ? Map<String, dynamic>.from(
      geometryRaw,
    )
        : <String, dynamic>{};

    final dynamic coordinatesRaw =
    geometry['coordinates'];

    double? longitude;
    double? latitude;

    if (coordinatesRaw is List &&
        coordinatesRaw.length >= 2) {
      longitude =
          (coordinatesRaw[0] as num?)
              ?.toDouble();
      latitude =
          (coordinatesRaw[1] as num?)
              ?.toDouble();
    }

    final String name =
        properties['name']
            ?.toString()
            .trim() ??
            '';

    final String street =
        properties['street']
            ?.toString()
            .trim() ??
            '';

    final String houseNumber =
        properties['housenumber']
            ?.toString()
            .trim() ??
            '';

    final String district =
        (properties['district'] ??
            properties['locality'])
            ?.toString()
            .trim() ??
            '';

    final String city =
        properties['city']
            ?.toString()
            .trim() ??
            '';

    final String county =
        properties['county']
            ?.toString()
            .trim() ??
            '';

    final String state =
        properties['state']
            ?.toString()
            .trim() ??
            '';

    final String postcode =
        properties['postcode']
            ?.toString()
            .trim() ??
            '';

    final String country =
        properties['country']
            ?.toString()
            .trim() ??
            '';

    final List<String> addressParts =
    <String>[];

    final String streetPart =
    [
      houseNumber,
      street,
    ].where(
          (value) => value.isNotEmpty,
    ).join(' ');

    for (final String value in [
      streetPart,
      district,
      city,
      county,
      state,
      postcode,
      country,
    ]) {
      if (value.isNotEmpty &&
          !addressParts.contains(value) &&
          value != name) {
        addressParts.add(
          value,
        );
      }
    }

    final String formattedAddress =
    addressParts.isNotEmpty
        ? addressParts.join(', ')
        : [
      city,
      state,
      country,
    ].where(
          (value) => value.isNotEmpty,
    ).join(', ');

    final String osmType =
        properties['osm_type']
            ?.toString()
            .trim() ??
            '';

    final String osmId =
        properties['osm_id']
            ?.toString()
            .trim() ??
            '';

    final String placeId =
    osmType.isNotEmpty &&
        osmId.isNotEmpty
        ? '${osmType}_$osmId'
        : '${latitude ?? ''}_${longitude ?? ''}';

    return _PhotonPlacePrediction(
      placeId:
      placeId,
      displayName:
      name.isNotEmpty
          ? name
          : (city.isNotEmpty
          ? city
          : formattedAddress),
      formattedAddress:
      formattedAddress,
      latitude:
      latitude,
      longitude:
      longitude,
    );
  }
}

class _SelectedPhotonPlace {
  const _SelectedPhotonPlace({
    required this.placeId,
    required this.displayName,
    required this.formattedAddress,
    required this.latitude,
    required this.longitude,
  });

  final String placeId;
  final String displayName;
  final String formattedAddress;
  final double? latitude;
  final double? longitude;
}

// ============================================================
// UI HELPERS
// ============================================================

class _ConfirmInfoRow extends StatelessWidget {
  const _ConfirmInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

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
          size: 18,
          color:
          const Color(
            0xFF6F95CF,
          ),
        ),
        const SizedBox(
          width: 8,
        ),
        SizedBox(
          width: 62,
          child: Text(
            label,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF7A8499,
              ),
              fontSize: 10,
              fontWeight:
              FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(
          width: 4,
        ),
        Expanded(
          child: Text(
            value,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF102257,
              ),
              fontSize: 10.8,
              fontWeight:
              FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel
    extends StatelessWidget {
  const _FieldLabel({
    super.key,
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
          style:
          const TextStyle(
            fontFamily:
            'Poppins',
            color:
            Color(
              0xFF102257,
            ),
            fontSize:
            11.5,
            fontWeight:
            FontWeight.w700,
          ),
        ),
        if (requiredField) ...[
          const SizedBox(
            width:
            3,
          ),
          const Text(
            '*',
            style:
            TextStyle(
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

class _SuccessInfoRow extends StatelessWidget {
  const _SuccessInfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF7A8499),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF102257),
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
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
        horizontal:
        10,
        vertical:
        5,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFEAF8EF,
        ),
        borderRadius:
        BorderRadius.circular(
          999,
        ),
      ),
      child:
      const Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size:
            8,
            color:
            Color(
              0xFF20A451,
            ),
          ),
          SizedBox(
            width:
            5,
          ),
          Text(
            'ACTIVE',
            style:
            TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF20A451,
              ),
              fontSize:
              9,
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
          size:
          17,
          color:
          const Color(
            0xFF6F95CF,
          ),
        ),
        const SizedBox(
          width:
          7,
        ),
        Expanded(
          child:
          Text(
            text,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF6F7890,
              ),
              fontSize:
              10.7,
              height:
              1.4,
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
        horizontal:
        9,
        vertical:
        6,
      ),
      decoration:
      BoxDecoration(
        color:
        color.withValues(
          alpha:
          0.10,
        ),
        borderRadius:
        BorderRadius.circular(
          999,
        ),
      ),
      child:
      Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            color:
            color,
            size:
            14,
          ),
          const SizedBox(
            width:
            5,
          ),
          Text(
            label,
            style:
            TextStyle(
              fontFamily:
              'Poppins',
              color:
              color,
              fontSize:
              9.5,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
