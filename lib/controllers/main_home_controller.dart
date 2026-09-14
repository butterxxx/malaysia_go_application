import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/main_home_model.dart';

class _HomeTripProgress {
  final int visited;
  final int total;

  const _HomeTripProgress({
    required this.visited,
    required this.total,
  });

  double get value {
    if (total <= 0) {
      return 0.0;
    }

    return (visited / total)
        .clamp(0.0, 1.0)
        .toDouble();
  }
}

class MainHomeController extends ChangeNotifier {
  MainHomeController({
    SupabaseClient? supabaseClient,
  }) : _supabase =
      supabaseClient ?? Supabase.instance.client {
    refreshHome();
  }

  final SupabaseClient _supabase;

  final MapController mapController = MapController();

  // This is only a fallback map center before location is known.
  // It is NOT used as the trip destination.
  static const LatLng defaultMapCenter = LatLng(
    4.2105,
    101.9758,
  );

  String _mapCategory = 'Attractions';

  String get mapCategory => _mapCategory;

  bool _nearbyLoading = true;
  bool get nearbyLoading => _nearbyLoading;

  String? _nearbyError;
  String? get nearbyError => _nearbyError;

  bool _featuredTripLoading = true;
  bool get featuredTripLoading => _featuredTripLoading;

  String? _featuredTripError;
  String? get featuredTripError => _featuredTripError;

  HomeTripCardData? _featuredTrip;
  HomeTripCardData? get featuredTrip => _featuredTrip;

  Position? _currentPosition;
  Position? get currentPosition => _currentPosition;

  LatLng get currentMapCenter {
    final position = _currentPosition;

    if (position != null) {
      return LatLng(
        position.latitude,
        position.longitude,
      );
    }

    return defaultMapCenter;
  }

  final List<HomeFeatureItem> features = const [
    HomeFeatureItem(
      title: 'AI Travel Plan',
      image:
      'assets/images/cheerful_ai_travel_robot_badge.png',
      type: HomeFeatureType.aiTravelPlan,
    ),
    HomeFeatureItem(
      title: 'Cultural\nDiscovery',
      image:
      'assets/images/joyful_malaysian_tiger_mascot_badge.png',
      type: HomeFeatureType.culturalDiscovery,
    ),
    HomeFeatureItem(
      title: 'Mobility\nGuide',
      image:
      'assets/images/glossy_cartoon_city_bus_badge.png',
      type: HomeFeatureType.mobilityGuide,
    ),
    HomeFeatureItem(
      title: 'Rewards &\nAchievements',
      image:
      'assets/images/glossy_trophy_and_gifts_badge.png',
      type: HomeFeatureType.rewardsAchievements,
    ),
    HomeFeatureItem(
      title: 'Community',
      image:
      'assets/images/kawaii_tiger_community_badge.png',
      type: HomeFeatureType.community,
    ),
  ];

  final List<NearbyPlace> nearbyPlaces = [];

