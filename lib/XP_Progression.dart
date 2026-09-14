import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:confetti/confetti.dart';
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

  late final ConfettiController _confettiController;

  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;

  bool _isLoading = true;
  bool _isAutoDetecting = false;

  String? _collectingPlaceId;
  String? _detectedPlaceId;

  int _userXp = 0;
  int _userPoints = 0;

  int _animationXp = 0;
  int _animationPoints = 0;

  bool _showCollectionAnimation = false;

  List<Map<String, dynamic>> _attractions = [];

  final Set<String> _collectedPlaceIds = <String>{};

  static const double _defaultCheckInRadiusMeters = 300.0;

  @override
  void initState() {
    super.initState();

    _confettiController = ConfettiController(
      duration: const Duration(milliseconds: 1800),
    );

    _loadPageData();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAutomaticLocationDetection();
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _confettiController.dispose();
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

    if (user == null) return;

    final profile = await DatabaseLink.client
        .from('profiles')
        .select('xp, points')
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) return;

    final int xp = profile['xp'] is num
        ? (profile['xp'] as num).toInt()
        : 0;

    final int points = profile['points'] is num
        ? (profile['points'] as num).toInt()
        : 0;

    if (!mounted) return;

    setState(() {
      _userXp = xp;
      _userPoints = points;
    });

    state.userXp = xp;
    state.setUserPoints(points);
  }

  // ============================================================
  // LOAD COLLECTED PLACES
  // ============================================================

  Future<void> _loadCollectedRewards() async {
    final user = DatabaseLink.client.auth.currentUser;

    if (user == null) return;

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
        'Loaded ${_collectedPlaceIds.length} completed check-ins.',
      );
    } catch (e) {
      debugPrint(
        'Failed to load collected rewards: $e',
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

    // Remove places already collected.
    places.removeWhere((place) {
      final String placeId =
          place['id']?.toString() ?? '';

      return _collectedPlaceIds.contains(placeId);
    });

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

    if (_currentPosition != null) {
      _sortDetectedPlaceToTop();
    }
  }

  // ============================================================
  // AUTOMATIC LOCATION DETECTION
  // ============================================================

  Future<void> _startAutomaticLocationDetection() async {
    if (_isAutoDetecting) return;

    _isAutoDetecting = true;

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (mounted) {
          _showMessage(
            'Please turn on your location service.',
            isError: true,
          );
        }

        _isAutoDetecting = false;
        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (mounted) {
          _showMessage(
            'Location permission was denied.',
            isError: true,
          );
        }

        _isAutoDetecting = false;
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          _showMessage(
            'Location permission is permanently denied. '
                'Please enable it in Settings.',
            isError: true,
          );
        }

        _isAutoDetecting = false;
        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      await _handleAutomaticLocation(position);

      await _positionSubscription?.cancel();

      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
                (Position position) {
              _handleAutomaticLocation(position);
            },
            onError: (error) {
              debugPrint(
                'Location stream error: $error',
              );
            },
          );
    } catch (e) {
      debugPrint(
        'Automatic location detection failed: $e',
      );

      if (mounted) {
        _showMessage(
          'Unable to detect your location.',
          isError: true,
        );
      }

      _isAutoDetecting = false;
    }
  }

  // ============================================================
  // RETRY LOCATION
  // ============================================================

  Future<void> _retryLocation() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    _isAutoDetecting = false;

    if (mounted) {
      setState(() {
        _currentPosition = null;
        _detectedPlaceId = null;
      });
    }

    await _startAutomaticLocationDetection();
  }

  // ============================================================
  // HANDLE LOCATION
  // ============================================================

  Future<void> _handleAutomaticLocation(
      Position position,
      ) async {
    if (!mounted) return;

    setState(() {
      _currentPosition = position;
    });

    if (_attractions.isEmpty) return;

    _sortDetectedPlaceToTop();

    Map<String, dynamic>? nearestPlace;
    double nearestDistance = double.infinity;

    for (final place in _attractions) {
      final String placeId =
          place['id']?.toString() ?? '';

      if (placeId.isEmpty) continue;

      if (_hasCollected(placeId)) {
        continue;
      }

      final double distance =
      _distanceToPlace(place);

      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestPlace = place;
      }
    }

    if (nearestPlace == null) {
      return;
    }

    final String? placeId =
    nearestPlace['id']?.toString();

    if (placeId == null || placeId.isEmpty) {
      return;
    }

    _detectedPlaceId = placeId;

    if (nearestDistance <=
        _defaultCheckInRadiusMeters) {
      await _collectRewardAutomatically(
        nearestPlace,
        nearestDistance,
      );
    }

    if (mounted) {
      setState(() {});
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
      final String placeId =
          place['id']?.toString() ?? '';

      if (placeId.isEmpty ||
          _hasCollected(placeId)) {
        continue;
      }

      final double? latitude =
      _toDouble(place['latitude']);

      final double? longitude =
      _toDouble(place['longitude']);

      if (latitude == null ||
          longitude == null) {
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

    if (nearestPlace == null) return;

    final String? nearestId =
    nearestPlace['id']?.toString();

    if (nearestId == null ||
        nearestId.isEmpty) {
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

    if (latitude == null ||
        longitude == null) {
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

  // ============================================================
  // CHECK COLLECTED
  // ============================================================

  bool _hasCollected(String placeId) {
    return _collectedPlaceIds.contains(placeId);
  }

  // ============================================================
  // AUTOMATIC CHECK-IN
  // ============================================================

  Future<void> _collectRewardAutomatically(
      Map<String, dynamic> place,
      double distance,
      ) async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) return;

    final String? placeId =
    place['id']?.toString();

    if (placeId == null ||
        placeId.isEmpty) {
      return;
    }

    if (_hasCollected(placeId)) {
      return;
    }

    if (_collectingPlaceId != null) {
      return;
    }

    if (distance >
        _defaultCheckInRadiusMeters) {
      return;
    }

    if (_currentPosition == null) {
      return;
    }

    if (mounted) {
      setState(() {
        _collectingPlaceId = placeId;
      });
    }

    try {
      // --------------------------------------------------------
      // CHECK DUPLICATE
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

            _attractions.removeWhere(
                  (item) =>
              item['id']?.toString() == placeId,
            );

            if (_detectedPlaceId == placeId) {
              _detectedPlaceId = null;
            }

            _collectingPlaceId = null;
          });
        }

        return;
      }

      // --------------------------------------------------------
      // GET CHECK-IN RULE
      // --------------------------------------------------------

      final rule =
      await DatabaseLink.client
          .from('xp_rules')
          .select(
        'xp_value, points_value',
      )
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

      final int pointsAwarded =
      rule != null &&
          rule['points_value'] is num
          ? (rule['points_value'] as num).toInt()
          : 0;

      // --------------------------------------------------------
      // INSERT CHECK-IN
      // --------------------------------------------------------

      final checkIn =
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
      })
          .select('id')
          .single();

      final String checkInId =
      checkIn['id'].toString();

      // --------------------------------------------------------
      // UPDATE XP
      // --------------------------------------------------------

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select('xp')
          .eq('id', user.id)
          .single();

      final int currentXp =
      profile['xp'] is num
          ? (profile['xp'] as num).toInt()
          : 0;

      final int newXp =
          currentXp + xpAwarded;

      await DatabaseLink.client
          .from('profiles')
          .update({
        'xp': newXp,
      })
          .eq('id', user.id);

      // --------------------------------------------------------
      // UPDATE POINTS
      // --------------------------------------------------------

      if (pointsAwarded > 0) {
        await DatabaseLink.client.rpc(
          'award_points',
          params: {
            'p_user_id': user.id,
            'p_source_type': 'check_in',
            'p_source_id': checkInId,
            'p_points': pointsAwarded,
            'p_description':
            'Tourism attraction check-in',
          },
        );
      }

      // --------------------------------------------------------
      // GET FINAL BALANCE
      // --------------------------------------------------------

      final updatedProfile =
      await DatabaseLink.client
          .from('profiles')
          .select('xp, points')
          .eq('id', user.id)
          .single();

      final int updatedXp =
      updatedProfile['xp'] is num
          ? (updatedProfile['xp'] as num).toInt()
          : newXp;

      final int updatedPoints =
      updatedProfile['points'] is num
          ? (updatedProfile['points'] as num).toInt()
          : _userPoints;

      if (!mounted) return;

      // --------------------------------------------------------
      // UPDATE UI
      // --------------------------------------------------------

      setState(() {
        _collectedPlaceIds.add(placeId);

        _userXp = updatedXp;
        _userPoints = updatedPoints;

        _attractions.removeWhere(
              (item) =>
          item['id']?.toString() == placeId,
        );

        if (_detectedPlaceId == placeId) {
          _detectedPlaceId = null;
        }

        _collectingPlaceId = null;
      });

      // --------------------------------------------------------
      // APP STATE
      // --------------------------------------------------------

      state.userXp = updatedXp;
      state.setUserPoints(updatedPoints);

      // --------------------------------------------------------
      // SOUND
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
          'Reward sound failed: $e',
        );
      }

      // --------------------------------------------------------
      // SHOW ONE REWARD ANIMATION ONLY
      //
      // IMPORTANT:
      // There is NO _showRewardDialog() anymore.
      // --------------------------------------------------------

      await _showCollectionAnimationEffect(
        xp: xpAwarded,
        points: pointsAwarded,
      );
    } catch (e) {
      debugPrint(
        'Automatic check-in failed: $e',
      );

      if (mounted) {
        setState(() {
          _collectingPlaceId = null;
        });

        _showMessage(
          'Unable to complete automatic check-in.',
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
  // HISTORY
  // ============================================================

  Future<void> _showCheckInHistory() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) return;

    try {
      final response =
      await DatabaseLink.client
          .from('xp_checkins')
          .select(
        'id, place_id, xp_awarded, '
            'distance_from_place_m, '
            'created_at, '
            'places(name, city, state, image_url)',
      )
          .eq('user_id', user.id)
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> history =
      List<Map<String, dynamic>>.from(
        response,
      );

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          return _buildHistorySheet(history);
        },
      );
    } catch (e) {
      debugPrint(
        'Failed to load check-in history: $e',
      );

      if (mounted) {
        _showMessage(
          'Unable to load check-in history.',
          isError: true,
        );
      }
    }
  }

  // ============================================================
  // HISTORY SHEET
  // ============================================================

  Widget _buildHistorySheet(
      List<Map<String, dynamic>> history,
      ) {
    return Container(
      height:
      MediaQuery.of(context).size.height *
          0.82,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),

            Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius:
                BorderRadius.circular(20),
              ),
            ),

            Padding(
              padding:
              const EdgeInsets.fromLTRB(
                20,
                18,
                16,
                12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color:
                      MalaysiaGoColors
                          .softBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      color:
                      MalaysiaGoColors
                          .primaryBlue,
                      size: 25,
                    ),
                  ),

                  const SizedBox(width: 12),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Check-in History',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight:
                            FontWeight.w900,
                            color:
                            MalaysiaGoColors
                                .navy,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Places you have already discovered',
                          style: TextStyle(
                            fontSize: 12,
                            color:
                            MalaysiaGoColors
                                .greyText,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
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
                    child: Text(
                      '${history.length}',
                      style: const TextStyle(
                        fontWeight:
                        FontWeight.w900,
                        color:
                        MalaysiaGoColors
                            .green,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            Expanded(
              child: history.isEmpty
                  ? _buildEmptyHistory()
                  : ListView.builder(
                padding:
                const EdgeInsets.fromLTRB(
                  16,
                  14,
                  16,
                  30,
                ),
                itemCount: history.length,
                itemBuilder:
                    (context, index) {
                  return _buildHistoryItem(
                    history[index],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HISTORY ITEM
  // ============================================================

  Widget _buildHistoryItem(
      Map<String, dynamic> item,
      ) {
    final dynamic placeData =
    item['places'];

    Map<String, dynamic>? place;

    if (placeData is Map) {
      place =
      Map<String, dynamic>.from(placeData);
    }

    final String placeName =
        place?['name']?.toString() ??
            'Unknown attraction';

    final String city =
        place?['city']?.toString() ?? '';

    final String stateName =
        place?['state']?.toString() ?? '';

    final String location = [
      city,
      stateName,
    ]
        .where(
          (value) =>
      value.trim().isNotEmpty,
    )
        .join(', ');

    final String imageUrl =
        place?['image_url']?.toString() ?? '';

    final int xp =
    item['xp_awarded'] is num
        ? (item['xp_awarded'] as num)
        .toInt()
        : 0;

    final double distance =
    item['distance_from_place_m'] is num
        ? (item['distance_from_place_m']
    as num)
        .toDouble()
        : 0;

    final DateTime? date =
    DateTime.tryParse(
      item['created_at']?.toString() ?? '',
    );

    return Container(
      margin:
      const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border: Border.all(
          color:
          MalaysiaGoColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.035,
            ),
            blurRadius: 8,
            offset:
            const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius:
            BorderRadius.circular(14),
            child: Container(
              width: 68,
              height: 68,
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
                  );
                },
              )
                  : const Icon(
                Icons
                    .landscape_rounded,
                color:
                MalaysiaGoColors
                    .greyText,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  placeName,
                  maxLines: 2,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    MalaysiaGoColors.navy,
                  ),
                ),

                if (location.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    location,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color:
                      MalaysiaGoColors
                          .greyText,
                    ),
                  ),
                ],

                const SizedBox(height: 7),

                Row(
                  children: [
                    Container(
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
                          8,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Icon(
                            Icons
                                .check_circle_rounded,
                            size: 12,
                            color:
                            MalaysiaGoColors
                                .green,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'CHECKED IN',
                            style: TextStyle(
                              fontSize: 8,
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
                    ),

                    const SizedBox(width: 7),

                    if (date != null)
                      Text(
                        _formatHistoryDate(
                          date,
                        ),
                        style:
                        const TextStyle(
                          fontSize: 10,
                          color:
                          MalaysiaGoColors
                              .greyText,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Column(
            crossAxisAlignment:
            CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 17,
                    color:
                    MalaysiaGoColors
                        .goldDark,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '+$xp XP',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight:
                      FontWeight.w800,
                      color:
                      MalaysiaGoColors
                          .goldDark,
                    ),
                  ),
                ],
              ),

              if (distance > 0) ...[
                const SizedBox(height: 5),
                Text(
                  '${distance.round()} m',
                  style: const TextStyle(
                    fontSize: 9,
                    color:
                    MalaysiaGoColors
                        .greyText,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY HISTORY
  // ============================================================

  Widget _buildEmptyHistory() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration:
              const BoxDecoration(
                color:
                MalaysiaGoColors
                    .softBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.history_rounded,
                size: 40,
                color:
                MalaysiaGoColors
                    .primaryBlue,
              ),
            ),

            const SizedBox(height: 18),

            const Text(
              'No check-in history yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight:
                FontWeight.w800,
                color:
                MalaysiaGoColors.navy,
              ),
            ),

            const SizedBox(height: 7),

            const Text(
              'Visit a tourism attraction to start collecting XP.',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color:
                MalaysiaGoColors
                    .greyText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // FORMAT HISTORY DATE
  // ============================================================

  String _formatHistoryDate(
      DateTime date,
      ) {
    final local = date.toLocal();

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${local.day} '
        '${months[local.month - 1]} '
        '${local.year}';
  }

  // ============================================================
  // COLLECTION ANIMATION
  // ============================================================

  Future<void> _showCollectionAnimationEffect({
    required int xp,
    required int points,
  }) async {
    if (!mounted) return;

    setState(() {
      _animationXp = xp;
      _animationPoints = points;
      _showCollectionAnimation = true;
    });

    // Start confetti immediately.
    _confettiController.play();

    await Future.delayed(
      const Duration(milliseconds: 2800),
    );

    if (!mounted) return;

    setState(() {
      _showCollectionAnimation = false;
    });
  }

  // ============================================================
  // COLLECTION ANIMATION UI
  // ============================================================

  Widget _buildCollectionAnimation() {
    return Positioned.fill(
      child: Container(
        color:
        Colors.black.withOpacity(0.38),
        child: Stack(
          children: [
            // ----------------------------------------------------
            // LEFT CONFETTI
            // ----------------------------------------------------

            Align(
              alignment: Alignment.topLeft,
              child: ConfettiWidget(
                confettiController:
                _confettiController,
                blastDirection: 0.45,
                blastDirectionality:
                BlastDirectionality
                    .directional,
                emissionFrequency: 0.08,
                numberOfParticles: 18,
                maxBlastForce: 35,
                minBlastForce: 15,
                gravity: 0.25,
                shouldLoop: false,
                particleDrag: 0.05,
                minimumSize:
                const Size(6, 6),
                maximumSize:
                const Size(12, 12),
                colors: const [
                  MalaysiaGoColors
                      .yellow,
                  MalaysiaGoColors
                      .primaryBlue,
                  MalaysiaGoColors
                      .green,
                  Colors.orange,
                  Colors.pink,
                  Colors.purple,
                ],
              ),
            ),

            // ----------------------------------------------------
            // RIGHT CONFETTI
            // ----------------------------------------------------

            Align(
              alignment: Alignment.topRight,
              child: ConfettiWidget(
                confettiController:
                _confettiController,
                blastDirection: 2.7,
                blastDirectionality:
                BlastDirectionality
                    .directional,
                emissionFrequency: 0.08,
                numberOfParticles: 18,
                maxBlastForce: 35,
                minBlastForce: 15,
                gravity: 0.25,
                shouldLoop: false,
                particleDrag: 0.05,
                minimumSize:
                const Size(6, 6),
                maximumSize:
                const Size(12, 12),
                colors: const [
                  MalaysiaGoColors
                      .yellow,
                  MalaysiaGoColors
                      .primaryBlue,
                  MalaysiaGoColors
                      .green,
                  Colors.orange,
                  Colors.pink,
                  Colors.purple,
                ],
              ),
            ),

            // ----------------------------------------------------
            // REWARD CARD
            // ----------------------------------------------------

            Center(
              child:
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0.65,
                  end: 1.0,
                ),
                duration:
                const Duration(
                  milliseconds: 650,
                ),
                curve:
                Curves.easeOutBack,
                builder: (
                    context,
                    scale,
                    child,
                    ) {
                  return Transform.scale(
                    scale: scale,
                    child: child,
                  );
                },
                child: Container(
                  margin:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 35,
                  ),
                  padding:
                  const EdgeInsets.all(
                    28,
                  ),
                  decoration:
                  BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      28,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                        Colors.black
                            .withOpacity(
                          0.18,
                        ),
                        blurRadius: 30,
                        offset:
                        const Offset(
                          0,
                          12,
                        ),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      // CHECK ICON
                      TweenAnimationBuilder<
                          double>(
                        tween: Tween(
                          begin: 0.0,
                          end: 1.0,
                        ),
                        duration:
                        const Duration(
                          milliseconds: 750,
                        ),
                        curve:
                        Curves.elasticOut,
                        builder: (
                            context,
                            value,
                            child,
                            ) {
                          return Transform.scale(
                            scale: value,
                            child: child,
                          );
                        },
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration:
                          const BoxDecoration(
                            color:
                            MalaysiaGoColors
                                .greenSoft,
                            shape:
                            BoxShape.circle,
                          ),
                          child:
                          const Icon(
                            Icons
                                .check_rounded,
                            color:
                            MalaysiaGoColors
                                .green,
                            size: 50,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      const Text(
                        'Reward Collected!',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight:
                          FontWeight
                              .w900,
                          color:
                          MalaysiaGoColors
                              .navy,
                        ),
                      ),

                      const SizedBox(
                        height: 6,
                      ),

                      const Text(
                        'Great job! You discovered a new place.',
                        textAlign:
                        TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color:
                          MalaysiaGoColors
                              .greyText,
                        ),
                      ),

                      const SizedBox(
                        height: 22,
                      ),

                      Row(
                        children: [
                          Expanded(
                            child:
                            _buildAnimatedReward(
                              icon: Icons
                                  .star_rounded,
                              value:
                              '+$_animationXp',
                              label: 'XP',
                              color:
                              MalaysiaGoColors
                                  .goldDark,
                            ),
                          ),

                          const SizedBox(
                            width: 12,
                          ),

                          Expanded(
                            child:
                            _buildAnimatedReward(
                              icon: Icons
                                  .confirmation_number_rounded,
                              value:
                              '+$_animationPoints',
                              label: 'POINTS',
                              color:
                              MalaysiaGoColors
                                  .primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ANIMATED REWARD
  // ============================================================

  Widget _buildAnimatedReward({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: 0.0,
        end: 1.0,
      ),
      duration:
      const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (
          context,
          animationValue,
          child,
          ) {
        final double safeOpacity =
        animationValue.clamp(0.0, 1.0);

        return Transform.translate(
          offset: Offset(
            0,
            20 * (1 - safeOpacity),
          ),
          child: Opacity(
            opacity: safeOpacity,
            child: child,
          ),
        );
      },
      child: Container(
        padding:
        const EdgeInsets.symmetric(
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color:
          color.withOpacity(0.08),
          borderRadius:
          BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: color,
              size: 27,
            ),

            const SizedBox(height: 5),

            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight:
                FontWeight.w900,
                color: color,
              ),
            ),

            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight:
                FontWeight.w800,
                color:
                MalaysiaGoColors
                    .greyText,
              ),
            ),
          ],
        ),
      ),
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
            tooltip: 'Check-in History',
            onPressed:
            _showCheckInHistory,
            icon: const Icon(
              Icons.history_rounded,
              color:
              MalaysiaGoColors.navy,
            ),
          ),

          IconButton(
            tooltip: 'Retry location',
            onPressed: _retryLocation,
            icon: const Icon(
              Icons.refresh_rounded,
              color:
              MalaysiaGoColors.navy,
            ),
          ),

          const SizedBox(width: 4),
        ],
      ),

      body: Stack(
        children: [
          _isLoading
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

                const SizedBox(
                  height: 18,
                ),

                _buildAttractionsHeader(),

                const SizedBox(
                  height: 10,
                ),

                if (_attractions.isEmpty)
                  _buildNoNearbyAttractions()
                else
                  ..._attractions.map(
                    _buildAttractionCard,
                  ),
              ],
            ),
          ),

          if (_showCollectionAnimation)
            _buildCollectionAnimation(),
        ],
      ),
    );
  }

  // ============================================================
  // NO NEARBY ATTRACTIONS
  // ============================================================

  Widget _buildNoNearbyAttractions() {
    return Container(
      padding:
      const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color:
          MalaysiaGoColors.cardBorder,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration:
            const BoxDecoration(
              color:
              MalaysiaGoColors
                  .greenSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color:
              MalaysiaGoColors.green,
              size: 38,
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'All nearby places collected!',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight:
              FontWeight.w800,
              color:
              MalaysiaGoColors.navy,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Your completed check-ins are available in History.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color:
              MalaysiaGoColors.greyText,
            ),
          ),

          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed:
            _showCheckInHistory,
            icon: const Icon(
              Icons.history_rounded,
            ),
            label: const Text(
              'View History',
            ),
            style:
            OutlinedButton.styleFrom(
              foregroundColor:
              MalaysiaGoColors
                  .primaryBlue,
              side: const BorderSide(
                color:
                MalaysiaGoColors
                    .primaryBlue,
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
        gradient:
        const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            MalaysiaGoColors.deepBlue,
            MalaysiaGoColors.primaryBlue,
          ],
        ),
        borderRadius:
        BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.08,
            ),
            blurRadius: 16,
            offset:
            const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.explore_rounded,
                color: Colors.white,
                size: 28,
              ),
              SizedBox(width: 10),
              Text(
                'Your Rewards',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight:
                  FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            'Explore Malaysia and earn rewards from your check-ins.',
            style: TextStyle(
              fontSize: 13,
              color:
              Colors.white.withOpacity(
                0.85,
              ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child:
                _buildModernBalanceCard(
                  icon:
                  Icons.star_rounded,
                  label: 'XP',
                  value:
                  _userXp.toString(),
                  iconColor:
                  const Color(
                    0xFFFFC107,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child:
                _buildModernBalanceCard(
                  icon: Icons
                      .confirmation_number_rounded,
                  label: 'POINTS',
                  value:
                  _userPoints.toString(),
                  iconColor:
                  const Color(
                    0xFF7DD3FC,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BALANCE CARD
  // ============================================================

  Widget _buildModernBalanceCard({
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
  }) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color:
        Colors.white.withOpacity(
          0.14,
        ),
        borderRadius:
        BorderRadius.circular(16),
        border: Border.all(
          color:
          Colors.white.withOpacity(
            0.18,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration:
            BoxDecoration(
              color:
              Colors.white.withOpacity(
                0.14,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 23,
            ),
          ),

          const SizedBox(width: 10),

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
                    FontWeight.w800,
                    color:
                    Colors.white
                        .withOpacity(
                      0.75,
                    ),
                    letterSpacing: 0.5,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  value,
                  style:
                  const TextStyle(
                    fontSize: 21,
                    fontWeight:
                    FontWeight.w900,
                    color: Colors.white,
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
  // ATTRACTION HEADER
  // ============================================================

  Widget _buildAttractionsHeader() {
    return const Text(
      'Nearby Attractions',
      style: TextStyle(
        fontSize: 19,
        fontWeight:
        FontWeight.w800,
        color:
        MalaysiaGoColors.navy,
      ),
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
          color: isDetected
              ? MalaysiaGoColors.green
              .withOpacity(0.45)
              : MalaysiaGoColors
              .cardBorder,
          width:
          isDetected ? 1.5 : 1,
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
                  // ------------------------------------------------
                  // PLACE NAME
                  //
                  // NEAREST BADGE REMOVED.
                  // ------------------------------------------------

                  Text(
                    place['name']
                        ?.toString() ??
                        'Unknown attraction',
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      fontSize: 16,
                      fontWeight:
                      FontWeight.w800,
                      color:
                      MalaysiaGoColors
                          .navy,
                    ),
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

                  if (_currentPosition !=
                      null)
                    Row(
                      children: [
                        Icon(
                          Icons
                              .location_on_outlined,
                          size: 15,
                          color: withinRange
                              ? MalaysiaGoColors
                              .green
                              : MalaysiaGoColors
                              .greyText,
                        ),

                        const SizedBox(
                          width: 4,
                        ),

                        Text(
                          _formatDistance(
                            distance,
                          ),
                          style:
                          TextStyle(
                            fontSize: 12,
                            fontWeight:
                            FontWeight
                                .w600,
                            color: withinRange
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
                          MalaysiaGoColors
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
                            const Icon(
                              Icons
                                  .auto_awesome_rounded,
                              size: 15,
                              color:
                              MalaysiaGoColors
                                  .goldDark,
                            ),

                            const SizedBox(
                              width: 4,
                            ),

                            Text(
                              withinRange
                                  ? 'Auto check-in ready'
                                  : 'Auto check-in',
                              style:
                              const TextStyle(
                                fontSize: 11,
                                fontWeight:
                                FontWeight
                                    .w700,
                                color:
                                MalaysiaGoColors
                                    .goldDark,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      if (isCollecting)
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2,
                            color:
                            MalaysiaGoColors
                                .primaryBlue,
                          ),
                        )
                      else if (withinRange)
                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 10,
                            vertical: 7,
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
                            'CHECKING IN...',
                            style:
                            TextStyle(
                              fontSize: 10,
                              fontWeight:
                              FontWeight
                                  .w800,
                              color:
                              MalaysiaGoColors
                                  .green,
                            ),
                          ),
                        )
                      else
                        Text(
                          'Too Far',
                          style:
                          TextStyle(
                            fontSize: 11,
                            fontWeight:
                            FontWeight
                                .w700,
                            color: Colors
                                .grey
                                .shade600,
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