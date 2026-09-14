import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'festival_culture.dart';

// ============================================================
// RESPONSIVE HELPERS
//
// Baseline design: 390 x 844. Values are scaled from the actual
// running phone size and clamped so the UI stays readable on
// compact phones and does not become oversized on large phones.
// ============================================================

double _rw(BuildContext context, double value) {
  final double scale =
  (MediaQuery.sizeOf(context).width / 390.0).clamp(0.82, 1.18).toDouble();
  return value * scale;
}

double _rh(BuildContext context, double value) {
  final double scale =
  (MediaQuery.sizeOf(context).height / 844.0).clamp(0.78, 1.16).toDouble();
  return value * scale;
}

double _rf(BuildContext context, double value) {
  final double widthScale =
  (MediaQuery.sizeOf(context).width / 390.0).clamp(0.88, 1.14).toDouble();
  return value * widthScale;
}

bool _isCompactPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 360;

bool _isShortPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).height < 700;

// ============================================================
// FESTIVAL FOOD TRAIL PAGE
//
// Dynamic behaviour:
// - Loads ALL festivals for the selected month.
// - If a month has 2+ festivals, the top festival bar becomes a
//   dropdown.
// - Switching festival reloads restaurant recommendations,
//   markers and bottom-sheet content.
// - Culture filters are generated automatically from restaurant
//   data: All + unique cultures.
// - If only one culture exists, the filter row is hidden.
// - Responsive across compact, standard, tall and large phones.
// - Collapsed sheet has a larger grab area and tap-to-expand.
// ============================================================

class FestivalFoodTrailPage extends StatefulWidget {
  const FestivalFoodTrailPage({
    super.key,
    required this.festival,
  });

  final FestivalCulture festival;

  @override
  State<FestivalFoodTrailPage> createState() =>
      _FestivalFoodTrailPageState();
}

