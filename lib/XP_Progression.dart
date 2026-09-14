import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'app_state.dart';
import 'database/database_link.dart';

class MalaysiaGoColors {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color yellow = Color(0xFFFFB51B);

  static const Color softBlue = Color(0xFFF3F8FF);
  static const Color greyText = Color(0xFF7A8499);
  static const Color cardBorder = Color(0xFFE5EAF1);

  static const Color green = Color(0xFF168A5B);
  static const Color greenSoft = Color(0xFFEAF8F1);

  static const Color goldSoft = Color(0xFFFFF5D9);
  static const Color goldDark = Color(0xFFD08A00);
}

class XpProgressionPage extends StatefulWidget {
  const XpProgressionPage({super.key});

  @override
  State<XpProgressionPage> createState() =>
      _XpProgressionPageState();
}

class _XpProgressionPageState extends State<XpProgressionPage> {
  final AppState state = AppState.instance;
  final AudioPlayer _successPlayer = AudioPlayer();

  Position? _currentPosition;

  bool _isLoading = true;
  bool _isLoadingLocation = false;

  String? _collectingPlaceId;
  String? _detectedPlaceId;

  String _userName = 'Explorer';

  int _userXp = 0;
  int _userPoints = 0;

  List<Map<String, dynamic>> _attractions = [];

  // ------------------------------------------------------------
  // IMPORTANT:
  //
  // This set contains place IDs that already have an xp_checkins
  // record for the current user.
  //
  // Therefore the Collect button can permanently change to
  // "Collected", even after leaving and reopening the page.
  // ------------------------------------------------------------
  final Set<String> _collectedPlaceIds = <String>{};

  static const double _defaultCheckInRadiusMeters = 300.0;

  @override
  void initState() {
    super.initState();
    _loadPageData();
  }

  @override
  void dispose() {
    _successPlayer.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD PAGE
  // ============================================================

  Future<void> _loadPageData() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await _loadUserProfile();
      await _loadCollectedRewards();
      await _loadAttractions();
    } catch (e) {
      debugPrint('Failed to load XP page: $e');

      if (mounted) {
        _showMessage(
          'Unable to load reward information.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // LOAD USER PROFILE
  // ============================================================

  Future<void> _loadUserProfile() async {
    final user = DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return;
    }

    final profile = await DatabaseLink.client
        .from('profiles')
        .select('full_name, xp, points')
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) {
      return;
    }

    final int xp = profile['xp'] is num
        ? (profile['xp'] as num).toInt()
        : 0;

    final int points = profile['points'] is num
        ? (profile['points'] as num).toInt()
        : 0;

    if (!mounted) return;

    setState(() {
      _userName =
      profile['full_name']?.toString().trim().isNotEmpty == true
          ? profile['full_name'].toString()
          : 'Explorer';

      _userXp = xp;
      _userPoints = points;
    });

    // Keep AppState synchronized with the database.
    state.userXp = xp;
    state.setUserPoints(points);
  }

  // ============================================================
  // LOAD COLLECTED REWARDS
  //
  // xp_checkins is the permanent record of XP check-ins.
  //
  // If a place already exists in this table for this user,
  // the attraction is considered collected.
  // ============================================================

  Future<void> _loadCollectedRewards() async {
    final user = DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return;
    }

    try {
      final response = await DatabaseLink.client
          .from('xp_checkins')
          .select('place_id')
          .eq('user_id', user.id);

      final Set<String> collected = <String>{};

      for (final row in response) {
        final placeId = row['place_id']?.toString().trim();

        if (placeId != null && placeId.isNotEmpty) {
          collected.add(placeId);
        }
      }

      if (!mounted) return;

      setState(() {
        _collectedPlaceIds
          ..clear()
          ..addAll(collected);
      });

      debugPrint(
        'Loaded ${_collectedPlaceIds.length} collected attractions.',
      );
    } catch (e) {
      debugPrint(
        'Failed to load collected XP rewards: $e',
      );
    }
  }

  // ============================================================
  // LOAD ATTRACTIONS
  // ============================================================

