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
  State<XpProgressionPage> createState() => _XpProgressionPageState();
}

class _XpProgressionPageState extends State<XpProgressionPage> {
  final AppState state = AppState.instance;

  Position? _currentPosition;

  bool _isLoading = true;
  bool _isLoadingLocation = false;
  bool _isCollecting = false;

  String _userName = 'Explorer';
  int _userXp = 0;
  int _userPoints = 0;

  List<Map<String, dynamic>> _attractions = [];

  // Radius is currently controlled by the application.
  // Your places table does not have a radius column.
  static const double _defaultCheckInRadiusMeters = 100.0;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializePage();
    });
  }

  Future<void> _initializePage() async {
    await _loadUserData();
    await _loadAttractions();
    await _requestLocationAndDetect();
  }

  // ============================================================
  // LOAD USER DATA
  // ============================================================

  Future<void> _loadUserData() async {
    try {
      final user = DatabaseLink.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _userName = 'Explorer';
          _userXp = 0;
          _userPoints = 0;
        });

        return;
      }

      final response = await DatabaseLink.client
          .from('profiles')
          .select('full_name, xp, points')
          .eq('id', user.id)
          .maybeSingle();

      if (response != null) {
        final String databaseName =
            (response['full_name'] as String?)?.trim() ?? '';

        final int databaseXp = (response['xp'] as num?)?.toInt() ?? 0;
        final int databasePoints =
            (response['points'] as num?)?.toInt() ?? 0;

        if (!mounted) return;

        setState(() {
          _userName =
          databaseName.isEmpty ? 'Explorer' : databaseName;
          _userXp = databaseXp;
          _userPoints = databasePoints;
        });

        // Keep AppState synchronized with Supabase.
        state.userName = _userName;
        state.userXp = _userXp;
        state.setUserPoints(_userPoints);
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');

      if (!mounted) return;

      setState(() {
        _userName = state.userName.isEmpty ? 'Explorer' : state.userName;
        _userXp = state.userXp;
        _userPoints = state.userPoints;
      });
    }
  }

  // ============================================================
  // LOAD ATTRACTIONS FROM SUPABASE
  // ============================================================

  Future<void> _loadAttractions() async {
    try {
      final response = await DatabaseLink.client
          .from('places')
          .select(
        'id, name, city, state, address, description, '
            'latitude, longitude, image_url, image_path, '
            'place_type, is_active',
      )
          .eq('is_active', true)
          .order('name');

      final List<Map<String, dynamic>> loadedPlaces = [];

      for (final item in response) {
        final Map<String, dynamic> place =
        Map<String, dynamic>.from(item);

        final double? latitude =
        (place['latitude'] as num?)?.toDouble();

        final double? longitude =
        (place['longitude'] as num?)?.toDouble();

        if (latitude == null || longitude == null) {
          continue;
        }

        loadedPlaces.add(place);
      }

      if (!mounted) return;

      setState(() {
        _attractions = loadedPlaces;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading attractions: $e');

      if (!mounted) return;

      setState(() {
        _attractions = [];
        _isLoading = false;
      });

      _showMessage(
        'Unable to load attractions.',
        isError: true,
      );
    }
  }

  // ============================================================
  // LOCATION PERMISSION + GPS
  // ============================================================

  Future<void> _requestLocationAndDetect() async {
    if (_isLoadingLocation) return;

    setState(() {
      _isLoadingLocation = true;
    });

    try {
      bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (mounted) {
          _showMessage(
            'Please turn on location services to collect XP.',
            isError: true,
          );
        }

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        // This triggers the NORMAL Android location permission prompt.
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (mounted) {
          _showMessage(
            'Location permission was denied.',
            isError: true,
          );
        }

        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          _showMessage(
            'Location permission is permanently denied. '
                'Enable it in Android Settings.',
            isError: true,
          );
        }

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
    } catch (e) {
      debugPrint('Location error: $e');

      if (mounted) {
        _showMessage(
          'Unable to detect your current location.',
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
  // DISTANCE CALCULATION
  // ============================================================

  double _distanceToPlace(
      Map<String, dynamic> place,
      ) {
    if (_currentPosition == null) {
      return double.infinity;
    }

    final double latitude =
    (place['latitude'] as num).toDouble();

    final double longitude =
    (place['longitude'] as num).toDouble();

    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      latitude,
      longitude,
    );
  }

  bool _isWithinRange(
      Map<String, dynamic> place,
      ) {
    return _distanceToPlace(place) <=
        _defaultCheckInRadiusMeters;
  }

  // ============================================================
  // XP RULE
  // ============================================================

  Future<int> _getAttractionXp() async {
    try {
      final response = await DatabaseLink.client
          .from('xp_rules')
          .select('xp_value')
          .eq('activity_name', 'Attraction Check-in')
          .maybeSingle();

      if (response != null) {
        final int xp =
            (response['xp_value'] as num?)?.toInt() ?? 0;

        if (xp > 0) {
          return xp;
        }
      }
    } catch (e) {
      debugPrint('Error loading XP rule: $e');
    }

    // Fallback if the XP rule has not been created yet.
    return 50;
  }

  // ============================================================
  // CHECK WHETHER USER ALREADY COLLECTED XP
  // ============================================================

  Future<bool> _hasAlreadyCollected(
      String userId,
      String placeId,
      ) async {
    final response = await DatabaseLink.client
        .from('xp_checkins')
        .select('id')
        .eq('user_id', userId)
        .eq('place_id', placeId)
        .maybeSingle();

    return response != null;
  }

  // ============================================================
  // COLLECT XP
  // ============================================================

  Future<void> _collectXp(
      Map<String, dynamic> place,
      ) async {
    if (_isCollecting) return;

    final user = DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please log in before collecting XP.',
        isError: true,
      );
      return;
    }

    if (_currentPosition == null) {
      _showMessage(
        'Your location could not be detected.',
        isError: true,
      );
      return;
    }

    final String placeId = place['id'].toString();
    final String placeName = place['name'].toString();

    final double distance = _distanceToPlace(place);

    if (distance > _defaultCheckInRadiusMeters) {
      _showMessage(
        'You are not close enough to $placeName yet.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isCollecting = true;
    });

    try {
      // --------------------------------------------------------
      // 1. Check duplicate
      // --------------------------------------------------------

      final bool alreadyCollected =
      await _hasAlreadyCollected(
        user.id,
        placeId,
      );

      if (alreadyCollected) {
        _showMessage(
          'You already collected XP from $placeName.',
          isError: true,
        );

        return;
      }

      // --------------------------------------------------------
      // 2. Get XP amount from xp_rules
      // --------------------------------------------------------

      final int xpAwarded =
      await _getAttractionXp();

      // --------------------------------------------------------
      // 3. Save check-in
      // --------------------------------------------------------

      await DatabaseLink.client
          .from('xp_checkins')
          .insert({
        'user_id': user.id,
        'place_id': placeId,
        'xp_awarded': xpAwarded,
        'checkin_latitude': _currentPosition!.latitude,
        'checkin_longitude': _currentPosition!.longitude,
        'distance_from_place_m': distance,
        'verification_method': 'location',
      });

      // --------------------------------------------------------
      // 4. Get latest user XP from database
      // --------------------------------------------------------

      final profileResponse = await DatabaseLink.client
          .from('profiles')
          .select('xp, points')
          .eq('id', user.id)
          .maybeSingle();

      final int currentXp =
          (profileResponse?['xp'] as num?)?.toInt() ?? 0;

      final int currentPoints =
          (profileResponse?['points'] as num?)?.toInt() ?? 0;

      final int newXp = currentXp + xpAwarded;
      final int newPoints = currentPoints + xpAwarded;

      // --------------------------------------------------------
      // 5. Update profile
      // --------------------------------------------------------

      await DatabaseLink.client
          .from('profiles')
          .update({
        'xp': newXp,
        'points': newPoints,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
          .eq('id', user.id);

      // --------------------------------------------------------
      // 6. Update AppState
      // --------------------------------------------------------

      state.userXp = newXp;
      state.setUserPoints(newPoints);

      if (!mounted) return;

      setState(() {
        _userXp = newXp;
        _userPoints = newPoints;
      });

      _showMessage(
        '+$xpAwarded XP collected from $placeName!',
      );
    } catch (e) {
      debugPrint('Error collecting XP: $e');

      if (mounted) {
        _showMessage(
          'Unable to collect XP. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCollecting = false;
        });
      }
    }
  }

  // ============================================================
  // LEVEL CALCULATION
  // ============================================================

  int get _userLevel {
    return (_userXp / 5000).floor() + 1;
  }

  double get _levelProgress {
    final int currentLevelXp = _userXp % 5000;
    return currentLevelXp / 5000;
  }

  int get _xpToNextLevel {
    return 5000 - (_userXp % 5000);
  }

  String get _userRole {
    if (_userLevel >= 10) return 'Legend';
    if (_userLevel >= 5) return 'Trailblazer';
    if (_userLevel >= 3) return 'Adventurer';
    return 'Explorer';
  }

  // ============================================================
  // UI HELPERS
  // ============================================================

  String _formatDistance(double distance) {
    if (distance < 1000) {
      return '${distance.round()} m away';
    }

    return '${(distance / 1000).toStringAsFixed(1)} km away';
  }

  String _displayName() {
    final String name = _userName.trim();

    if (name.isEmpty) {
      return 'Explorer';
    }

    // Use first name for the greeting.
    final List<String> parts = name.split(RegExp(r'\s+'));

    return parts.first;
  }

  String _getGreeting() {
    final int hour = DateTime.now().hour;

    if (hour < 12) {
      return 'Good morning';
    }

    if (hour < 18) {
      return 'Good afternoon';
    }

    return 'Good evening';
  }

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
          backgroundColor:
          isError ? Colors.red.shade700 : MalaysiaGoColors.green,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: MalaysiaGoColors.navy,
            ),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _loadUserData();
            await _loadAttractions();
            await _requestLocationAndDetect();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeader(),
              ),

              SliverToBoxAdapter(
                child: _buildXpHero(),
              ),

              SliverToBoxAdapter(
                child: _buildStats(),
              ),

              SliverToBoxAdapter(
                child: _buildNearbyTitle(),
              ),

              _buildAttractionsList(),

              const SliverToBoxAdapter(
                child: SizedBox(height: 30),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_getGreeting()}, ${_displayName()}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: MalaysiaGoColors.navy,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Explore Malaysia and earn XP',
                  style: TextStyle(
                    fontSize: 14,
                    color: MalaysiaGoColors.greyText,
                  ),
                ),
              ],
            ),
          ),

          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: MalaysiaGoColors.softBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.stars_rounded,
              color: MalaysiaGoColors.yellow,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // XP HERO
  // ============================================================

  Widget _buildXpHero() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            MalaysiaGoColors.deepBlue,
            MalaysiaGoColors.navy,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: MalaysiaGoColors.yellow,
                  size: 28,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Level $_userLevel',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _userRole,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$_userXp',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(bottom: 3),
                child: Text(
                  'XP',
                  style: TextStyle(
                    color: MalaysiaGoColors.yellow,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _levelProgress,
              minHeight: 9,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: const AlwaysStoppedAnimation<Color>(
                MalaysiaGoColors.yellow,
              ),
            ),
          ),

          const SizedBox(height: 10),

          Text(
            '$_xpToNextLevel XP to Level ${_userLevel + 1}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATS
  // ============================================================

  Widget _buildStats() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              icon: Icons.bolt_rounded,
              title: 'Total XP',
              value: '$_userXp',
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: _buildStatCard(
              icon: Icons.redeem_rounded,
              title: 'Points',
              value: '$_userPoints',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: MalaysiaGoColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: MalaysiaGoColors.softBlue,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: MalaysiaGoColors.primaryBlue,
              size: 22,
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: MalaysiaGoColors.greyText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: MalaysiaGoColors.navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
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
  // NEARBY TITLE
  // ============================================================

  Widget _buildNearbyTitle() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 14),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nearby XP',
                  style: TextStyle(
                    color: MalaysiaGoColors.navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Visit attractions to collect XP',
                  style: TextStyle(
                    color: MalaysiaGoColors.greyText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          if (_isLoadingLocation)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // ATTRACTION LIST
  // ============================================================

  Widget _buildAttractionsList() {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (_attractions.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 30),
          child: Center(
            child: Text(
              'No attractions are currently available.',
              style: TextStyle(
                color: MalaysiaGoColors.greyText,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    // Show nearest attractions first when GPS is available.
    final List<Map<String, dynamic>> sortedAttractions =
    List<Map<String, dynamic>>.from(_attractions);

    if (_currentPosition != null) {
      sortedAttractions.sort(
            (a, b) => _distanceToPlace(a)
            .compareTo(_distanceToPlace(b)),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
              (context, index) {
            final Map<String, dynamic> place =
            sortedAttractions[index];

            return _buildAttractionCard(place);
          },
          childCount: sortedAttractions.length,
        ),
      ),
    );
  }

  // ============================================================
  // ATTRACTION CARD
  // ============================================================

  Widget _buildAttractionCard(
      Map<String, dynamic> place,
      ) {
    final String name =
        place['name']?.toString() ?? 'Attraction';

    final String city =
        place['city']?.toString() ?? '';

    final String description =
        place['description']?.toString() ?? '';

    final String imageUrl =
        place['image_url']?.toString() ?? '';

    final double distance =
    _distanceToPlace(place);

    final bool hasLocation =
        _currentPosition != null;

    final bool withinRange =
        hasLocation && _isWithinRange(place);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: withinRange
              ? MalaysiaGoColors.green.withValues(alpha: 0.45)
              : MalaysiaGoColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPlaceImage(imageUrl),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MalaysiaGoColors.navy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),

                      if (withinRange)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: MalaysiaGoColors.greenSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'NEARBY',
                            style: TextStyle(
                              color: MalaysiaGoColors.green,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),

                  if (city.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: MalaysiaGoColors.greyText,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            city,
                            style: const TextStyle(
                              color: MalaysiaGoColors.greyText,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MalaysiaGoColors.greyText,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      if (hasLocation)
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                withinRange
                                    ? Icons.gps_fixed_rounded
                                    : Icons.near_me_outlined,
                                size: 15,
                                color: withinRange
                                    ? MalaysiaGoColors.green
                                    : MalaysiaGoColors.greyText,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  _formatDistance(distance),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: withinRange
                                        ? MalaysiaGoColors.green
                                        : MalaysiaGoColors.greyText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const Expanded(
                          child: Text(
                            'Location required',
                            style: TextStyle(
                              color: MalaysiaGoColors.greyText,
                              fontSize: 11,
                            ),
                          ),
                        ),

                      const SizedBox(width: 8),

                      SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          onPressed:
                          withinRange && !_isCollecting
                              ? () => _collectXp(place)
                              : null,
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            'Collect XP',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                            MalaysiaGoColors.primaryBlue,
                            disabledBackgroundColor:
                            const Color(0xFFE9EDF3),
                            disabledForegroundColor:
                            MalaysiaGoColors.greyText,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(11),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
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

  Widget _buildPlaceImage(String imageUrl) {
    if (imageUrl.isEmpty) {
      return Container(
        width: 90,
        height: 90,
        decoration: BoxDecoration(
          color: MalaysiaGoColors.softBlue,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(
          Icons.place_rounded,
          color: MalaysiaGoColors.primaryBlue,
          size: 32,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: Image.network(
        imageUrl,
        width: 90,
        height: 90,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 90,
            height: 90,
            color: MalaysiaGoColors.softBlue,
            child: const Icon(
              Icons.place_rounded,
              color: MalaysiaGoColors.primaryBlue,
              size: 32,
            ),
          );
        },
      ),
    );
  }
}