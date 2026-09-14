import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/main_home_model.dart';

// =============================================================
// HOME TRIP PROGRESS
// =============================================================

class _HomeTripProgress {
  final int visited;
  final int total;

  const _HomeTripProgress({required this.visited, required this.total});

  double get value {
    if (total <= 0) {
      return 0.0;
    }

    return (visited / total).clamp(0.0, 1.0).toDouble();
  }
}

// =============================================================
// MAIN HOME CONTROLLER
// =============================================================

class MainHomeController extends ChangeNotifier {
  MainHomeController({SupabaseClient? supabaseClient})
    : _supabase = supabaseClient ?? Supabase.instance.client {
    refreshHome();
  }

  final SupabaseClient _supabase;

  // ===========================================================
  // MAP CONTROLLER
  // ===========================================================

  final MapController mapController = MapController();

  // This is only a fallback map center before location is known.
  // It is NOT used as the trip destination.
  static const LatLng defaultMapCenter = LatLng(4.2105, 101.9758);

  // ===========================================================
  // MAP CATEGORY
  // ===========================================================

  String _mapCategory = 'Attractions';

  String get mapCategory => _mapCategory;

  // ===========================================================
  // NEARBY STATE
  // ===========================================================

  bool _nearbyLoading = true;

  bool get nearbyLoading => _nearbyLoading;

  String? _nearbyError;

  String? get nearbyError => _nearbyError;

  // ===========================================================
  // FEATURED TRIP STATE
  // ===========================================================

  bool _featuredTripLoading = true;

  bool get featuredTripLoading => _featuredTripLoading;

  String? _featuredTripError;

  String? get featuredTripError => _featuredTripError;

  HomeTripCardData? _featuredTrip;

  HomeTripCardData? get featuredTrip => _featuredTrip;

  // ===========================================================
  // CURRENT POSITION
  // ===========================================================

  Position? _currentPosition;

  Position? get currentPosition => _currentPosition;

  LatLng get currentMapCenter {
    final Position? position = _currentPosition;

    if (position != null) {
      return LatLng(position.latitude, position.longitude);
    }

    return defaultMapCenter;
  }

  // ===========================================================
  // FEATURES
  // ===========================================================

  final List<HomeFeatureItem> features = const [
    HomeFeatureItem(
      title: 'AI Travel Plan',
      image: 'assets/images/cheerful_ai_travel_robot_badge.png',
      type: HomeFeatureType.aiTravelPlan,
    ),
    HomeFeatureItem(
      title: 'Cultural\nDiscovery',
      image: 'assets/images/joyful_malaysian_tiger_mascot_badge.png',
      type: HomeFeatureType.culturalDiscovery,
    ),
    HomeFeatureItem(
      title: 'Mobility\nGuide',
      image: 'assets/images/glossy_cartoon_city_bus_badge.png',
      type: HomeFeatureType.mobilityGuide,
    ),
    HomeFeatureItem(
      title: 'Rewards &\nAchievements',
      image: 'assets/images/glossy_trophy_and_gifts_badge.png',
      type: HomeFeatureType.rewardsAchievements,
    ),
    HomeFeatureItem(
      title: 'Community',
      image: 'assets/images/kawaii_tiger_community_badge.png',
      type: HomeFeatureType.community,
    ),
  ];

  // ===========================================================
  // NEARBY PLACES
  // ===========================================================

  final List<NearbyPlace> nearbyPlaces = [];

  List<NearbyPlace> get mapPlaces {
    final String wanted = _mapCategory.toLowerCase();

    return nearbyPlaces.where((NearbyPlace place) {
      final String category = place.category.toLowerCase();

      if (wanted == 'attractions') {
        return category != 'food' && category != 'transport';
      }

      if (wanted == 'food') {
        return category == 'food';
      }

      if (wanted == 'transport') {
        return category == 'transport';
      }

      return true;
    }).toList();
  }