  Future<void> _loadAttractions() async {
    final response = await DatabaseLink.client
        .from('places')
        .select(
      'id, name, city, state, address, '
          'description, latitude, longitude, '
          'image_url, image_path, is_active',
    )
        .eq('is_active', true);

    final List<Map<String, dynamic>> places =
    List<Map<String, dynamic>>.from(response);

    // Alphabetical order initially.
    places.sort((a, b) {
      final String nameA =
          a['name']?.toString().toLowerCase() ?? '';

      final String nameB =
          b['name']?.toString().toLowerCase() ?? '';

      return nameA.compareTo(nameB);
    });

    if (!mounted) return;

    setState(() {
      _attractions = places;
    });

    // If location is already available, immediately put the
    // nearest location at the top.
    if (_currentPosition != null) {
      _sortDetectedPlaceToTop();
    }
  }

  // ============================================================
  // LOCATION
  // ============================================================

  Future<void> _detectLocation() async {
    if (_isLoadingLocation) return;

    if (mounted) {
      setState(() {
        _isLoadingLocation = true;
      });
    }

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        _showMessage(
          'Please turn on your location service.',
          isError: true,
        );
        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showMessage(
          'Location permission was denied.',
          isError: true,
        );
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _showMessage(
          'Location permission is permanently denied. '
              'Please enable it in Settings.',
          isError: true,
        );
        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      setState(() {
        _currentPosition = position;
      });

      _sortDetectedPlaceToTop();

      if (_detectedPlaceId != null) {
        final place =
        _findPlaceById(_detectedPlaceId!);

        if (place != null) {
          final double distance =
          _distanceToPlace(place);

          _showMessage(
            'Detected: ${place['name']} '
                '(${distance.round()} m away)',
          );
        }
      }
    } catch (e) {
      debugPrint(
        'Location detection failed: $e',
      );

      if (mounted) {
        _showMessage(
          'Unable to detect your location.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }
    }
  }

  // ============================================================
  // FIND NEAREST PLACE
  // ============================================================

  void _sortDetectedPlaceToTop() {
    if (_currentPosition == null ||
        _attractions.isEmpty) {
      return;
    }

    Map<String, dynamic>? nearestPlace;
    double nearestDistance = double.infinity;

    for (final place in _attractions) {
      final double? latitude =
      _toDouble(place['latitude']);

      final double? longitude =
      _toDouble(place['longitude']);

      if (latitude == null || longitude == null) {
        continue;
      }

      final double distance =
      Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        latitude,
        longitude,
      );

      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestPlace = place;
      }
    }

    if (nearestPlace == null) {
      return;
    }

    final String? nearestId =
    nearestPlace['id']?.toString();

    if (nearestId == null) {
      return;
    }

    _detectedPlaceId = nearestId;

    final List<Map<String, dynamic>> reordered =
    List<Map<String, dynamic>>.from(
      _attractions,
    );

    reordered.removeWhere(
          (place) =>
      place['id']?.toString() == nearestId,
    );

    reordered.insert(0, nearestPlace);

    if (!mounted) return;

