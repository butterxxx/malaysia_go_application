import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/main_home_model.dart';

class MainHomeController extends ChangeNotifier {
  MainHomeController({
    SupabaseClient? supabaseClient,
  }) : _supabase =
      supabaseClient ?? Supabase.instance.client {
    loadFeaturedTrip();
    loadNearbyPlaces();
  }

  final SupabaseClient _supabase;

  final MapController mapController = MapController();

  static const LatLng penangCenter = LatLng(
    5.4162,
    100.3360,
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

    return penangCenter;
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
    final wanted = _mapCategory.toLowerCase();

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

      // RLS decides which trips the user can see.
      // This therefore works for owned trips and joined/shared trips
      // when your trips_select_owner_or_member policy is enabled.
      final rows = await _supabase
          .from('trips')
          .select()
          .inFilter(
        'trip_status',
        [
          'ongoing',
          'ready',
          'preparing',
        ],
      )
          .limit(30);

      final trips = (rows as List)
          .map(
            (e) => HomeTripCardData(
          raw: Map<String, dynamic>.from(
            e as Map,
          ),
        ),
      )
          .toList();

      if (trips.isEmpty) {
        _featuredTrip = null;
        return;
      }

      trips.sort(
            (a, b) {
          final aPriority =
          _statusPriority(a.status);

          final bPriority =
          _statusPriority(b.status);

          if (aPriority != bPriority) {
            return aPriority.compareTo(
              bPriority,
            );
          }

          final aDate = a.startDate;
          final bDate = b.startDate;

          if (aDate == null &&
              bDate == null) {
            return 0;
          }

          if (aDate == null) return 1;
          if (bDate == null) return -1;

          return aDate.compareTo(bDate);
        },
      );

      _featuredTrip = trips.first;
    } catch (e) {
      _featuredTripError =
          e.toString();
      _featuredTrip = null;
    } finally {
      _featuredTripLoading = false;
      notifyListeners();
    }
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
            rating:
            rating,
            image:
            image,
            latitude:
            latitude,
            longitude:
            longitude,
            raw:
            row,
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
      _nearbyError =
          e.toString();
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

    _mapCategory =
        category;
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
      11.0,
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
      11.0,
      19.0,
    )
        .toDouble();

    mapController.move(
      camera.center,
      nextZoom,
    );
  }

  Future<Position?>
  _getPositionSafely() async {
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
              LocationPermission
                  .deniedForever) {
        return null;
      }

      return await Geolocator
          .getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy:
          LocationAccuracy.high,
          timeLimit:
          Duration(
            seconds: 10,
          ),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static String _categoryFor(
      Map<String, dynamic> row,
      ) {
    if (row[
    'is_food_destination'] ==
        true) {
      return 'Food';
    }

    final type =
    (row['place_type'] ??
        '')
        .toString()
        .toLowerCase();

    if (type.contains(
        'station') ||
        type.contains(
            'transport') ||
        type.contains(
            'terminal') ||
        type.contains(
            'airport') ||
        type.contains('bus') ||
        type.contains(
            'ferry')) {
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

  static double?
  _distanceFromLabel(
      String value,
      ) {
    final text =
    value.trim().toLowerCase();

    if (text.endsWith('km')) {
      return double.tryParse(
        text
            .replaceAll(
          'km',
          '',
        )
            .trim(),
      );
    }

    if (text.endsWith('m')) {
      final metres =
      double.tryParse(
        text
            .replaceAll(
          'm',
          '',
        )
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
              math.sqrt(
                1 - a,
              ),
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