class _FestivalFoodTrailPageState
    extends State<FestivalFoodTrailPage> {
  static const Color _navy = Color(0xFF07156A);
  static const Color _softText = Color(0xFF6B7896);

  final MapController _mapController = MapController();
  final DraggableScrollableController _sheetController =
  DraggableScrollableController();

  late FestivalCulture _selectedFestival;

  List<FestivalCulture> _monthFestivals = [];

  List<FestivalRestaurantRecommendation>
  _allRecommendations = [];

  List<FestivalRestaurantRecommendation>
  _visibleRecommendations = [];

  Position? _currentPosition;

  bool _isLoading = true;
  bool _isLoadingFestivals = true;
  bool _isLocating = false;
  bool _isPickingSurprise = false;

  String? _errorMessage;
  String? _selectedRecommendationId;

  String _selectedCulture = 'All';

  double _sheetSize = 0.43;

  @override
  void initState() {
    super.initState();

    _selectedFestival = widget.festival;

    _loadInitialPage();

    _sheetController.addListener(() {
      if (!_sheetController.isAttached) {
        return;
      }

      final double next = _sheetController.size;

      if ((next - _sheetSize).abs() > 0.003) {
        setState(() {
          _sheetSize = next;
        });
      }
    });
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  // ============================================================
  // INITIAL LOAD
  // ============================================================

  Future<void> _loadInitialPage() async {
    await Future.wait([
      _loadMonthFestivals(),
      _loadUserLocation(
        moveMapAfterLoad: false,
      ),
    ]);

    await _loadRecommendationsForSelectedFestival();
  }

  // ============================================================
  // MONTH FESTIVALS
  // ============================================================

  Future<void> _loadMonthFestivals() async {
    if (mounted) {
      setState(() {
        _isLoadingFestivals = true;
      });
    }

    try {
      final List<FestivalCulture> festivals =
      await FestivalCultureService
          .loadAvailableFestivalsForDate(
        month: widget.festival.monthNumber,
      );

      final List<FestivalCulture> result =
      List<FestivalCulture>.from(festivals);

      // Keep the festival used to open this page even if its
      // month query has not returned it for any reason.
      final bool containsSelected = result.any(
            (festival) =>
        festival.id == _selectedFestival.id ||
            festival.slug == _selectedFestival.slug,
      );

      if (!containsSelected) {
        result.insert(0, _selectedFestival);
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _monthFestivals = result;
        _isLoadingFestivals = false;
      });
    } catch (e) {
      debugPrint(
        'FOOD TRAIL MONTH FESTIVAL LOAD ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _monthFestivals = [_selectedFestival];
        _isLoadingFestivals = false;
      });
    }
  }

  // ============================================================
  // LOAD RESTAURANTS FOR CURRENT FESTIVAL
  // ============================================================

  Future<void>
  _loadRecommendationsForSelectedFestival() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _selectedRecommendationId = null;
        _selectedCulture = 'All';
      });
    }

    try {
      final List<FestivalRestaurantRecommendation>
      recommendations =
      await FestivalCultureService
          .loadFestivalRestaurants(
        _selectedFestival.id,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _allRecommendations = recommendations;
        _isLoading = false;
      });

      _sortRecommendations();
      _applyCultureFilter();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }

        _fitMapToRecommendations();
      });
    } catch (e, stackTrace) {
      debugPrint(
        'FESTIVAL FOOD TRAIL LOAD ERROR: $e',
      );
      debugPrint(
        'FESTIVAL FOOD TRAIL STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _allRecommendations = [];
        _visibleRecommendations = [];
        _isLoading = false;
        _errorMessage =
        'Unable to load this festival food trail.';
      });
    }
  }

  // ============================================================
  // SWITCH FESTIVAL
  // ============================================================

  Future<void> _selectFestival(
      FestivalCulture festival,
      ) async {
    if (festival.id == _selectedFestival.id) {
      return;
    }

    setState(() {
      _selectedFestival = festival;
      _selectedCulture = 'All';
      _selectedRecommendationId = null;
    });

    await _loadRecommendationsForSelectedFestival();

    if (!mounted) {
      return;
    }

    if (_sheetController.isAttached) {
      await _sheetController.animateTo(
        0.43,
        duration:
        const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // ============================================================
  // DYNAMIC CULTURE FILTER
  // ============================================================

  List<String> get _cultureFilters {
    final List<String> cultures = [];

    for (final item in _allRecommendations) {
      final String culture =
          item.restaurant.culture?.trim() ?? '';

      if (culture.isEmpty) {
        continue;
      }

      if (!cultures.contains(culture)) {
        cultures.add(culture);
      }
    }

    return ['All', ...cultures];
  }

  bool get _showCultureFilters =>
      _cultureFilters.length > 2;

  void _selectCulture(String culture) {
    if (_selectedCulture == culture) {
      return;
    }

    setState(() {
      _selectedCulture = culture;
      _selectedRecommendationId = null;
    });

    _applyCultureFilter();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _fitMapToRecommendations();
    });
  }

  void _applyCultureFilter() {
    final List<FestivalRestaurantRecommendation>
    filtered;

    if (_selectedCulture == 'All') {
      filtered =
      List<FestivalRestaurantRecommendation>.from(
        _allRecommendations,
      );
    } else {
      filtered = _allRecommendations.where((item) {
        return (item.restaurant.culture ?? '')
            .trim()
            .toLowerCase() ==
            _selectedCulture.trim().toLowerCase();
      }).toList();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _visibleRecommendations = filtered;
    });
  }

  // ============================================================
  // LOCATION
  // ============================================================

  Future<void> _loadUserLocation({
    bool moveMapAfterLoad = true,
  }) async {
    if (_isLocating) {
      return;
    }

    if (mounted) {
      setState(() {
        _isLocating = true;
      });
    }

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission ==
              LocationPermission.deniedForever) {
        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _currentPosition = position;
      });

      _sortRecommendations();
      _applyCultureFilter();

      if (moveMapAfterLoad) {
        _mapController.move(
          LatLng(
            position.latitude,
            position.longitude,
          ),
          14.5,
        );
      }
    } catch (e) {
      debugPrint(
        'FESTIVAL FOOD TRAIL LOCATION ERROR: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLocating = false;
        });
      }
    }
  }

  // ============================================================
  // DISTANCE + SORT
  // ============================================================

  double _distanceToRestaurant(
      CulturalRestaurant restaurant,
      ) {
    final Position? position =
        _currentPosition;

    if (position == null) {
      return double.infinity;
    }

    if (restaurant.latitude == 0 &&
        restaurant.longitude == 0) {
      return double.infinity;
    }

    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      restaurant.latitude,
      restaurant.longitude,
    );
  }

  String _distanceLabel(
      CulturalRestaurant restaurant,
      ) {
    final double metres =
    _distanceToRestaurant(restaurant);

    if (!metres.isFinite) {
      return '';
    }

    if (metres < 1000) {
      return '${metres.round()} m';
    }

    return '${(metres / 1000).toStringAsFixed(1)} km';
  }

  void _sortRecommendations() {
    final List<FestivalRestaurantRecommendation>
    sorted =
    List<FestivalRestaurantRecommendation>.from(
      _allRecommendations,
    );

    sorted.sort((
        FestivalRestaurantRecommendation a,
        FestivalRestaurantRecommendation b,
        ) {
      if (a.isFeatured != b.isFeatured) {
        return a.isFeatured ? -1 : 1;
      }

      if (_currentPosition != null) {
        final int distanceCompare =
        _distanceToRestaurant(a.restaurant)
            .compareTo(
          _distanceToRestaurant(b.restaurant),
        );

        if (distanceCompare != 0) {
          return distanceCompare;
        }
      }

      return a.displayOrder.compareTo(
        b.displayOrder,
      );
    });

    if (!mounted) {
      return;
    }

    setState(() {
      _allRecommendations = sorted;
    });
  }

  // ============================================================
  // MAP
  // ============================================================

  LatLng get _fallbackCenter {
    if (_currentPosition != null) {
      return LatLng(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );
    }

    if (_visibleRecommendations.isNotEmpty) {
      final CulturalRestaurant first =
          _visibleRecommendations.first.restaurant;

      if (first.latitude != 0 ||
          first.longitude != 0) {
        return LatLng(
          first.latitude,
          first.longitude,
        );
      }
    }

    return const LatLng(
      5.4141,
      100.3288,
    );
  }

  void _fitMapToRecommendations() {
    final List<LatLng> points =
    _visibleRecommendations
        .where(
          (item) =>
      item.restaurant.latitude != 0 ||
          item.restaurant.longitude != 0,
    )
        .map(
          (item) => LatLng(
        item.restaurant.latitude,
        item.restaurant.longitude,
      ),
    )
        .toList();

    if (_currentPosition != null) {
      points.add(
        LatLng(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
        ),
      );
    }

    if (points.isEmpty) {
      _mapController.move(
        _fallbackCenter,
        13.4,
      );
      return;
    }

    if (points.length == 1) {
      _mapController.move(
        points.first,
        14.8,
      );
      return;
    }

    try {
      final LatLngBounds bounds =
      LatLngBounds.fromPoints(points);

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding:
          const EdgeInsets.fromLTRB(
            42,
            165,
            42,
            330,
          ),
          maxZoom: 15.8,
        ),
      );
    } catch (e) {
      debugPrint(
        'FESTIVAL FOOD TRAIL MAP FIT ERROR: $e',
      );

      _mapController.move(
        _fallbackCenter,
        13.4,
      );
    }
  }

  Future<void> _focusRestaurant(
      FestivalRestaurantRecommendation
      recommendation,
      ) async {
    final CulturalRestaurant restaurant =
        recommendation.restaurant;

    if (restaurant.latitude == 0 &&
        restaurant.longitude == 0) {
      return;
    }

    setState(() {
      _selectedRecommendationId =
          recommendation.id;
    });

    _mapController.move(
      LatLng(
        restaurant.latitude,
        restaurant.longitude,
      ),
      16.2,
    );

    if (_sheetController.isAttached) {
      await _sheetController.animateTo(
        0.24,
        duration:
        const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // ============================================================
  // SMART BADGES + CULTURAL MICRO-STORY
  // ============================================================

  List<_RestaurantBadgeData> _restaurantBadges(
      FestivalRestaurantRecommendation recommendation,
      ) {
    final CulturalRestaurant restaurant = recommendation.restaurant;
    final List<_RestaurantBadgeData> badges = [];

    if (recommendation.isFeatured) {
      badges.add(
        _RestaurantBadgeData(
          label: 'Featured',
          icon: Icons.star_rounded,
          color: _selectedFestival.accentColor,
        ),
      );
    }

    final double distance = _distanceToRestaurant(restaurant);
    if (distance.isFinite && distance <= 2000) {
      badges.add(
        _RestaurantBadgeData(
          label: distance < 1000
              ? '${distance.round()} m nearby'
              : '${(distance / 1000).toStringAsFixed(1)} km nearby',
          icon: Icons.near_me_rounded,
          color: _selectedFestival.themeColor,
        ),
      );
    }

    final String halal = restaurant.halalStatus?.trim() ?? '';
    final String halalLower = halal.toLowerCase();
    if (halalLower.isNotEmpty &&
        halalLower.contains('halal') &&
        !halalLower.contains('non-halal') &&
        !halalLower.contains('not halal')) {
      badges.add(
        const _RestaurantBadgeData(
          label: 'Halal',
          icon: Icons.verified_rounded,
          color: Color(0xFF149B5A),
        ),
      );
    }

    final String searchable = [
      restaurant.name,
      restaurant.cuisine ?? '',
      recommendation.featuredDishes.join(' '),
      recommendation.culturalNote ?? '',
    ].join(' ').toLowerCase();

    const List<String> dessertKeywords = [
      'mooncake',
      'cake',
      'pastry',
      'biscuit',
      'dessert',
      'sweet',
      'kaya',
      'tau sar',
    ];

    if (dessertKeywords.any(searchable.contains)) {
      badges.add(
        const _RestaurantBadgeData(
          label: 'Dessert Pick',
          icon: Icons.cake_rounded,
          color: Color(0xFFE87924),
        ),
      );
    }

    const List<String> heritageKeywords = [
      'heritage',
      'traditional',
      'kopitiam',
      'hawker',
      'old-school',
      'old school',
    ];

    if (heritageKeywords.any(searchable.contains)) {
      badges.add(
        const _RestaurantBadgeData(
          label: 'Heritage Pick',
          icon: Icons.account_balance_rounded,
          color: Color(0xFF7555B7),
        ),
      );
    }

    final String priceRange = restaurant.priceRange?.trim() ?? '';
    if (priceRange.isNotEmpty) {
      badges.add(
        _RestaurantBadgeData(
          label: priceRange,
          icon: Icons.payments_outlined,
          color: const Color(0xFF4E6A92),
        ),
      );
    }

    return badges.take(4).toList();
  }

  String _whyThisPlace(
      FestivalRestaurantRecommendation recommendation,
      ) {
    final String note = recommendation.culturalNote?.trim() ?? '';
    if (note.isNotEmpty) {
      return note;
    }

    final CulturalRestaurant restaurant = recommendation.restaurant;
    final String cuisine = restaurant.cuisine?.trim() ?? '';
    final String dish = recommendation.featuredDishes.isNotEmpty
        ? recommendation.featuredDishes.first
        : '';

    if (dish.isNotEmpty) {
      return '${restaurant.name} is recommended for ${_selectedFestival.name} because it gives visitors a chance to try $dish while exploring ${cuisine.isEmpty ? 'local food culture' : cuisine}.';
    }

    return '${restaurant.name} is included as a cultural stop for ${_selectedFestival.name}, helping visitors experience the celebration through local food.';
  }

  String _culturalMicroStory(
      FestivalRestaurantRecommendation recommendation,
      ) {
    final CulturalRestaurant restaurant = recommendation.restaurant;
    final String festival = _selectedFestival.name.trim();
    final String festivalLower = festival.toLowerCase();
    final String culture = restaurant.culture?.trim() ?? '';
    final String cultureLower = culture.toLowerCase();

    if (festivalLower.contains('mid-autumn')) {
      return 'Mid-Autumn food traditions focus on reunion and sharing. Mooncakes are closely associated with the celebration, so a bakery stop turns the festival story into something visitors can actually taste and experience.';
    }

    if (festivalLower.contains('malaysia')) {
      if (cultureLower.contains('chinese')) {
        return 'Malaysia Day celebrates a shared national identity. This Chinese food stop represents one part of Penang’s multicultural food landscape and shows how everyday food traditions contribute to Malaysian culture.';
      }

      if (cultureLower.contains('malay')) {
        return 'Malaysia Day celebrates a shared national identity. This Malay food stop highlights local flavours and communal dining traditions that form an important part of Malaysian food culture.';
      }

      if (cultureLower.contains('indian')) {
        return 'Malaysia Day celebrates a shared national identity. This Indian food stop introduces another part of Penang’s multicultural food heritage through familiar South Indian and Malaysian Indian flavours.';
      }

      return 'Malaysia Day is a useful moment to explore how different food traditions come together as part of Malaysia’s multicultural identity.';
    }

    final String dishText = recommendation.featuredDishes.isNotEmpty
        ? ' Foods such as ${recommendation.featuredDishes.take(2).join(' and ')} give visitors a practical way to connect with the celebration.'
        : '';

    return '$festival can be explored not only through events, but also through food, community and shared traditions.$dishText';
  }

  // ============================================================
  // SURPRISE ME
  // ============================================================

  Future<void> _surpriseMe() async {
    if (_isPickingSurprise || _visibleRecommendations.isEmpty) {
      return;
    }

    setState(() {
      _isPickingSurprise = true;
    });

    try {
      List<FestivalRestaurantRecommendation> pool =
      List<FestivalRestaurantRecommendation>.from(
        _visibleRecommendations,
      );

      if (_currentPosition != null && pool.length > 1) {
        pool.sort((a, b) {
          return _distanceToRestaurant(a.restaurant).compareTo(
            _distanceToRestaurant(b.restaurant),
          );
        });

        // Pick randomly from the nearest three spots so it still feels
        // surprising while remaining useful to the user.
        pool = pool.take(min(3, pool.length)).toList();
      }

      final FestivalRestaurantRecommendation pick =
      pool[Random().nextInt(pool.length)];

      setState(() {
        _selectedRecommendationId = pick.id;
      });

      if (pick.restaurant.latitude != 0 ||
          pick.restaurant.longitude != 0) {
        _mapController.move(
          LatLng(
            pick.restaurant.latitude,
            pick.restaurant.longitude,
          ),
          15.8,
        );
      }

      if (_sheetController.isAttached) {
        await _sheetController.animateTo(
          0.24,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }

      if (!mounted) {
        return;
      }

      await _showSurprisePick(pick);
    } finally {
      if (mounted) {
        setState(() {
          _isPickingSurprise = false;
        });
      }
    }
  }

  Future<void> _showSurprisePick(
      FestivalRestaurantRecommendation recommendation,
      ) async {
    final CulturalRestaurant restaurant = recommendation.restaurant;
    final List<_RestaurantBadgeData> badges =
    _restaurantBadges(recommendation);
    final String distance = _distanceLabel(restaurant);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.90,
            ),
            margin: EdgeInsets.all(_rw(sheetContext, 12)),
            padding: EdgeInsets.fromLTRB(
              _rw(sheetContext, 18),
              _rh(sheetContext, 12),
              _rw(sheetContext, 18),
              _rh(sheetContext, 20),
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 46,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4D9E4),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedFestival.themeColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.casino_rounded,
                          size: 15,
                          color: _selectedFestival.themeColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'YOUR CULTURAL PICK',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 9,
                            letterSpacing: 0.4,
                            fontWeight: FontWeight.w800,
                            color: _selectedFestival.themeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildRestaurantImage(
                    restaurant,
                    height: (MediaQuery.sizeOf(sheetContext).height * 0.19)
                        .clamp(125.0, 175.0).toDouble(),
                    borderRadius: 20,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    restaurant.name,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (restaurant.cuisine?.trim().isNotEmpty == true)
                        restaurant.cuisine!,
                      if (distance.isNotEmpty) distance,
                    ].join(' • '),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      color: _softText,
                    ),
                  ),
                  if (badges.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: badges
                          .map((badge) => _RestaurantBadge(data: badge))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: _selectedFestival.themeColor.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Why this pick?',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _whyThisPlace(recommendation),
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10.2,
                            height: 1.4,
                            color: Color(0xFF4C5B7A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: _rh(sheetContext, 14)),
                  if (_isCompactPhone(sheetContext)) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Future.delayed(
                            const Duration(milliseconds: 160),
                                () {
                              if (mounted) {
                                _showRestaurantDetails(recommendation);
                              }
                            },
                          );
                        },
                        icon: const Icon(Icons.menu_book_rounded, size: 17),
                        label: const Text('View Story'),
                      ),
                    ),
                    SizedBox(height: _rh(sheetContext, 8)),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Future.delayed(
                            const Duration(milliseconds: 160),
                                () {
                              if (mounted) {
                                _showDirectionsOptions(restaurant);
                              }
                            },
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: _selectedFestival.themeColor,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.navigation_rounded, size: 17),
                        label: const Text('Go'),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              Future.delayed(
                                const Duration(milliseconds: 160),
                                    () {
                                  if (mounted) {
                                    _showRestaurantDetails(recommendation);
                                  }
                                },
                              );
                            },
                            icon: const Icon(Icons.menu_book_rounded, size: 17),
                            label: const Text('View Story'),
                          ),
                        ),
                        SizedBox(width: _rw(sheetContext, 8)),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              Future.delayed(
                                const Duration(milliseconds: 160),
                                    () {
                                  if (mounted) {
                                    _showDirectionsOptions(restaurant);
                                  }
                                },
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: _selectedFestival.themeColor,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.navigation_rounded, size: 17),
                            label: const Text('Go'),
                          ),
                        ),
                      ],
                    ),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Future.delayed(
                          const Duration(milliseconds: 140),
                              () {
                            if (mounted) {
                              _surpriseMe();
                            }
                          },
                        );
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Pick another one'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // FESTIVAL DROPDOWN
  // ============================================================

  Future<void> _showFestivalSelector() async {
    if (_monthFestivals.length <= 1) {
      return;
    }

    final FestivalCulture? selected =
    await showModalBottomSheet<FestivalCulture>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.82,
            ),
            margin: EdgeInsets.all(_rw(context, 12)),
            padding: EdgeInsets.fromLTRB(
              _rw(context, 16),
              _rh(context, 10),
              _rw(context, 16),
              _rh(context, 18),
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color:
                    const Color(0xFFD4D9E4),
                    borderRadius:
                    BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Festivals this month',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 17,
                          fontWeight:
                          FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                    Text(
                      '${_monthFestivals.length} available',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 9.5,
                        color: _softText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ..._monthFestivals.map(
                      (festival) {
                    final bool isSelected =
                        festival.id ==
                            _selectedFestival.id;

                    return Padding(
                      padding:
                      const EdgeInsets.only(
                        bottom: 8,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(
                              context,
                              festival,
                            );
                          },
                          borderRadius:
                          BorderRadius.circular(
                            17,
                          ),
                          child: Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration:
                            BoxDecoration(
                              color: isSelected
                                  ? festival
                                  .themeColor
                                  .withOpacity(
                                0.08,
                              )
                                  : const Color(
                                0xFFF8FAFF,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                17,
                              ),
                              border: Border.all(
                                color: isSelected
                                    ? festival
                                    .themeColor
                                    .withOpacity(
                                  0.35,
                                )
                                    : const Color(
                                  0xFFE4E9F3,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  alignment:
                                  Alignment
                                      .center,
                                  decoration:
                                  BoxDecoration(
                                    color: festival
                                        .themeColor
                                        .withOpacity(
                                      0.10,
                                    ),
                                    shape:
                                    BoxShape.circle,
                                  ),
                                  child: Text(
                                    festival.emoji,
                                    style:
                                    const TextStyle(
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                                const SizedBox(
                                  width: 10,
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                    children: [
                                      Text(
                                        festival.name,
                                        style:
                                        const TextStyle(
                                          fontFamily:
                                          'Poppins',
                                          fontSize: 12,
                                          fontWeight:
                                          FontWeight
                                              .w800,
                                          color: _navy,
                                        ),
                                      ),
                                      const SizedBox(
                                        height: 2,
                                      ),
                                      Text(
                                        festival
                                            .festivalDateLabel,
                                        style:
                                        const TextStyle(
                                          fontFamily:
                                          'Poppins',
                                          fontSize: 9,
                                          color:
                                          _softText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  isSelected
                                      ? Icons
                                      .check_circle_rounded
                                      : Icons
                                      .chevron_right_rounded,
                                  color: isSelected
                                      ? festival
                                      .themeColor
                                      : const Color(
                                    0xFF9AA6C0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null) {
      await _selectFestival(selected);
    }
  }

  // ============================================================
  // MAP ZOOM CONTROLS
  // ============================================================

  void _zoomIn() {
    final double currentZoom =
        _mapController.camera.zoom;

    final double nextZoom =
    (currentZoom + 1.0).clamp(4.0, 19.0).toDouble();

    _mapController.move(
      _mapController.camera.center,
      nextZoom,
    );
  }

  void _zoomOut() {
    final double currentZoom =
        _mapController.camera.zoom;

    final double nextZoom =
    (currentZoom - 1.0).clamp(4.0, 19.0).toDouble();

    _mapController.move(
      _mapController.camera.center,
      nextZoom,
    );
  }

  // ============================================================
  // EXTERNAL NAVIGATION
  //
  // Matches the Event Details flow:
  // user chooses Google Maps or Waze.
  // ============================================================

  Future<void> _showDirectionsOptions(
      CulturalRestaurant restaurant,
      ) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              _rw(sheetContext, 20),
              _rh(sheetContext, 16),
              _rw(sheetContext, 20),
              _rh(sheetContext, 24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Navigation App',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  restaurant.address?.trim().isNotEmpty == true
                      ? restaurant.address!
                      : restaurant.name,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Color(0xFF60709B),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),

                // GOOGLE MAPS
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openGoogleMaps(restaurant);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE1E8FA),
                      ),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EFFF),
                          child: Icon(
                            Icons.map_outlined,
                            color: Color(0xFF1155F5),
                            size: 21,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Google Maps',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              color: _navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8290AF),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // WAZE
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openWaze(restaurant);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE1E8FA),
                      ),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EFFF),
                          child: Icon(
                            Icons.navigation_rounded,
                            color: Color(0xFF1155F5),
                            size: 21,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Waze',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              color: _navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8290AF),
                        ),
                      ],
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

  Future<void> _openGoogleMaps(
      CulturalRestaurant restaurant,
      ) async {
    final double lat = restaurant.latitude;
    final double lng = restaurant.longitude;

    if (lat == 0 && lng == 0) {
      _showNavigationError(
        'This place does not have a valid map location.',
      );
      return;
    }

    final Uri googleMapsApp = Uri.parse(
      'google.navigation:q=$lat,$lng',
    );

    final Uri googleMapsWeb = Uri.parse(
      'https://www.google.com/maps/dir/'
          '?api=1'
          '&destination=$lat,$lng'
          '&travelmode=driving',
    );

    try {
      if (await canLaunchUrl(googleMapsApp)) {
        await launchUrl(
          googleMapsApp,
          mode: LaunchMode.externalApplication,
        );
      } else {
        final bool opened = await launchUrl(
          googleMapsWeb,
          mode: LaunchMode.externalApplication,
        );

        if (!opened) {
          _showNavigationError(
            'Unable to open Google Maps.',
          );
        }
      }
    } catch (e) {
      debugPrint(
        'FESTIVAL GOOGLE MAPS ERROR: $e',
      );

      _showNavigationError(
        'Unable to open Google Maps.',
      );
    }
  }

  Future<void> _openWaze(
      CulturalRestaurant restaurant,
      ) async {
    final double lat = restaurant.latitude;
    final double lng = restaurant.longitude;

    if (lat == 0 && lng == 0) {
      _showNavigationError(
        'This place does not have a valid map location.',
      );
      return;
    }

    final Uri wazeApp = Uri.parse(
      'waze://?ll=$lat,$lng&navigate=yes',
    );

    final Uri wazeWeb = Uri.parse(
      'https://waze.com/ul'
          '?ll=$lat,$lng'
          '&navigate=yes',
    );

    try {
      if (await canLaunchUrl(wazeApp)) {
        await launchUrl(
          wazeApp,
          mode: LaunchMode.externalApplication,
        );
      } else {
        final bool opened = await launchUrl(
          wazeWeb,
          mode: LaunchMode.externalApplication,
        );

        if (!opened) {
          _showNavigationError(
            'Unable to open Waze.',
          );
        }
      }
    } catch (e) {
      debugPrint(
        'FESTIVAL WAZE ERROR: $e',
      );

      _showNavigationError(
        'Unable to open Waze.',
      );
    }
  }

  void _showNavigationError(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // ============================================================
  // RESTAURANT DETAIL POPUP
  // ============================================================

  void _showRestaurantDetails(
      FestivalRestaurantRecommendation
      recommendation,
      ) {
    final CulturalRestaurant restaurant =
        recommendation.restaurant;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.90,
            ),
            margin: EdgeInsets.all(_rw(context, 12)),
            padding: EdgeInsets.fromLTRB(
              _rw(context, 18),
              _rh(context, 10),
              _rw(context, 18),
              _rh(context, 22),
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black.withOpacity(
                    0.18,
                  ),
                  blurRadius: 24,
                  offset:
                  const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      margin:
                      const EdgeInsets.only(
                        bottom: 15,
                      ),
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD6DBE6,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          999,
                        ),
                      ),
                    ),
                  ),
                  _buildRestaurantImage(
                    restaurant,
                    height: (MediaQuery.sizeOf(context).height * 0.20)
                        .clamp(135.0, 180.0).toDouble(),
                    borderRadius: 20,
                  ),
                  const SizedBox(height: 15),
                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                          children: [
                            Text(
                              restaurant.name,
                              style:
                              const TextStyle(
                                fontFamily:
                                'Poppins',
                                fontSize: 20,
                                height: 1.10,
                                fontWeight:
                                FontWeight.w800,
                                color: _navy,
                              ),
                            ),
                            const SizedBox(
                              height: 5,
                            ),
                            Text(
                              [
                                if (restaurant
                                    .cuisine
                                    ?.trim()
                                    .isNotEmpty ==
                                    true)
                                  restaurant
                                      .cuisine!,
                                if (restaurant
                                    .culture
                                    ?.trim()
                                    .isNotEmpty ==
                                    true)
                                  restaurant
                                      .culture!,
                              ].join(' • '),
                              style:
                              const TextStyle(
                                fontFamily:
                                'Poppins',
                                fontSize: 11,
                                color:
                                _softText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (recommendation
                          .isFeatured)
                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            _selectedFestival
                                .accentColor
                                .withOpacity(
                              0.16,
                            ),
                            borderRadius:
                            BorderRadius
                                .circular(
                              999,
                            ),
                          ),
                          child:
                          const Text(
                            'FEATURED',
                            style: TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize: 8.5,
                              fontWeight:
                              FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (restaurant
                      .address
                      ?.trim()
                      .isNotEmpty ==
                      true) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons
                              .location_on_rounded,
                          size: 17,
                          color:
                          _selectedFestival
                              .themeColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            restaurant.address!,
                            style:
                            const TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize: 10.5,
                              height: 1.35,
                              color: _softText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (recommendation
                      .featuredDishes
                      .isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Recommended dishes',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                      recommendation
                          .featuredDishes
                          .map(
                            (dish) =>
                            _DishChip(
                              text: dish,
                              color:
                              _selectedFestival
                                  .themeColor,
                            ),
                      )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _FestivalInfoCard(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Why this place?',
                    color: _selectedFestival.themeColor,
                    text: _whyThisPlace(recommendation),
                  ),
                  const SizedBox(height: 12),
                  _FestivalInfoCard(
                    icon: Icons.menu_book_rounded,
                    title: 'Cultural micro-story',
                    color: _selectedFestival.accentColor,
                    text: _culturalMicroStory(recommendation),
                  ),
                  SizedBox(height: _rh(context, 18)),
                  if (_isCompactPhone(context)) ...[
                    SizedBox(
                      width: double.infinity,
                      height: _rh(context, 48).clamp(44.0, 52.0).toDouble(),
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _focusRestaurant(recommendation);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _selectedFestival.themeColor,
                          side: BorderSide(
                            color: _selectedFestival.themeColor
                                .withOpacity(0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.map_rounded, size: 18),
                        label: const Text(
                          'Show on Map',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: _rh(context, 9)),
                    SizedBox(
                      width: double.infinity,
                      height: _rh(context, 48).clamp(44.0, 52.0).toDouble(),
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Future.delayed(
                            const Duration(milliseconds: 180),
                                () {
                              if (!mounted) return;
                              _showDirectionsOptions(restaurant);
                            },
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: _selectedFestival.themeColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.navigation_rounded, size: 18),
                        label: const Text(
                          'Get Directions',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _focusRestaurant(recommendation);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _selectedFestival.themeColor,
                                side: BorderSide(
                                  color: _selectedFestival.themeColor
                                      .withOpacity(0.45),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.map_rounded, size: 18),
                              label: const Text(
                                'Map',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: _rw(context, 10)),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                Future.delayed(
                                  const Duration(milliseconds: 180),
                                      () {
                                    if (!mounted) return;
                                    _showDirectionsOptions(restaurant);
                                  },
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: _selectedFestival.themeColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.navigation_rounded, size: 18),
                              label: const Text(
                                'Get Directions',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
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
    final Size screen = MediaQuery.sizeOf(context);

    final bool compactPhone = _isCompactPhone(context);
    final bool shortPhone = _isShortPhone(context);

    final double sheetMin = shortPhone ? 0.15 : 0.14;
    final double sheetInitial = shortPhone ? 0.48 : 0.43;
    final double sheetMax = shortPhone ? 0.88 : 0.82;

    final bool collapsed =
        _sheetSize <= sheetMin + 0.045;

    return Scaffold(
      backgroundColor:
      const Color(0xFFEAF4F8),
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter:
                _fallbackCenter,
                initialZoom: 13.4,
                minZoom: 4,
                maxZoom: 19,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName:
                  'my.edu.tarumt.malaysia_go_application',
                  maxNativeZoom: 19,
                ),
                MarkerLayer(
                  markers: [
                    if (_currentPosition != null)
                      Marker(
                        point: LatLng(
                          _currentPosition!
                              .latitude,
                          _currentPosition!
                              .longitude,
                        ),
                        width: _rw(context, 34),
                        height: _rw(context, 34),
                        child:
                        _buildUserMarker(),
                      ),
                    ..._visibleRecommendations
                        .where(
                          (item) =>
                      item.restaurant
                          .latitude !=
                          0 ||
                          item.restaurant
                              .longitude !=
                              0,
                    )
                        .map(
                          (item) => Marker(
                        point: LatLng(
                          item.restaurant
                              .latitude,
                          item.restaurant
                              .longitude,
                        ),
                        width: compactPhone
                            ? _rw(context, 124)
                            : _rw(context, 136),
                        height: _rh(context, 108),
                        child:
                        GestureDetector(
                          onTap: () {
                            _focusRestaurant(
                              item,
                            );
                          },
                          behavior:
                          HitTestBehavior
                              .opaque,
                          child:
                          FestivalFoodMapMarker(
                            label:
                            item.restaurant
                                .name,
                            color:
                            _selectedFestival
                                .themeColor,
                            assetPath:
                            item.restaurant
                                .mapIconAsset,
                            selected:
                            _selectedRecommendationId ==
                                item.id,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      '© OpenStreetMap contributors',
                      onTap: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),

          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                _rw(context, 13),
                _rh(context, 8),
                _rw(context, 13),
                0,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _RoundHeaderButton(
                        icon:
                        Icons.arrow_back_rounded,
                        onTap: () {
                          Navigator.of(context)
                              .maybePop();
                        },
                      ),
                      SizedBox(width: _rw(context, 9)),
                      Expanded(
                        child:
                        _FestivalHeaderCard(
                          festival:
                          _selectedFestival,
                          canChangeFestival:
                          !_isLoadingFestivals &&
                              _monthFestivals
                                  .length >
                                  1,
                          onTap:
                          _showFestivalSelector,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            right: _rw(context, 14),
            bottom:
            (screen.height * _sheetSize) +
                _rh(context, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RoundHeaderButton(
                  icon: Icons.add_rounded,
                  onTap: _zoomIn,
                  compact: true,
                ),
                SizedBox(height: _rh(context, 8)),
                _RoundHeaderButton(
                  icon: Icons.remove_rounded,
                  onTap: _zoomOut,
                  compact: true,
                ),
                SizedBox(height: _rh(context, 8)),
                _RoundHeaderButton(
                  icon: Icons.my_location_rounded,
                  onTap: _isLocating
                      ? () {}
                      : () {
                    _loadUserLocation();
                  },
                ),
              ],
            ),
          ),

          if (_isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child:
                LinearProgressIndicator(
                  minHeight: 2,
                ),
              ),
            ),

          if (_errorMessage != null)
            Positioned(
              top: _rh(context, compactPhone ? 122 : 132),
              left: _rw(context, 16),
              right: _rw(context, 16),
              child: _ErrorBanner(
                message: _errorMessage!,
                onRetry:
                _loadRecommendationsForSelectedFestival,
              ),
            ),

          DraggableScrollableSheet(
            controller: _sheetController,
            initialChildSize: sheetInitial,
            minChildSize: sheetMin,
            maxChildSize: sheetMax,
            snap: true,
            snapSizes: [
              sheetMin,
              sheetInitial,
              sheetMax,
            ],
            builder: (
                context,
                scrollController,
                ) {
              return Material(
                color: Colors.white,
                elevation: 16,
                borderRadius:
                const BorderRadius
                    .vertical(
                  top: Radius.circular(25),
                ),
                clipBehavior:
                Clip.antiAlias,
                child: collapsed
                    ? _buildCollapsedSheet(
                  scrollController,
                )
                    : _buildFoodTrailSheet(
                  scrollController,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SHEET
  // ============================================================

  Widget _buildCollapsedSheet(
      ScrollController scrollController,
      ) {
    return CustomScrollView(
      controller: scrollController,
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_sheetController.isAttached) {
                _sheetController.animateTo(
                  _isShortPhone(context) ? 0.48 : 0.43,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                );
              }
            },
            child: Container(
              constraints: BoxConstraints(
                minHeight: _rh(context, 74),
              ),
              alignment: Alignment.topCenter,
              padding: EdgeInsets.fromLTRB(
                _rw(context, 14),
                _rh(context, 10),
                _rw(context, 14),
                _rh(context, 8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dragHandle(),
                  SizedBox(height: _rh(context, 8)),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_selectedFestival.emoji} ${_selectedFestival.name} Food Trail',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: _rf(context, 11),
                            fontWeight: FontWeight.w700,
                            color: _navy,
                          ),
                        ),
                      ),
                      SizedBox(width: _rw(context, 6)),
                      Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: _rw(context, 21),
                        color: _selectedFestival.themeColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFoodTrailSheet(
      ScrollController scrollController,
      ) {
    return RefreshIndicator(
      onRefresh:
      _loadRecommendationsForSelectedFestival,
      child: CustomScrollView(
        controller: scrollController,
        physics:
        const AlwaysScrollableScrollPhysics(
          parent:
          ClampingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                _rw(context, 16),
                _rh(context, 10),
                _rw(context, 16),
                _rh(context, 10),
              ),
              child: Column(
                children: [
                  _dragHandle(),
                  const SizedBox(height: 12),
                  _FoodTrailHeader(
                    festival:
                    _selectedFestival,
                    count:
                    _visibleRecommendations
                        .length,
                    totalCount:
                    _allRecommendations
                        .length,
                    hasLocation:
                    _currentPosition !=
                        null,
                    selectedCulture:
                    _selectedCulture,
                  ),
                  if (!_isLoading &&
                      _visibleRecommendations.isNotEmpty) ...[
                    SizedBox(height: _rh(context, 12)),
                    SizedBox(
                      width: double.infinity,
                      height: _rh(context, 46).clamp(42.0, 52.0).toDouble(),
                      child: FilledButton.icon(
                        onPressed: _isPickingSurprise
                            ? null
                            : _surpriseMe,
                        style: FilledButton.styleFrom(
                          backgroundColor:
                          _selectedFestival.themeColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(15),
                          ),
                        ),
                        icon: _isPickingSurprise
                            ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Icon(
                          Icons.casino_rounded,
                          size: 19,
                        ),
                        label: Text(
                          _currentPosition != null
                              ? (_isCompactPhone(context)
                              ? 'Surprise Me · Nearby'
                              : 'Surprise Me · Nearby Pick')
                              : (_isCompactPhone(context)
                              ? 'Surprise Me · Random'
                              : 'Surprise Me · Random Pick'),
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: _rf(context, 11),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (_showCultureFilters &&
              !_isLoading &&
              _allRecommendations.isNotEmpty)
            SliverToBoxAdapter(
              child: _buildCultureFilterRow(),
            ),

          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child:
                CircularProgressIndicator(),
              ),
            )
          else if (_visibleRecommendations
              .isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(),
            )
          else
            SliverList(
              delegate:
              SliverChildBuilderDelegate(
                    (
                    context,
                    index,
                    ) {
                  final item =
                  _visibleRecommendations[
                  index];

                  return _buildRestaurantCard(
                    item,
                  );
                },
                childCount:
                _visibleRecommendations
                    .length,
              ),
            ),

          const SliverToBoxAdapter(
            child:
            SizedBox(height: 32),
          ),
        ],
      ),
    );
  }

  Widget _buildCultureFilterRow() {
    final List<String> filters =
        _cultureFilters;

    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding:
        const EdgeInsets.fromLTRB(
          14,
          2,
          14,
          10,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) =>
        const SizedBox(width: 8),
        itemBuilder: (
            context,
            index,
            ) {
          final String label =
          filters[index];

          final bool selected =
              _selectedCulture == label;

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _selectCulture(label);
              },
              borderRadius:
              BorderRadius.circular(
                999,
              ),
              child: AnimatedContainer(
                duration:
                const Duration(
                  milliseconds: 180,
                ),
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 15,
                  vertical: 8,
                ),
                decoration:
                BoxDecoration(
                  color: selected
                      ? _selectedFestival
                      .themeColor
                      : const Color(
                    0xFFF7F9FE,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    999,
                  ),
                  border: Border.all(
                    color: selected
                        ? _selectedFestival
                        .themeColor
                        : const Color(
                      0xFFE1E7F1,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.8,
                    fontWeight:
                    FontWeight.w700,
                    color: selected
                        ? Colors.white
                        : _navy,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // RESTAURANT CARD
  // ============================================================

  Widget _buildRestaurantCard(
      FestivalRestaurantRecommendation
      recommendation,
      ) {
    final CulturalRestaurant restaurant =
        recommendation.restaurant;

    final String distance =
    _distanceLabel(restaurant);

    final bool selected =
        _selectedRecommendationId ==
            recommendation.id;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        _rw(context, 14),
        0,
        _rw(context, 14),
        _rh(context, 12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            _focusRestaurant(
              recommendation,
            );

            _showRestaurantDetails(
              recommendation,
            );
          },
          borderRadius:
          BorderRadius.circular(19),
          child: AnimatedContainer(
            duration:
            const Duration(
              milliseconds: 180,
            ),
            padding: EdgeInsets.all(_rw(context, 10)),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(19),
              border: Border.all(
                color: selected
                    ? _selectedFestival
                    .themeColor
                    : const Color(
                  0xFFE5EAF3,
                ),
                width: selected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black.withOpacity(
                    0.055,
                  ),
                  blurRadius: 12,
                  offset:
                  const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _rw(context, _isCompactPhone(context) ? 72 : 82),
                  height: _rw(context, _isCompactPhone(context) ? 72 : 82),
                  child:
                  _buildRestaurantImage(
                    restaurant,
                    height: _rw(context, _isCompactPhone(context) ? 72 : 82),
                    borderRadius: 15,
                  ),
                ),
                SizedBox(width: _rw(context, 11)),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              restaurant.name,
                              maxLines: 1,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                              style:
                              const TextStyle(
                                fontFamily:
                                'Poppins',
                                fontSize: 12.5,
                                fontWeight:
                                FontWeight.w800,
                                color: _navy,
                              ),
                            ),
                          ),
                          if (recommendation
                              .isFeatured)
                            Icon(
                              Icons
                                  .verified_rounded,
                              size: 16,
                              color:
                              _selectedFestival
                                  .themeColor,
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (restaurant
                              .cuisine
                              ?.trim()
                              .isNotEmpty ==
                              true)
                            restaurant
                                .cuisine!,
                          if (distance
                              .isNotEmpty)
                            distance,
                        ].join(' • '),
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 9.6,
                          color: _softText,
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final badges =
                          _restaurantBadges(recommendation);

                          if (badges.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          return Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Wrap(
                              spacing: 5,
                              runSpacing: 5,
                              children: badges
                                  .take(3)
                                  .map(
                                    (badge) => _RestaurantBadge(
                                  data: badge,
                                  compact: true,
                                ),
                              )
                                  .toList(),
                            ),
                          );
                        },
                      ),
                      if (recommendation
                          .featuredDishes
                          .isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          recommendation
                              .featuredDishes
                              .take(2)
                              .join(' • '),
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style: TextStyle(
                            fontFamily:
                            'Poppins',
                            fontSize: 9.8,
                            fontWeight:
                            FontWeight.w700,
                            color:
                            _selectedFestival
                                .themeColor,
                          ),
                        ),
                      ],
                      if (recommendation
                          .culturalNote
                          ?.trim()
                          .isNotEmpty ==
                          true) ...[
                        const SizedBox(height: 6),
                        Text(
                          recommendation
                              .culturalNote!,
                          maxLines: 2,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            fontFamily:
                            'Poppins',
                            fontSize: 9.3,
                            height: 1.27,
                            color:
                            Color(
                              0xFF53617E,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  Icons.chevron_right_rounded,
                  color:
                  _selectedFestival
                      .themeColor,
                  size: 21,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // IMAGES / EMPTY / USER MARKER
  // ============================================================

  Widget _buildRestaurantImage(
      CulturalRestaurant restaurant, {
        required double height,
        required double borderRadius,
      }) {
    final String? imageUrl =
        restaurant.imageUrl;

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        borderRadius,
      ),
      child: imageUrl != null &&
          imageUrl.trim().isNotEmpty
          ? Image.network(
        imageUrl,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (
            _,
            __,
            ___,
            ) {
          return _restaurantImageFallback(
            height,
          );
        },
      )
          : _restaurantImageFallback(
        height,
      ),
    );
  }

  Widget _restaurantImageFallback(
      double height,
      ) {
    return Container(
      width: double.infinity,
      height: height,
      color:
      _selectedFestival.themeColor
          .withOpacity(0.09),
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        color:
        _selectedFestival.themeColor,
        size: height < 100 ? 29 : 48,
      ),
    );
  }

  Widget _buildUserMarker() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.22,
            ),
            blurRadius: 7,
          ),
        ],
      ),
      child: Container(
        decoration:
        const BoxDecoration(
          color: Color(0xFF2877FF),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final bool filteredEmpty =
        _allRecommendations.isNotEmpty &&
            _selectedCulture != 'All';

    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 30,
      ),
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Container(
            width: _rw(context, 74),
            height: _rw(context, 74),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
              _selectedFestival.themeColor
                  .withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: Text(
              _selectedFestival.emoji,
              style:
              const TextStyle(
                fontSize: 35,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            filteredEmpty
                ? 'No $_selectedCulture spots'
                : 'Food trail coming soon',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight:
              FontWeight.w800,
              color: _navy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            filteredEmpty
                ? 'Try another culture filter.'
                : 'No restaurant recommendations have been added for ${_selectedFestival.name} yet.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10.5,
              height: 1.40,
              color: _softText,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed:
            _loadRecommendationsForSelectedFestival,
            icon: const Icon(
              Icons.refresh_rounded,
              size: 18,
            ),
            label: const Text(
              'Refresh',
            ),
          ),
        ],
      ),
    );
  }

  Widget _dragHandle() {
    return Container(
      width: _rw(context, 48),
      height: _rh(context, 5).clamp(4.0, 6.0).toDouble(),
      decoration: BoxDecoration(
        color:
        const Color(0xFFD1D6E0),
        borderRadius:
        BorderRadius.circular(999),
      ),
    );
  }
}

// ============================================================
// TOP FESTIVAL BAR
// ============================================================

class _FestivalHeaderCard
    extends StatelessWidget {
  const _FestivalHeaderCard({
    required this.festival,
    required this.canChangeFestival,
    required this.onTap,
  });

  final FestivalCulture festival;
  final bool canChangeFestival;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap:
        canChangeFestival
            ? onTap
            : null,
        borderRadius:
        BorderRadius.circular(26),
        child: Ink(
          height: _rh(context, 52).clamp(48.0, 58.0).toDouble(),
          padding:
          EdgeInsets.symmetric(
            horizontal: _rw(context, 12),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(26),
            border: Border.all(
              color: festival.themeColor
                  .withOpacity(0.24),
            ),
            boxShadow: [
              BoxShadow(
                color:
                Colors.black.withOpacity(
                  0.08,
                ),
                blurRadius: 13,
                offset:
                const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Text(
                festival.emoji,
                style: TextStyle(
                  fontSize: _rf(context, 22),
                ),
              ),
              SizedBox(width: _rw(context, 8)),
              Expanded(
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      festival.name,
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      TextStyle(
                        fontFamily:
                        'Poppins',
                        fontSize: _rf(context, 11.5),
                        fontWeight:
                        FontWeight.w800,
                        color:
                        Color(
                          0xFF07156A,
                        ),
                      ),
                    ),
                    Text(
                      canChangeFestival
                          ? 'Tap to switch this month\'s festival'
                          : 'Cultural Food Trail',
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      TextStyle(
                        fontFamily:
                        'Poppins',
                        fontSize: _rf(context, 8.8),
                        color:
                        Color(
                          0xFF6B7896,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canChangeFestival)
                Icon(
                  Icons
                      .keyboard_arrow_down_rounded,
                  color:
                  festival.themeColor,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// FOOD TRAIL HEADER
// ============================================================

class _FoodTrailHeader
    extends StatelessWidget {
  const _FoodTrailHeader({
    required this.festival,
    required this.count,
    required this.totalCount,
    required this.hasLocation,
    required this.selectedCulture,
  });

  final FestivalCulture festival;
  final int count;
  final int totalCount;
  final bool hasLocation;
  final String selectedCulture;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Container(
          width: 45,
          height: 45,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: festival.themeColor
                .withOpacity(0.11),
            shape: BoxShape.circle,
          ),
          child: Text(
            festival.emoji,
            style: const TextStyle(
              fontSize: 23,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                '${festival.name} Food Trail',
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight:
                  FontWeight.w800,
                  color:
                  Color(0xFF07156A),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                selectedCulture == 'All'
                    ? totalCount == 0
                    ? 'Discover cultural flavours and traditions'
                    : hasLocation
                    ? '$totalCount cultural food spots • nearest picks first'
                    : '$totalCount cultural food spots to explore'
                    : '$count $selectedCulture food spots',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 9.6,
                  color:
                  Color(0xFF6B7896),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: festival.themeColor
                .withOpacity(0.09),
            borderRadius:
            BorderRadius.circular(999),
          ),
          child: Text(
            '$count spots',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8.8,
              fontWeight:
              FontWeight.w700,
              color:
              festival.themeColor,
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// MAP MARKER
// ============================================================

class FestivalFoodMapMarker
    extends StatelessWidget {
  const FestivalFoodMapMarker({
    super.key,
    required this.label,
    required this.color,
    this.assetPath,
    this.selected = false,
  });

  final String label;
  final Color color;
  final String? assetPath;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bool hasBuildingAsset =
        assetPath != null &&
            assetPath!.trim().isNotEmpty;

    return SizedBox(
      width: _rw(context, 136),
      height: _rh(context, 108),
      child: Column(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          AnimatedScale(
            duration:
            const Duration(
              milliseconds: 180,
            ),
            scale:
            selected ? 1.10 : 1.0,
            child: SizedBox(
              width:
              _rw(
                context,
                hasBuildingAsset ? 68 : 46,
              ),
              height:
              _rw(
                context,
                hasBuildingAsset ? 68 : 46,
              ),
              child:
              hasBuildingAsset
                  ? Stack(
                alignment:
                Alignment.center,
                clipBehavior:
                Clip.none,
                children: [
                  if (selected)
                    Container(
                      width:
                      _rw(
                        context,
                        62,
                      ),
                      height:
                      _rw(
                        context,
                        62,
                      ),
                      decoration:
                      BoxDecoration(
                        shape:
                        BoxShape.circle,
                        color:
                        color.withOpacity(
                          0.16,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                            color.withOpacity(
                              0.34,
                            ),
                            blurRadius:
                            18,
                            spreadRadius:
                            2,
                          ),
                        ],
                      ),
                    ),

                  Image.asset(
                    assetPath!,
                    width:
                    _rw(
                      context,
                      selected
                          ? 68
                          : 64,
                    ),
                    height:
                    _rw(
                      context,
                      selected
                          ? 68
                          : 64,
                    ),
                    fit:
                    BoxFit.contain,
                    filterQuality:
                    FilterQuality.high,
                    errorBuilder:
                        (
                        _,
                        __,
                        ___,
                        ) {
                      return _FallbackFoodMarker(
                        color:
                        color,
                        selected:
                        selected,
                      );
                    },
                  ),
                ],
              )
                  : _FallbackFoodMarker(
                color:
                color,
                selected:
                selected,
              ),
            ),
          ),

          Transform.translate(
            offset:
            const Offset(
              0,
              -2,
            ),
            child: Container(
              constraints:
              const BoxConstraints(
                maxWidth: 132,
              ),
              padding:
              const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.white,
                borderRadius:
                BorderRadius.circular(
                  999,
                ),
                border:
                Border.all(
                  color:
                  selected
                      ? color.withOpacity(
                    0.55,
                  )
                      : color.withOpacity(
                    0.28,
                  ),
                  width:
                  selected ? 1.5 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                    Colors.black
                        .withOpacity(
                      0.12,
                    ),
                    blurRadius: 6,
                    offset:
                    const Offset(
                      0,
                      2,
                    ),
                  ),
                ],
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                textAlign:
                TextAlign.center,
                style: TextStyle(
                  fontFamily:
                  'Poppins',
                  fontSize:
                  _rf(
                    context,
                    8.3,
                  ),
                  fontWeight:
                  selected
                      ? FontWeight.w800
                      : FontWeight.w700,
                  color:
                  selected
                      ? color
                      : const Color(
                    0xFF07156A,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FallbackFoodMarker
    extends StatelessWidget {
  const _FallbackFoodMarker({
    required this.color,
    required this.selected,
  });

  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width:
      _rw(
        context,
        selected ? 46 : 42,
      ),
      height:
      _rw(
        context,
        selected ? 46 : 42,
      ),
      decoration:
      BoxDecoration(
        color:
        color,
        shape:
        BoxShape.circle,
        border:
        Border.all(
          color:
          Colors.white,
          width:
          selected ? 4 : 3,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.22,
            ),
            blurRadius:
            8,
            offset:
            const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child:
      Icon(
        Icons.restaurant_rounded,
        color:
        Colors.white,
        size:
        _rf(
          context,
          21,
        ),
      ),
    );
  }
}

// ============================================================
// SMALL HELPERS
// ============================================================

class _RestaurantBadgeData {
  const _RestaurantBadgeData({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;
}

class _RestaurantBadge extends StatelessWidget {
  const _RestaurantBadge({
    required this.data,
    this.compact = false,
  });

  final _RestaurantBadgeData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _rw(context, compact ? 7 : 9),
        vertical: _rh(context, compact ? 4 : 5),
      ),
      decoration: BoxDecoration(
        color: data.color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: data.color.withOpacity(0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            data.icon,
            size: _rf(context, compact ? 11 : 13),
            color: data.color,
          ),
          SizedBox(width: _rw(context, 4)),
          Text(
            data.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: _rf(context, compact ? 7.8 : 9),
              fontWeight: FontWeight.w700,
              color: data.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FestivalInfoCard extends StatelessWidget {
  const _FestivalInfoCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final String title;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: color.withOpacity(0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF07156A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10.5,
              height: 1.42,
              color: Color(0xFF42527A),
            ),
          ),
        ],
      ),
    );
  }
}

class _DishChip extends StatelessWidget {
  const _DishChip({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius:
        BorderRadius.circular(999),
        border: Border.all(
          color: color.withOpacity(0.18),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 9.2,
          fontWeight:
          FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _RoundHeaderButton
    extends StatelessWidget {
  const _RoundHeaderButton({
    required this.icon,
    required this.onTap,
    this.compact = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double size = compact
        ? _rw(context, 42).clamp(36.0, 48.0).toDouble()
        : _rw(context, 46).clamp(40.0, 52.0).toDouble();

    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor:
      Colors.black.withOpacity(0.15),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder:
        const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: compact
                ? _rf(context, 20).clamp(18.0, 23.0).toDouble()
                : _rf(context, 25).clamp(21.0, 28.0).toDouble(),
            color:
            const Color(0xFF1155F5),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner
    extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 7,
      borderRadius:
      BorderRadius.circular(17),
      child: Padding(
        padding:
        const EdgeInsets.fromLTRB(
          13,
          10,
          8,
          10,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color:
              Color(0xFFE05A4F),
              size: 19,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style:
                const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10.2,
                  fontWeight:
                  FontWeight.w600,
                  color:
                  Color(0xFF07156A),
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