    setState(() {
      _attractions = reordered;
    });
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double _distanceToPlace(
      Map<String, dynamic> place,
      ) {
    if (_currentPosition == null) {
      return double.infinity;
    }

    final double? latitude =
    _toDouble(place['latitude']);

    final double? longitude =
    _toDouble(place['longitude']);

    if (latitude == null || longitude == null) {
      return double.infinity;
    }

    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      latitude,
      longitude,
    );
  }

  double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    );
  }

  Map<String, dynamic>? _findPlaceById(
      String id,
      ) {
    for (final place in _attractions) {
      if (place['id']?.toString() == id) {
        return place;
      }
    }

    return null;
  }

  // ============================================================
  // CHECK WHETHER ALREADY COLLECTED
  // ============================================================

  bool _hasCollected(String placeId) {
    return _collectedPlaceIds.contains(placeId);
  }

  // ============================================================
  // COLLECT XP + POINTS
  //
  // IMPORTANT:
  //
  // 1. xp_checkins = permanent earning/check-in history
  // 2. profiles.xp = current XP balance
  // 3. profiles.points = current points balance
  //
  // XP and Points intentionally receive the same amount.
  // ============================================================

  Future<void> _collectReward(
      Map<String, dynamic> place,
      ) async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please log in first.',
        isError: true,
      );
      return;
    }

    final String? placeId =
    place['id']?.toString();

    if (placeId == null ||
        placeId.trim().isEmpty) {
      _showMessage(
        'Invalid attraction.',
        isError: true,
      );
      return;
    }

    // ----------------------------------------------------------
    // ALREADY COLLECTED
    // ----------------------------------------------------------

    if (_hasCollected(placeId)) {
      _showMessage(
        'You have already collected this attraction.',
        isError: true,
      );
      return;
    }

    // ----------------------------------------------------------
    // LOCATION
    // ----------------------------------------------------------

    if (_currentPosition == null) {
      await _detectLocation();

      if (_currentPosition == null) {
        return;
      }
    }

    final double distance =
    _distanceToPlace(place);

    if (!distance.isFinite) {
      _showMessage(
        'This attraction does not have a valid location.',
        isError: true,
      );
      return;
    }

    if (distance >
        _defaultCheckInRadiusMeters) {
      _showMessage(
        'You are ${distance.round()} m away. '
            'Please move within '
            '${_defaultCheckInRadiusMeters.round()} m '
            'of the attraction.',
        isError: true,
      );
      return;
    }

    if (_collectingPlaceId != null) {
      return;
    }

    setState(() {
      _collectingPlaceId = placeId;
    });

    try {
      // --------------------------------------------------------
      // CHECK DUPLICATE AGAIN
      //
      // We check the database again because another device/session
      // could have already collected the reward.
      // --------------------------------------------------------

      final existing =
      await DatabaseLink.client
          .from('xp_checkins')
          .select('id')
          .eq('user_id', user.id)
          .eq('place_id', placeId)
          .maybeSingle();

      if (existing != null) {
        if (mounted) {
          setState(() {
            _collectedPlaceIds.add(placeId);
          });
        }

        _showMessage(
          'You have already collected this attraction.',
          isError: true,
        );
        return;
      }

      // --------------------------------------------------------
      // GET XP RULE
      // --------------------------------------------------------

      final rule =
      await DatabaseLink.client
          .from('xp_rules')
          .select('xp_value')
          .eq(
        'activity_name',
        'Attraction Check-in',
      )
          .maybeSingle();

      final int xpAwarded =
      rule != null &&
          rule['xp_value'] is num
          ? (rule['xp_value'] as num).toInt()
          : 50;

      // XP and points intentionally match.
      final int pointsAwarded = xpAwarded;

      // --------------------------------------------------------
      // READ CURRENT PROFILE
      // --------------------------------------------------------

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select('xp, points')
          .eq('id', user.id)
          .single();

      final int currentXp =
      profile['xp'] is num
          ? (profile['xp'] as num).toInt()
          : 0;

      final int currentPoints =
      profile['points'] is num
          ? (profile['points'] as num).toInt()
          : 0;

      final int newXp =
          currentXp + xpAwarded;

      final int newPoints =
          currentPoints + pointsAwarded;

      // --------------------------------------------------------
      // INSERT XP CHECK-IN HISTORY
      //
      // This record stays in the database permanently.
      // It is NOT deleted after collection.
      // --------------------------------------------------------

      await DatabaseLink.client
          .from('xp_checkins')
          .insert({
        'user_id': user.id,
        'place_id': placeId,
        'xp_awarded': xpAwarded,
        'checkin_latitude':
        _currentPosition!.latitude,
        'checkin_longitude':
        _currentPosition!.longitude,
        'distance_from_place_m':
        distance,
        'verification_method':
        'location',
      });

      // --------------------------------------------------------
      // UPDATE PROFILE BALANCES
      //
      // profiles contains CURRENT totals.
      //
      // xp_checkins contains HISTORY.
      // --------------------------------------------------------

      final updateResult =
      await DatabaseLink.client
          .from('profiles')
          .update({
        'xp': newXp,
        'points': newPoints,
        'updated_at':
        DateTime.now()
            .toUtc()
            .toIso8601String(),
      })
          .eq('id', user.id)
          .select('xp, points');

      if (updateResult.isEmpty) {
        throw Exception(
          'Profile update failed. '
              'No profile row was updated.',
        );
      }

      // --------------------------------------------------------
      // VERIFY PROFILE
      // --------------------------------------------------------

      final verify =
      await DatabaseLink.client
          .from('profiles')
          .select('xp, points')
          .eq('id', user.id)
          .single();

      final int verifiedXp =
      verify['xp'] is num
          ? (verify['xp'] as num).toInt()
          : newXp;

      final int verifiedPoints =
      verify['points'] is num
          ? (verify['points'] as num).toInt()
          : newPoints;

      // --------------------------------------------------------
      // MARK PLACE AS COLLECTED
      //
      // This makes the UI change immediately.
      // --------------------------------------------------------

      if (!mounted) return;

      setState(() {
        _collectedPlaceIds.add(placeId);

        _userXp = verifiedXp;
        _userPoints = verifiedPoints;
      });

      // --------------------------------------------------------
      // SYNC APP STATE
      // --------------------------------------------------------

      state.userXp = verifiedXp;
      state.setUserPoints(verifiedPoints);

      // --------------------------------------------------------
      // SUCCESS SOUND
      // --------------------------------------------------------

      try {
        await _successPlayer.stop();

        await _successPlayer.play(
          AssetSource(
            'audio/xp_success.mp3',
          ),
        );
      } catch (e) {
        debugPrint(
          'XP success sound failed: $e',
        );
      }

      // --------------------------------------------------------
      // SUCCESS DIALOG
      // --------------------------------------------------------

      _showRewardDialog(
        placeName:
        place['name']?.toString() ??
            'Attraction',
        xpAwarded: xpAwarded,
        pointsAwarded: pointsAwarded,
      );
    } catch (e) {
      debugPrint(
        'Failed to collect attraction reward: $e',
      );

      if (mounted) {
        _showMessage(
          'Unable to collect reward. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _collectingPlaceId = null;
        });
      }
    }
  }

  // ============================================================
  // SUCCESS DIALOG
  // ============================================================

  void _showRewardDialog({
    required String placeName,
    required int xpAwarded,
    required int pointsAwarded,
  }) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(24),
          ),
          contentPadding:
          const EdgeInsets.fromLTRB(
            24,
            24,
            24,
            18,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color:
                  MalaysiaGoColors.greenSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color:
                  MalaysiaGoColors.green,
                  size: 42,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Reward Collected!',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight:
                  FontWeight.w800,
                  color:
                  MalaysiaGoColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                placeName,
                textAlign:
                TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color:
                  MalaysiaGoColors.greyText,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _RewardAmount(
                      icon:
                      Icons.star_rounded,
                      value:
                      '+$xpAwarded',
                      label: 'XP',
                      color:
                      MalaysiaGoColors
                          .yellow,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RewardAmount(
                      icon: Icons
                          .confirmation_number_rounded,
                      value:
                      '+$pointsAwarded',
                      label: 'Points',
                      color:
                      MalaysiaGoColors
                          .primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(
                      context,
                    ).pop();
                  },
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    MalaysiaGoColors
                        .primaryBlue,
                    foregroundColor:
                    Colors.white,
                    elevation: 0,
                    padding:
                    const EdgeInsets
                        .symmetric(
                      vertical: 13,
                    ),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        14,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // MESSAGE
  // ============================================================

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
          backgroundColor: isError
              ? Colors.red.shade700
              : MalaysiaGoColors.deepBlue,
          behavior:
          SnackBarBehavior.floating,
          margin:
          const EdgeInsets.all(16),
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(14),
          ),
        ),
      );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      MalaysiaGoColors.softBlue,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor:
        MalaysiaGoColors.navy,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        shadowColor:
        Colors.transparent,
        title: const Text(
          'XP & Rewards',
          style: TextStyle(
            fontWeight:
            FontWeight.w800,
            color:
            MalaysiaGoColors.navy,
          ),
        ),
        actions: [
          IconButton(
            tooltip:
            'Detect my location',
            onPressed:
            _isLoadingLocation
                ? null
                : _detectLocation,
            icon:
            _isLoadingLocation
                ? const SizedBox(
              width: 20,
              height: 20,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
                color:
                MalaysiaGoColors
                    .primaryBlue,
              ),
            )
                : const Icon(
              Icons
                  .my_location_rounded,
              color:
              MalaysiaGoColors
                  .navy,
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : RefreshIndicator(
        onRefresh: () async {
          await _loadPageData();

          if (_currentPosition !=
              null) {
            _sortDetectedPlaceToTop();
          }
        },
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            30,
          ),
          children: [
            _buildHeader(),
            const SizedBox(height: 18),
            _buildLocationStatus(),
            const SizedBox(height: 18),
            _buildAttractionsHeader(),
            const SizedBox(height: 10),
            ..._attractions.map(
              _buildAttractionCard,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      padding:
      const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color:
          MalaysiaGoColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.04,
            ),
            blurRadius: 14,
            offset:
            const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            'Hello, $_userName!',
            style: const TextStyle(
              fontSize: 22,
              fontWeight:
              FontWeight.w800,
              color:
              MalaysiaGoColors.navy,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Explore Malaysia and collect rewards.',
            style: TextStyle(
              color:
              MalaysiaGoColors.greyText,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _BalanceCard(
                  icon:
                  Icons.star_rounded,
                  label: 'XP',
                  value:
                  _userXp.toString(),
                  background:
                  MalaysiaGoColors
                      .goldSoft,
                  iconColor:
                  MalaysiaGoColors
                      .goldDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BalanceCard(
                  icon: Icons
                      .confirmation_number_rounded,
                  label: 'POINTS',
                  value:
                  _userPoints
                      .toString(),
                  background:
                  MalaysiaGoColors
                      .softBlue,
                  iconColor:
                  MalaysiaGoColors
                      .primaryBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LOCATION STATUS
  // ============================================================

  Widget _buildLocationStatus() {
    final bool hasLocation =
        _currentPosition != null;

    final Map<String, dynamic>?
    detectedPlace =
    _detectedPlaceId == null
        ? null
        : _findPlaceById(
      _detectedPlaceId!,
    );

    return Container(
      padding:
      const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasLocation
            ? MalaysiaGoColors.greenSoft
            : Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border: Border.all(
          color: hasLocation
              ? MalaysiaGoColors.green
              .withOpacity(0.25)
              : MalaysiaGoColors
              .cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: hasLocation
                  ? MalaysiaGoColors
                  .green
                  .withOpacity(0.12)
                  : MalaysiaGoColors
                  .softBlue,
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasLocation
                  ? Icons.location_on_rounded
                  : Icons
                  .location_searching_rounded,
              color: hasLocation
                  ? MalaysiaGoColors.green
                  : MalaysiaGoColors
                  .primaryBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  hasLocation
                      ? 'Location detected'
                      : 'Location not detected',
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    color:
                    MalaysiaGoColors
                        .navy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detectedPlace != null
                      ? 'Nearest: ${detectedPlace['name']}'
                      : hasLocation
                      ? 'Finding your nearest attraction...'
                      : 'Tap the location button to detect nearby attractions.',
                  style:
                  const TextStyle(
                    fontSize: 12,
                    color:
                    MalaysiaGoColors
                        .greyText,
                  ),
                ),
              ],
            ),
          ),
          if (!hasLocation)
            TextButton(
              onPressed:
              _isLoadingLocation
                  ? null
                  : _detectLocation,
              child:
              const Text('Detect'),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // ATTRACTION HEADER
  // ============================================================

  Widget _buildAttractionsHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Nearby Attractions',
            style: TextStyle(
              fontSize: 19,
              fontWeight:
              FontWeight.w800,
              color:
              MalaysiaGoColors.navy,
            ),
          ),
        ),
        if (_detectedPlaceId != null)
          Container(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color:
              MalaysiaGoColors
                  .greenSoft,
              borderRadius:
              BorderRadius.circular(
                20,
              ),
            ),
            child: const Row(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                Icon(
                  Icons
                      .my_location_rounded,
                  size: 14,
                  color:
                  MalaysiaGoColors
                      .green,
                ),
                SizedBox(width: 5),
                Text(
                  'Nearest first',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                    FontWeight.w700,
                    color:
                    MalaysiaGoColors
                        .green,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ============================================================
  // ATTRACTION CARD
  // ============================================================

  Widget _buildAttractionCard(
      Map<String, dynamic> place,
      ) {
    final String placeId =
        place['id']?.toString() ?? '';

    final bool isDetected =
        placeId == _detectedPlaceId;

    final bool isCollecting =
        placeId == _collectingPlaceId;

    final bool isCollected =
    _hasCollected(placeId);

    final double distance =
    _distanceToPlace(place);

    final bool withinRange =
        distance <=
            _defaultCheckInRadiusMeters;

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color: isCollected
              ? MalaysiaGoColors.green
              .withOpacity(0.35)
              : isDetected
              ? MalaysiaGoColors.green
              .withOpacity(0.45)
              : MalaysiaGoColors
              .cardBorder,
          width:
          isCollected || isDetected
              ? 1.5
              : 1,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.035,
            ),
            blurRadius: 10,
            offset:
            const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding:
        const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            _buildPlaceImage(place),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Expanded(
                        child: Text(
                          place['name']
                              ?.toString() ??
                              'Unknown attraction',
                          maxLines: 2,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            fontSize: 16,
                            fontWeight:
                            FontWeight
                                .w800,
                            color:
                            MalaysiaGoColors
                                .navy,
                          ),
                        ),
                      ),
                      if (isCollected)
                        Container(
                          margin:
                          const EdgeInsets
                              .only(
                            left: 6,
                          ),
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            MalaysiaGoColors
                                .greenSoft,
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                          child:
                          const Row(
                            mainAxisSize:
                            MainAxisSize
                                .min,
                            children: [
                              Icon(
                                Icons
                                    .check_circle_rounded,
                                size: 12,
                                color:
                                MalaysiaGoColors
                                    .green,
                              ),
                              SizedBox(
                                  width: 3),
                              Text(
                                'COLLECTED',
                                style:
                                TextStyle(
                                  fontSize:
                                  8,
                                  fontWeight:
                                  FontWeight
                                      .w800,
                                  color:
                                  MalaysiaGoColors
                                      .green,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (isDetected)
                        Container(
                          margin:
                          const EdgeInsets
                              .only(
                            left: 6,
                          ),
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            MalaysiaGoColors
                                .greenSoft,
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                          child:
                          const Text(
                            'DETECTED',
                            style:
                            TextStyle(
                              fontSize: 9,
                              fontWeight:
                              FontWeight
                                  .w800,
                              color:
                              MalaysiaGoColors
                                  .green,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      place['city'],
                      place['state'],
                    ]
                        .where(
                          (value) =>
                      value != null &&
                          value
                              .toString()
                              .trim()
                              .isNotEmpty,
                    )
                        .join(', '),
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      fontSize: 12,
                      color:
                      MalaysiaGoColors
                          .greyText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_currentPosition != null)
                    Row(
                      children: [
                        Icon(
                          Icons
                              .location_on_outlined,
                          size: 15,
                          color:
                          isCollected
                              ? MalaysiaGoColors
                              .green
                              : withinRange
                              ? MalaysiaGoColors
                              .green
                              : MalaysiaGoColors
                              .greyText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDistance(
                            distance,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                            FontWeight
                                .w600,
                            color:
                            isCollected
                                ? MalaysiaGoColors
                                .green
                                : withinRange
                                ? MalaysiaGoColors
                                .green
                                : MalaysiaGoColors
                                .greyText,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration:
                        BoxDecoration(
                          color:
                          isCollected
                              ? MalaysiaGoColors
                              .greenSoft
                              : MalaysiaGoColors
                              .goldSoft,
                          borderRadius:
                          BorderRadius
                              .circular(
                            10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize:
                          MainAxisSize.min,
                          children: [
                            Icon(
                              isCollected
                                  ? Icons
                                  .check_circle_rounded
                                  : Icons
                                  .star_rounded,
                              size: 15,
                              color: isCollected
                                  ? MalaysiaGoColors
                                  .green
                                  : MalaysiaGoColors
                                  .goldDark,
                            ),
                            const SizedBox(
                                width: 4),
                            Text(
                              isCollected
                                  ? 'Reward collected'
                                  : '+XP & Points',
                              style:
                              TextStyle(
                                fontSize:
                                11,
                                fontWeight:
                                FontWeight
                                    .w700,
                                color: isCollected
                                    ? MalaysiaGoColors
                                    .green
                                    : MalaysiaGoColors
                                    .goldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 38,
                        child:
                        ElevatedButton(
                          onPressed:
                          isCollected ||
                              isCollecting ||
                              !withinRange
                              ? null
                              : () =>
                              _collectReward(
                                place,
                              ),
                          style:
                          ElevatedButton
                              .styleFrom(
                            backgroundColor:
                            isCollected
                                ? MalaysiaGoColors
                                .green
                                : MalaysiaGoColors
                                .primaryBlue,
                            disabledBackgroundColor:
                            isCollected
                                ? MalaysiaGoColors
                                .green
                                .withOpacity(
                              0.15,
                            )
                                : Colors
                                .grey
                                .shade300,
                            disabledForegroundColor:
                            isCollected
                                ? MalaysiaGoColors
                                .green
                                : Colors
                                .grey
                                .shade600,
                            foregroundColor:
                            Colors.white,
                            elevation: 0,
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 14,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius
                                  .circular(
                                11,
                              ),
                            ),
                          ),
                          child: isCollecting
                              ? const SizedBox(
                            width: 17,
                            height: 17,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2,
                              color:
                              Colors.white,
                            ),
                          )
                              : Text(
                            isCollected
                                ? 'Collected'
                                : withinRange
                                ? 'Collect'
                                : 'Too Far',
                            style:
                            const TextStyle(
                              fontSize:
                              12,
                              fontWeight:
                              FontWeight
                                  .w700,
                            ),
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

  // ============================================================
  // PLACE IMAGE
  // ============================================================

  Widget _buildPlaceImage(
      Map<String, dynamic> place,
      ) {
    final String imageUrl =
        place['image_url']
            ?.toString() ??
            '';

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(15),
      child: Container(
        width: 82,
        height: 82,
        color:
        MalaysiaGoColors.softBlue,
        child: imageUrl.isNotEmpty
            ? Image.network(
          imageUrl,
          fit: BoxFit.cover,
          errorBuilder:
              (
              context,
              error,
              stackTrace,
              ) {
            return const Icon(
              Icons
                  .landscape_rounded,
              color:
              MalaysiaGoColors
                  .greyText,
              size: 30,
            );
          },
        )
            : const Icon(
          Icons.landscape_rounded,
          color:
          MalaysiaGoColors
              .greyText,
          size: 30,
        ),
      ),
    );
  }

  // ============================================================
  // FORMAT DISTANCE
  // ============================================================

  String _formatDistance(
      double distance,
      ) {
    if (!distance.isFinite) {
      return '--';
    }

    if (distance < 1000) {
      return '${distance.round()} m away';
    }

    return '${(distance / 1000).toStringAsFixed(1)} km away';
  }
}

// ================================================================
// BALANCE CARD
// ================================================================

class _BalanceCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color background;
  final Color iconColor;

  const _BalanceCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.background,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 25,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight:
                    FontWeight.w700,
                    color: iconColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style:
                  const TextStyle(
                    fontSize: 20,
                    fontWeight:
                    FontWeight.w900,
                    color:
                    MalaysiaGoColors
                        .navy,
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

// ================================================================
// REWARD AMOUNT
// ================================================================

class _RewardAmount extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _RewardAmount({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color:
        color.withOpacity(0.08),
        borderRadius:
        BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: 25,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight:
              FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style:
            const TextStyle(
              fontSize: 11,
              fontWeight:
              FontWeight.w700,
              color:
              MalaysiaGoColors
                  .greyText,
            ),
          ),
        ],
      ),
    );
  }
}