  // ===========================================================
  // REFRESH HOME
  // ===========================================================

  Future<void> refreshHome() async {
    await Future.wait([loadFeaturedTrip(), loadNearbyPlaces()]);
  }

  // ===========================================================
  // FEATURED / UPCOMING TRIP
  // ===========================================================

  Future<void> loadFeaturedTrip() async {
    _featuredTripLoading = true;
    _featuredTripError = null;

    notifyListeners();

    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        _featuredTrip = null;
        return;
      }

      final rows = await _supabase
          .from('trips')
          .select()
          .eq('is_deleted', false)
          .inFilter('trip_status', ['ongoing', 'ready', 'preparing'])
          .limit(30);

      final List<Map<String, dynamic>> tripRows = (rows as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (tripRows.isEmpty) {
        _featuredTrip = null;
        return;
      }

      tripRows.sort(_compareTripRows);

      final Map<String, dynamic> selected = Map<String, dynamic>.from(
        tripRows.first,
      );

      final String selectedTripId = selected['id']?.toString() ?? '';

      // =======================================================
      // TRIP COVER
      // =======================================================

      final String cover = await _loadTripCoverImage(selectedTripId);

      if (cover.isNotEmpty) {
        selected['trip_cover_image'] = cover;
      }

      // =======================================================
      // ONGOING TRIP PROGRESS
      // =======================================================

      final String selectedStatus =
          (selected['trip_status'] ?? selected['status'] ?? '')
              .toString()
              .toLowerCase();

      if (selectedStatus == 'ongoing' && selectedTripId.isNotEmpty) {
        final _HomeTripProgress progress = await _loadOngoingTripProgress(
          tripId: selectedTripId,
          userId: user.id,
        );

        selected['_visited_count'] = progress.visited;

        selected['_total_places'] = progress.total;

        selected['_progress_value'] = progress.value;
      }

      _featuredTrip = HomeTripCardData(raw: selected);
    } catch (e, st) {
      debugPrint('[MainHome] loadFeaturedTrip error: $e\n$st');

      _featuredTripError = e.toString();

      _featuredTrip = null;
    } finally {
      _featuredTripLoading = false;

      notifyListeners();
    }
  }

  // ===========================================================
  // ONGOING TRIP PROGRESS
  // ===========================================================

  Future<_HomeTripProgress> _loadOngoingTripProgress({
    required String tripId,
    required String userId,
  }) async {
    try {
      final dayRows = await _supabase
          .from('itinerary_days')
          .select('id')
          .eq('trip_id', tripId);

      final List<String> dayIds = (dayRows as List)
          .whereType<Map>()
          .map((row) => row['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      if (dayIds.isEmpty) {
        return const _HomeTripProgress(visited: 0, total: 0);
      }

      final itemRows = await _supabase
          .from('itinerary_items')
          .select('id, place_id')
          .inFilter('itinerary_day_id', dayIds);

      final Set<String> placeIds = (itemRows as List)
          .whereType<Map>()
          .map((row) => row['place_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      final int total = placeIds.length;

      if (total == 0) {
        return const _HomeTripProgress(visited: 0, total: 0);
      }

      final checkRows = await _supabase
          .from('trip_checkins')
          .select('place_id')
          .eq('trip_id', tripId)
          .eq('user_id', userId);

      final Set<String> visitedPlaceIds = (checkRows as List)
          .whereType<Map>()
          .map((row) => row['place_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty && placeIds.contains(id))
          .toSet();

      return _HomeTripProgress(visited: visitedPlaceIds.length, total: total);
    } catch (e, st) {
      debugPrint('[MainHome] progress error: $e\n$st');

      return const _HomeTripProgress(visited: 0, total: 0);
    }
  }

  // ===========================================================
  // TRIP SORTING
  // ===========================================================

  int _compareTripRows(Map<String, dynamic> a, Map<String, dynamic> b) {
    final String aStatus = (a['trip_status'] ?? a['status'] ?? '')
        .toString()
        .toLowerCase();

    final String bStatus = (b['trip_status'] ?? b['status'] ?? '')
        .toString()
        .toLowerCase();

    final int aPriority = _statusPriority(aStatus);

    final int bPriority = _statusPriority(bStatus);

    if (aPriority != bPriority) {
      return aPriority.compareTo(bPriority);
    }

    final DateTime? aStart = DateTime.tryParse(
      a['start_date']?.toString() ?? '',
    );

    final DateTime? bStart = DateTime.tryParse(
      b['start_date']?.toString() ?? '',
    );

    if (aStart != null && bStart != null) {
      return aStart.compareTo(bStart);
    }

    if (aStart != null) {
      return -1;
    }

    if (bStart != null) {
      return 1;
    }

    final DateTime? aCreated = DateTime.tryParse(
      a['created_at']?.toString() ?? '',
    );

    final DateTime? bCreated = DateTime.tryParse(
      b['created_at']?.toString() ?? '',
    );

    if (aCreated != null && bCreated != null) {
      return bCreated.compareTo(aCreated);
    }

    return 0;
  }

  static int _statusPriority(String status) {
    switch (status) {
      case 'ongoing':
        return 0;

      case 'ready':
        return 1;

      case 'preparing':
        return 2;

      default:
        return 99;
    }
  }

  // ===========================================================
  // LOAD TRIP COVER IMAGE
  // ===========================================================

  Future<String> _loadTripCoverImage(String tripId) async {
    if (tripId.isEmpty) {
      return '';
    }

    try {
      final dayRows = await _supabase
          .from('itinerary_days')
          .select('id, day_number')
          .eq('trip_id', tripId)
          .order('day_number', ascending: true);

      final List<Map<String, dynamic>> days = (dayRows as List)
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      if (days.isEmpty) {
        return '';
      }

      for (final day in days) {
        final String dayId = day['id']?.toString() ?? '';

        if (dayId.isEmpty) {
          continue;
        }

        final itemRows = await _supabase
            .from('itinerary_items')
            .select('place_id, sequence_no')
            .eq('itinerary_day_id', dayId)
            .order('sequence_no', ascending: true);

        final List<Map<String, dynamic>> items = (itemRows as List)
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();

        for (final item in items) {
          final String placeId = item['place_id']?.toString().trim() ?? '';

          if (placeId.isEmpty) {
            continue;
          }

          final place = await _supabase
              .from('places')
              .select('image_url, image_path')
              .eq('id', placeId)
              .maybeSingle();

          if (place == null) {
            continue;
          }

          final String imageUrl = (place['image_url'] ?? '').toString().trim();

          if (_isHttpUrl(imageUrl)) {
            return imageUrl;
          }

          String imagePath = (place['image_path'] ?? '').toString().trim();

          if (imagePath.isEmpty || imagePath.toLowerCase() == 'null') {
            continue;
          }

          if (_isHttpUrl(imagePath)) {
            return imagePath;
          }

          if (imagePath.startsWith('place-images/')) {
            imagePath = imagePath.substring('place-images/'.length);
          }

          if (imagePath.isEmpty) {
            continue;
          }

          return _supabase.storage.from('place-images').getPublicUrl(imagePath);
        }
      }

      return '';
    } catch (e) {
      debugPrint('[MainHome] trip cover lookup skipped: $e');

      return '';
    }
  }

  // ===========================================================
  // URL CHECK
  // ===========================================================

  bool _isHttpUrl(String value) {
    return value.startsWith('http://') || value.startsWith('https://');
  }

  // ===========================================================
  // NEARBY / MAP
  //
  // SUPABASE PLACES ONLY
  // ===========================================================

  Future<void> loadNearbyPlaces() async {
    _nearbyLoading = true;
    _nearbyError = null;

    notifyListeners();

    try {
      // =======================================================
      // CURRENT LOCATION
      // =======================================================

      _currentPosition = await _getPositionSafely();

      // =======================================================
      // LOAD FROM SUPABASE ONLY
      //
      // No Geoapify or external Places API is used here.
      // =======================================================

      final rows = await _supabase
          .from('places')
          .select()
          .eq('routing_enabled', true)
          .eq('is_active', true)
          .limit(250);

      final List<NearbyPlace> result = [];

      for (final raw in rows) {
        final Map<String, dynamic> row = Map<String, dynamic>.from(raw as Map);

        // =====================================================
        // COORDINATES
        // =====================================================

        final double? latitude = _toDouble(row['latitude']);

        final double? longitude = _toDouble(row['longitude']);

        // Only show places that can actually appear on map.
        if (latitude == null || longitude == null) {
          continue;
        }

        // =====================================================
        // DISTANCE
        // =====================================================

        double? distanceKm;

        if (_currentPosition != null) {
          distanceKm = _distanceKm(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            latitude,
            longitude,
          );
        }

        // =====================================================
        // IMAGE
        //
        // Priority:
        // 1. image_url
        // 2. image_path -> Supabase Storage public URL
        // 3. empty -> homepage fallback icon
        // =====================================================

        final String image = _resolvePlaceImage(row);

        // =====================================================
        // RATING
        // =====================================================

        final double rating = _toDouble(row['rating']) ?? 0.0;

        // =====================================================
        // BUILD PLACE
        // =====================================================

        result.add(
          NearbyPlace(
            id: (row['id'] ?? '').toString(),
            name: (row['name'] ?? 'Place').toString(),
            category: _categoryFor(row),
            distance: _distanceLabel(distanceKm),
            rating: rating,
            image: image,
            latitude: latitude,
            longitude: longitude,
            raw: row,
          ),
        );
      }

      // =======================================================
      // SORT NEAREST FIRST
      // =======================================================

      result.sort((NearbyPlace a, NearbyPlace b) {
        final double? aDistance = _distanceFromLabel(a.distance);

        final double? bDistance = _distanceFromLabel(b.distance);

        if (aDistance == null && bDistance == null) {
          return a.name.compareTo(b.name);
        }

        if (aDistance == null) {
          return 1;
        }

        if (bDistance == null) {
          return -1;
        }

        return aDistance.compareTo(bDistance);
      });

      // =======================================================
      // HOME PAGE LIMIT
      //
      // Homepage only needs a small nearby list.
      // Full Explore Map can show many more places.
      // =======================================================

      nearbyPlaces
        ..clear()
        ..addAll(result.take(12));
    } catch (e, st) {
      debugPrint('[MainHome] loadNearbyPlaces error: $e\n$st');

      _nearbyError = e.toString();

      nearbyPlaces.clear();
    } finally {
      _nearbyLoading = false;

      notifyListeners();
    }
  }

  // ===========================================================
  // RESOLVE PLACE IMAGE
  //
  // Supports:
  //
  // image_url:
  // https://...
  //
  // image_path:
  // penang/penang_city_hall.jpeg
  //
  // or:
  // place-images/penang/penang_city_hall.jpeg
  // ===========================================================

  String _resolvePlaceImage(Map<String, dynamic> row) {
    // =========================================================
    // DIRECT IMAGE URL
    // =========================================================

    final String imageUrl = (row['image_url'] ?? '').toString().trim();

    if (_isHttpUrl(imageUrl)) {
      return imageUrl;
    }

    // =========================================================
    // STORAGE PATH
    // =========================================================

    String imagePath = (row['image_path'] ?? '').toString().trim();

    if (imagePath.isEmpty || imagePath.toLowerCase() == 'null') {
      return '';
    }

    // Some rows may already contain full URL.
    if (_isHttpUrl(imagePath)) {
      return imagePath;
    }

    // Remove bucket prefix if stored in old format.
    if (imagePath.startsWith('place-images/')) {
      imagePath = imagePath.substring('place-images/'.length);
    }

    if (imagePath.isEmpty) {
      return '';
    }

    return _supabase.storage.from('place-images').getPublicUrl(imagePath);
  }

  // ===========================================================
  // MAP CATEGORY
  // ===========================================================

  void setMapCategory(String category) {
    if (_mapCategory == category) {
      return;
    }

    _mapCategory = category;

    notifyListeners();
  }

  // ===========================================================
  // RESET MAP
  // ===========================================================

  void resetMap() {
    mapController.move(currentMapCenter, 15.2);
  }

  // ===========================================================
  // ZOOM IN
  // ===========================================================

  void zoomIn() {
    final camera = mapController.camera;

    final double nextZoom = (camera.zoom + 1).clamp(2.0, 19.0).toDouble();

    mapController.move(camera.center, nextZoom);
  }

  // ===========================================================
  // ZOOM OUT
  // ===========================================================

  void zoomOut() {
    final camera = mapController.camera;

    final double nextZoom = (camera.zoom - 1).clamp(2.0, 19.0).toDouble();

    mapController.move(camera.center, nextZoom);
  }

  // ===========================================================
  // GET POSITION SAFELY
  // ===========================================================

  Future<Position?> _getPositionSafely() async {
    try {
      final bool enabled = await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  // ===========================================================
  // CATEGORY MAPPING
  //
  // This is only for the Home map:
  //
  // Attractions / Food / Transport
  // ===========================================================

  static String _categoryFor(Map<String, dynamic> row) {
    // Explicit food flag.
    if (row['is_food_destination'] == true) {
      return 'Food';
    }

    final String type = (row['place_type'] ?? '').toString().toLowerCase();

    // =========================================================
    // TRANSPORT
    // =========================================================

    if (type.contains('station') ||
        type.contains('transport') ||
        type.contains('terminal') ||
        type.contains('airport') ||
        type.contains('bus') ||
        type.contains('ferry')) {
      return 'Transport';
    }

    // =========================================================
    // FOOD
    // =========================================================

    if (type.contains('restaurant') ||
        type.contains('cafe') ||
        type.contains('food')) {
      return 'Food';
    }

    // =========================================================
    // DEFAULT
    //
    // The homepage only has:
    // Attractions / Food / Transport
    //
    // Heritage, culture, shopping, nature etc. are grouped
    // under Attractions here.
    // =========================================================

    return 'Attraction';
  }

  // ===========================================================
  // DISTANCE LABEL
  // ===========================================================

  static String _distanceLabel(double? km) {
    if (km == null) {
      return '—';
    }

    if (km < 1) {
      return '${(km * 1000).round()} m';
    }

    return '${km.toStringAsFixed(1)} km';
  }

  // ===========================================================
  // PARSE DISTANCE LABEL
  // ===========================================================

  static double? _distanceFromLabel(String value) {
    final String text = value.trim().toLowerCase();

    if (text.endsWith('km')) {
      return double.tryParse(text.replaceAll('km', '').trim());
    }

    if (text.endsWith('m')) {
      final double? metres = double.tryParse(text.replaceAll('m', '').trim());

      if (metres != null) {
        return metres / 1000;
      }
    }

    return null;
  }

  // ===========================================================
  // DOUBLE PARSER
  // ===========================================================

  static double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  // ===========================================================
  // HAVERSINE DISTANCE
  // ===========================================================

  static double _distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371.0;

    final double dLat = _toRadians(lat2 - lat1);

    final double dLon = _toRadians(lon2 - lon1);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadius * c;
  }

  // ===========================================================
  // DEGREE TO RADIAN
  // ===========================================================

  static double _toRadians(double degrees) {
    return degrees * math.pi / 180;
  }

  // ===========================================================
  // DISPOSE
  // ===========================================================

  @override
  void dispose() {
    mapController.dispose();

    super.dispose();
  }
}