  List<NearbyPlace> get mapPlaces {
    final wanted =
    _mapCategory.toLowerCase();

    return nearbyPlaces.where((place) {
      final category =
      place.category.toLowerCase();

      if (wanted == 'attractions') {
        return category != 'food' &&
            category != 'transport';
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

  /// Call this when the Home page becomes visible again.
  Future<void> refreshHome() async {
    await Future.wait([
      loadFeaturedTrip(),
      loadNearbyPlaces(),
    ]);
  }

  // ============================================================
  // FEATURED / UPCOMING TRIP
  // ============================================================

  Future<void> loadFeaturedTrip() async {
    _featuredTripLoading = true;
    _featuredTripError = null;
    notifyListeners();

    try {
      final user =
          _supabase.auth.currentUser;

      if (user == null) {
        _featuredTrip = null;
        return;
      }

      final rows = await _supabase
          .from('trips')
          .select()
          .eq('is_deleted', false)
          .inFilter(
        'trip_status',
        [
          'ongoing',
          'ready',
          'preparing',
        ],
      )
          .limit(30);

      final List<Map<String, dynamic>> tripRows =
      (rows as List)
          .whereType<Map>()
          .map(
            (e) => Map<String, dynamic>.from(e),
      )
          .toList();

      if (tripRows.isEmpty) {
        _featuredTrip = null;
        return;
      }

      tripRows.sort(_compareTripRows);

      // Ongoing wins. Otherwise the nearest/most relevant upcoming trip.
      final Map<String, dynamic> selected =
      Map<String, dynamic>.from(
        tripRows.first,
      );

      final String selectedTripId =
          selected['id']?.toString() ?? '';

      // Dynamically derive a cover image from the confirmed itinerary.
      final String cover =
      await _loadTripCoverImage(
        selectedTripId,
      );

      if (cover.isNotEmpty) {
        selected['trip_cover_image'] = cover;
      }

      // IMPORTANT:
      // Homepage ongoing progress must use the SAME meaning as
      // Ongoing Trips: checked-in places / total itinerary places.
      // It must NOT use elapsed trip days.
      final String selectedStatus =
      (selected['trip_status'] ??
          selected['status'] ??
          '')
          .toString()
          .toLowerCase();

      if (selectedStatus == 'ongoing' &&
          selectedTripId.isNotEmpty) {
        final progress =
        await _loadOngoingTripProgress(
          tripId: selectedTripId,
          userId: user.id,
        );

        selected['_visited_count'] =
            progress.visited;

        selected['_total_places'] =
            progress.total;

        selected['_progress_value'] =
            progress.value;
      }

      _featuredTrip =
          HomeTripCardData(raw: selected);
    } catch (e, st) {
      debugPrint(
        '[MainHome] loadFeaturedTrip error: $e\n$st',
      );

      _featuredTripError = e.toString();
      _featuredTrip = null;
    } finally {
      _featuredTripLoading = false;
      notifyListeners();
    }
  }

  Future<_HomeTripProgress>
  _loadOngoingTripProgress({
    required String tripId,
    required String userId,
  }) async {
    try {
      final dayRows = await _supabase
          .from('itinerary_days')
          .select('id')
          .eq(
        'trip_id',
        tripId,
      );

      final dayIds =
      (dayRows as List)
          .whereType<Map>()
          .map(
            (row) =>
        row['id']
            ?.toString() ??
            '',
      )
          .where(
            (id) => id.isNotEmpty,
      )
          .toList();

      if (dayIds.isEmpty) {
        return const _HomeTripProgress(
          visited: 0,
          total: 0,
        );
      }

      final itemRows = await _supabase
          .from('itinerary_items')
          .select('id, place_id')
          .inFilter(
        'itinerary_day_id',
        dayIds,
      );

      final placeIds =
      (itemRows as List)
          .whereType<Map>()
          .map(
            (row) =>
        row['place_id']
            ?.toString() ??
            '',
      )
          .where(
            (id) => id.isNotEmpty,
      )
          .toSet();

      final int total =
          placeIds.length;

      if (total == 0) {
        return const _HomeTripProgress(
          visited: 0,
          total: 0,
        );
      }

      final checkRows = await _supabase
          .from('trip_checkins')
          .select('place_id')
          .eq(
        'trip_id',
        tripId,
      )
          .eq(
        'user_id',
        userId,
      );

      final visitedPlaceIds =
      (checkRows as List)
          .whereType<Map>()
          .map(
            (row) =>
        row['place_id']
            ?.toString() ??
            '',
      )
          .where(
            (id) =>
        id.isNotEmpty &&
            placeIds.contains(id),
      )
          .toSet();

      return _HomeTripProgress(
        visited:
        visitedPlaceIds.length,
        total: total,
      );
    } catch (e, st) {
      debugPrint(
        '[MainHome] progress error: $e\n$st',
      );

      return const _HomeTripProgress(
        visited: 0,
        total: 0,
      );
    }
  }

  int _compareTripRows(
      Map<String, dynamic> a,
      Map<String, dynamic> b,
      ) {
    final aStatus =
    (a['trip_status'] ?? a['status'] ?? '')
        .toString()
        .toLowerCase();

    final bStatus =
    (b['trip_status'] ?? b['status'] ?? '')
        .toString()
        .toLowerCase();

    final aPriority =
    _statusPriority(aStatus);

    final bPriority =
    _statusPriority(bStatus);

    if (aPriority != bPriority) {
      return aPriority.compareTo(bPriority);
    }

    final aStart =
    DateTime.tryParse(
      a['start_date']?.toString() ?? '',
    );

    final bStart =
    DateTime.tryParse(
      b['start_date']?.toString() ?? '',
    );

    if (aStart != null &&
        bStart != null) {
      return aStart.compareTo(bStart);
    }

    if (aStart != null) return -1;
    if (bStart != null) return 1;

    final aCreated =
    DateTime.tryParse(
      a['created_at']?.toString() ?? '',
    );

    final bCreated =
    DateTime.tryParse(
      b['created_at']?.toString() ?? '',
    );

    if (aCreated != null &&
        bCreated != null) {
      return bCreated.compareTo(aCreated);
    }

    return 0;
  }

  static int _statusPriority(
      String status,
      ) {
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

  Future<String> _loadTripCoverImage(
      String tripId,
      ) async {
    if (tripId.isEmpty) {
      return '';
    }

    try {
      final dayRows = await _supabase
          .from('itinerary_days')
          .select('id, day_number')
          .eq(
        'trip_id',
        tripId,
      )
          .order(
        'day_number',
        ascending: true,
      );

      final days =
      (dayRows as List)
          .whereType<Map>()
          .map(
            (row) =>
        Map<String, dynamic>.from(
          row,
        ),
      )
          .toList();

      if (days.isEmpty) {
        return '';
      }

      for (final day in days) {
        final String dayId =
            day['id']?.toString() ?? '';

        if (dayId.isEmpty) {
          continue;
        }

        final itemRows =
        await _supabase
            .from('itinerary_items')
            .select(
          'place_id, sequence_no',
        )
            .eq(
          'itinerary_day_id',
          dayId,
        )
            .order(
          'sequence_no',
          ascending: true,
        );

        final items =
        (itemRows as List)
            .whereType<Map>()
            .map(
              (row) =>
          Map<String, dynamic>.from(
            row,
          ),
        )
            .toList();

        for (final item in items) {
          final String placeId =
              item['place_id']
                  ?.toString()
                  .trim() ??
                  '';

          if (placeId.isEmpty) {
            continue;
          }

          final place = await _supabase
              .from('places')
              .select(
            'image_url, image_path',
          )
              .eq(
            'id',
            placeId,
          )
              .maybeSingle();

          if (place == null) {
            continue;
          }

          final String imageUrl =
          (place['image_url'] ?? '')
              .toString()
              .trim();

          if (_isHttpUrl(imageUrl)) {
            return imageUrl;
          }

          String imagePath =
          (place['image_path'] ?? '')
              .toString()
              .trim();

          if (imagePath.isEmpty ||
              imagePath.toLowerCase() ==
                  'null') {
            continue;
          }

          if (_isHttpUrl(imagePath)) {
            return imagePath;
          }

          if (imagePath.startsWith(
            'place-images/',
          )) {
            imagePath =
                imagePath.substring(
                  'place-images/'.length,
                );
          }

          if (imagePath.isEmpty) {
            continue;
          }

          return _supabase.storage
              .from('place-images')
              .getPublicUrl(
            imagePath,
          );
        }
      }

      return '';
    } catch (e) {
      debugPrint(
        '[MainHome] trip cover lookup skipped: $e',
      );

      return '';
    }
  }

  bool _isHttpUrl(
      String value,
      ) {
    return value.startsWith(
      'http://',
    ) ||
        value.startsWith(
          'https://',
        );
  }

  // ============================================================
  // NEARBY / MAP
  // ============================================================

  Future<void> loadNearbyPlaces() async {
    _nearbyLoading = true;
    _nearbyError = null;
    notifyListeners();

    try {
      _currentPosition =
      await _getPositionSafely();

      final rows = await _supabase
          .from('places')
          .select()
          .eq('routing_enabled', true)
          .limit(250);

      final result = <NearbyPlace>[];

      for (final raw in rows) {
        final row =
        Map<String, dynamic>.from(
          raw as Map,
        );

        final latitude =
        _toDouble(
          row['latitude'],
        );

        final longitude =
        _toDouble(
          row['longitude'],
        );

        double? distanceKm;

        if (_currentPosition != null &&
            latitude != null &&
            longitude != null) {
          distanceKm =
              _distanceKm(
                _currentPosition!.latitude,
                _currentPosition!.longitude,
                latitude,
                longitude,
              );
        }

        final imageUrl =
        (row['image_url'] ?? '')
            .toString()
            .trim();

        final imagePath =
        (row['image_path'] ?? '')
            .toString()
            .trim();

        final image =
        imageUrl.isNotEmpty
            ? imageUrl
            : imagePath;

        final rating =
            _toDouble(
              row['rating'],
            ) ??
                0.0;

        result.add(
          NearbyPlace(
            id:
            (row['id'] ?? '')
                .toString(),
            name:
            (row['name'] ??
                'Place')
                .toString(),
            category:
            _categoryFor(row),
            distance:
            _distanceLabel(
              distanceKm,
            ),
            rating: rating,
            image: image,
            latitude: latitude,
            longitude: longitude,
            raw: row,
          ),
        );
      }

      result.sort(
            (a, b) {
          final ad =
          _distanceFromLabel(
            a.distance,
          );

          final bd =
          _distanceFromLabel(
            b.distance,
          );

          if (ad == null &&
              bd == null) {
            return 0;
          }

          if (ad == null) return 1;
          if (bd == null) return -1;

          return ad.compareTo(bd);
        },
      );

      nearbyPlaces
        ..clear()
        ..addAll(
          result.take(40),
        );
    } catch (e) {
      _nearbyError = e.toString();
    } finally {
      _nearbyLoading = false;
      notifyListeners();
    }
  }

  void setMapCategory(
      String category,
      ) {
    if (_mapCategory ==
        category) {
      return;
    }

    _mapCategory = category;
    notifyListeners();
  }

  void resetMap() {
    mapController.move(
      currentMapCenter,
      15.2,
    );
  }

  void zoomIn() {
    final camera =
        mapController.camera;

    final double nextZoom =
    (camera.zoom + 1)
        .clamp(
      2.0,
      19.0,
    )
        .toDouble();

    mapController.move(
      camera.center,
      nextZoom,
    );
  }

  void zoomOut() {
    final camera =
        mapController.camera;

    final double nextZoom =
    (camera.zoom - 1)
        .clamp(
      2.0,
      19.0,
    )
        .toDouble();

    mapController.move(
      camera.center,
      nextZoom,
    );
  }

  Future<Position?> _getPositionSafely() async {
    try {
      final enabled =
      await Geolocator
          .isLocationServiceEnabled();

      if (!enabled) {
        return null;
      }

      var permission =
      await Geolocator
          .checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator
            .requestPermission();
      }

      if (permission ==
          LocationPermission.denied ||
          permission ==
              LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator
          .getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy:
          LocationAccuracy.high,
          timeLimit:
          Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static String _categoryFor(
      Map<String, dynamic> row,
      ) {
    if (row['is_food_destination'] ==
        true) {
      return 'Food';
    }

    final type =
    (row['place_type'] ?? '')
        .toString()
        .toLowerCase();

    if (type.contains('station') ||
        type.contains('transport') ||
        type.contains('terminal') ||
        type.contains('airport') ||
        type.contains('bus') ||
        type.contains('ferry')) {
      return 'Transport';
    }

    return 'Attraction';
  }

  static String _distanceLabel(
      double? km,
      ) {
    if (km == null) {
      return '—';
    }

    if (km < 1) {
      return '${(km * 1000).round()} m';
    }

    return '${km.toStringAsFixed(1)} km';
  }

  static double? _distanceFromLabel(
      String value,
      ) {
    final text =
    value.trim().toLowerCase();

    if (text.endsWith('km')) {
      return double.tryParse(
        text
            .replaceAll('km', '')
            .trim(),
      );
    }

    if (text.endsWith('m')) {
      final metres =
      double.tryParse(
        text
            .replaceAll('m', '')
            .trim(),
      );

      if (metres != null) {
        return metres / 1000;
      }
    }

    return null;
  }

  static double? _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    );
  }

  static double _distanceKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    const earthRadius = 6371.0;

    final dLat =
    _toRadians(
      lat2 - lat1,
    );

    final dLon =
    _toRadians(
      lon2 - lon1,
    );

    final a =
        math.sin(dLat / 2) *
            math.sin(dLat / 2) +
            math.cos(
              _toRadians(lat1),
            ) *
                math.cos(
                  _toRadians(lat2),
                ) *
                math.sin(dLon / 2) *
                math.sin(dLon / 2);

    final c =
        2 *
            math.atan2(
              math.sqrt(a),
              math.sqrt(1 - a),
            );

    return earthRadius * c;
  }

  static double _toRadians(
      double degrees,
      ) {
    return degrees *
        math.pi /
        180;
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }
}
