import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class ExplorePlace {
  final Map<String, dynamic> raw;
  final double? distanceKm;
  final String source;

  const ExplorePlace({
    required this.raw,
    required this.distanceKm,
    this.source = 'supabase',
  });

  String get id => (raw['id'] ?? raw['place_id'] ?? '').toString();
  String get name => (raw['name'] ?? raw['formatted'] ?? 'Place').toString();

  String get description => (raw['description'] ?? '').toString();

  String get address {
    final values = [
      raw['address'],
      raw['formatted'],
      raw['address_line1'],
      raw['street'],
      raw['suburb'],
      raw['city'],
      raw['state'],
    ];

    for (final value in values) {
      final text = (value ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }

    return '';
  }

  double? get latitude => _toDouble(raw['latitude'] ?? raw['lat']);
  double? get longitude => _toDouble(raw['longitude'] ?? raw['lon']);
  double? get rating => _toDouble(raw['rating']);
  double? get entryFee => _toDouble(raw['entry_fee']);

  String get imageUrl {
    final direct = (raw['image_url'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;

    final path = (raw['image_path'] ?? '').toString().trim();
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    return '';
  }

  bool get isFood {
    if (raw['is_food_destination'] == true) return true;

    final categories = _categoriesLower;
    return categories.any((c) =>
    c.startsWith('catering') ||
        c.contains('restaurant') ||
        c.contains('cafe') ||
        c.contains('fast_food') ||
        c.contains('food'));
  }

  String get placeType =>
      (raw['place_type'] ?? raw['result_type'] ?? '').toString().trim();

  List<String> get _categoriesLower {
    final dynamic value = raw['external_categories'] ?? raw['categories'];

    if (value is List) {
      return value.map((e) => e.toString().toLowerCase()).toList();
    }

    return value
        .toString()
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String get categoryLabel {
    if (isFood) return 'Food';

    final categories = _categoriesLower;
    final type = placeType.toLowerCase();

    if (categories.any((c) =>
    c.startsWith('public_transport') ||
        c.startsWith('service.vehicle') ||
        c.contains('bus') ||
        c.contains('train')) ||
        type.contains('station') ||
        type.contains('transport') ||
        type.contains('terminal') ||
        type.contains('airport') ||
        type.contains('bus') ||
        type.contains('ferry')) {
      return 'Transport';
    }

    if (categories.any((c) =>
    c.startsWith('commercial') ||
        c.contains('shopping') ||
        c.contains('mall'))) {
      return 'Shopping';
    }

    if (categories.any((c) =>
    c.startsWith('natural') ||
        c.contains('park') ||
        c.contains('beach') ||
        c.contains('mountain'))) {
      return 'Nature';
    }

    if (categories.any((c) =>
    c.startsWith('heritage') ||
        c.contains('museum') ||
        c.contains('culture') ||
        c.contains('religion'))) {
      return 'Culture';
    }

    if (categories.any((c) =>
    c.startsWith('entertainment') ||
        c.contains('cinema') ||
        c.contains('theme_park'))) {
      return 'Entertainment';
    }

    if (categories.any((c) =>
    c.startsWith('accommodation') ||
        c.contains('hotel'))) {
      return 'Accommodation';
    }

    return 'Attraction';
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
}

class ExploreFilterState {
  final Set<String> categories;
  final double radiusKm;
  final bool includeLivePlaces;
  final bool curatedOnlyWithImages;

  const ExploreFilterState({
    this.categories = const {'Attraction'},
    this.radiusKm = 20,
    this.includeLivePlaces = true,
    this.curatedOnlyWithImages = false,
  });

  ExploreFilterState copyWith({
    Set<String>? categories,
    double? radiusKm,
    bool? includeLivePlaces,
    bool? curatedOnlyWithImages,
  }) {
    return ExploreFilterState(
      categories: categories ?? this.categories,
      radiusKm: radiusKm ?? this.radiusKm,
      includeLivePlaces: includeLivePlaces ?? this.includeLivePlaces,
      curatedOnlyWithImages:
      curatedOnlyWithImages ?? this.curatedOnlyWithImages,
    );
  }
}

class PlaceExploreService {
  PlaceExploreService({SupabaseClient? client})
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  String get _geoapifyKey =>
      (dotenv.env['GEOAPIFY_API_KEY'] ?? '').trim();

  Future<Position?> getCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return null;
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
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

  Future<List<ExplorePlace>> loadCuratedPlaces({
    required double? currentLatitude,
    required double? currentLongitude,
    int limit = 500,
  }) async {
    final rows = await supabase
        .from('places')
        .select()
        .eq('routing_enabled', true)
        .limit(limit);

    final result = <ExplorePlace>[];

    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final lat = ExplorePlace._toDouble(row['latitude']);
      final lng = ExplorePlace._toDouble(row['longitude']);

      double? distance;

      if (currentLatitude != null &&
          currentLongitude != null &&
          lat != null &&
          lng != null) {
        distance = _haversineKm(
          currentLatitude,
          currentLongitude,
          lat,
          lng,
        );
      }

      result.add(
        ExplorePlace(
          raw: row,
          distanceKm: distance,
          source: 'supabase',
        ),
      );
    }

    return result;
  }

  Future<List<ExplorePlace>> loadLivePlaces({
    required double centerLat,
    required double centerLng,
    required ExploreFilterState filters,
    int limit = 120,
  }) async {
    if (_geoapifyKey.isEmpty || !filters.includeLivePlaces) {
      return [];
    }

    final categories = _geoapifyCategories(filters.categories);

    final uri = Uri.https(
      'api.geoapify.com',
      '/v2/places',
      {
        'categories': categories,
        'filter':
        'circle:$centerLng,$centerLat,${(filters.radiusKm * 1000).round()}',
        'bias': 'proximity:$centerLng,$centerLat',
        'limit': '$limit',
        'apiKey': _geoapifyKey,
      },
    );

    final response = await http.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Geoapify Places API ${response.statusCode}: ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final features = (decoded['features'] as List? ?? const []);

    return features.map((feature) {
      final f = Map<String, dynamic>.from(feature as Map);
      final properties =
      Map<String, dynamic>.from((f['properties'] ?? const {}) as Map);

      final geometry =
      Map<String, dynamic>.from((f['geometry'] ?? const {}) as Map);
      final coords = (geometry['coordinates'] as List? ?? const []);

      if (coords.length >= 2) {
        properties['longitude'] = coords[0];
        properties['latitude'] = coords[1];
      }

      properties['external_source'] = 'geoapify_live';
      properties['external_place_id'] = properties['place_id'];
      properties['external_categories'] = properties['categories'];
      properties['address'] = properties['formatted'];
      properties['city'] = properties['city'] ??
          properties['county'] ??
          properties['state_district'];

      final lat = ExplorePlace._toDouble(properties['latitude']);
      final lng = ExplorePlace._toDouble(properties['longitude']);

      final distance = lat != null && lng != null
          ? _haversineKm(centerLat, centerLng, lat, lng)
          : null;

      return ExplorePlace(
        raw: properties,
        distanceKm: distance,
        source: 'geoapify',
      );
    }).toList();
  }

  /// Text/brand search is deliberately separate from category browsing.
  /// This is what allows a query such as "ZUS Coffee" to return many branches.
  Future<List<ExplorePlace>> searchLiveByText({
    required String query,
    required double centerLat,
    required double centerLng,
    double radiusKm = 50,
    int limit = 50,
  }) async {
    if (_geoapifyKey.isEmpty || query.trim().isEmpty) {
      return [];
    }

    // A rectangular/circular geographic filter prevents results from jumping
    // to branches in other states/countries while still allowing many branches.
    final uri = Uri.https(
      'api.geoapify.com',
      '/v1/geocode/search',
      {
        'text': query.trim(),
        'filter':
        'circle:$centerLng,$centerLat,${(radiusKm * 1000).round()}',
        'bias': 'proximity:$centerLng,$centerLat',
        'limit': '$limit',
        'format': 'geojson',
        'apiKey': _geoapifyKey,
      },
    );

    final response = await http.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Geoapify Search API ${response.statusCode}: ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final features = (decoded['features'] as List? ?? const []);

    return features.map((feature) {
      final f = Map<String, dynamic>.from(feature as Map);
      final properties =
      Map<String, dynamic>.from((f['properties'] ?? const {}) as Map);

      final geometry =
      Map<String, dynamic>.from((f['geometry'] ?? const {}) as Map);
      final coords = (geometry['coordinates'] as List? ?? const []);

      if (coords.length >= 2) {
        properties['longitude'] = coords[0];
        properties['latitude'] = coords[1];
      }

      properties['external_source'] = 'geoapify_search';
      properties['external_place_id'] = properties['place_id'];
      properties['external_categories'] = properties['categories'];
      properties['address'] = properties['formatted'];

      final lat = ExplorePlace._toDouble(properties['latitude']);
      final lng = ExplorePlace._toDouble(properties['longitude']);

      final distance = lat != null && lng != null
          ? _haversineKm(centerLat, centerLng, lat, lng)
          : null;

      return ExplorePlace(
        raw: properties,
        distanceKm: distance,
        source: 'geoapify_search',
      );
    }).toList();
  }

  List<ExplorePlace> mergeAndDedupe(
      List<ExplorePlace> curated,
      List<ExplorePlace> live,
      ) {
    final map = <String, ExplorePlace>{};

    String keyFor(ExplorePlace p) {
      final externalId =
      (p.raw['external_place_id'] ?? p.raw['place_id'] ?? '')
          .toString()
          .trim();

      if (externalId.isNotEmpty) {
        return 'external:$externalId';
      }

      final lat = p.latitude?.toStringAsFixed(5) ?? '';
      final lng = p.longitude?.toStringAsFixed(5) ?? '';
      return '${p.name.toLowerCase()}|$lat|$lng';
    }

    // Curated rows win when the same place exists in both sources.
    for (final p in live) {
      map[keyFor(p)] = p;
    }

    for (final p in curated) {
      map[keyFor(p)] = p;
    }

    return map.values.toList();
  }

  List<ExplorePlace> applyFilters({
    required List<ExplorePlace> places,
    required ExploreFilterState filters,
    required String query,
  }) {
    final q = query.trim().toLowerCase();

    final filtered = places.where((place) {
      if (filters.curatedOnlyWithImages &&
          place.source == 'supabase' &&
          place.imageUrl.isEmpty) {
        return false;
      }

      if (filters.categories.isNotEmpty &&
          !filters.categories.contains(place.categoryLabel)) {
        return false;
      }

      if (place.distanceKm != null &&
          place.distanceKm! > filters.radiusKm) {
        return false;
      }

      if (q.isEmpty) return true;

      final haystack = [
        place.name,
        place.description,
        place.address,
        place.raw['city'],
        place.raw['state'],
        place.raw['area_name'],
        place.raw['locality'],
        place.raw['place_type'],
        place.raw['brand'],
        place.raw['operator'],
      ].whereType<Object>().join(' ').toLowerCase();

      return haystack.contains(q);
    }).toList();

    filtered.sort((a, b) {
      if (a.distanceKm == null && b.distanceKm == null) {
        return a.name.compareTo(b.name);
      }
      if (a.distanceKm == null) return 1;
      if (b.distanceKm == null) return -1;
      return a.distanceKm!.compareTo(b.distanceKm!);
    });

    return filtered;
  }

  Future<List<Map<String, dynamic>>> loadOpeningHours(
      String placeId,
      ) async {
    if (placeId.trim().isEmpty) return [];

    try {
      final rows = await supabase
          .from('place_opening_hours')
          .select()
          .eq('place_id', placeId);

      return (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> loadPrices(
      String placeId,
      ) async {
    if (placeId.trim().isEmpty) return [];

    try {
      final rows = await supabase
          .from('place_prices')
          .select()
          .eq('place_id', placeId);

      return (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<ExplorePlace>> loadNearbyPlaces({
    required ExplorePlace place,
    required double? currentLatitude,
    required double? currentLongitude,
    int limit = 8,
  }) async {
    final all = await loadCuratedPlaces(
      currentLatitude: currentLatitude,
      currentLongitude: currentLongitude,
    );

    final originLat = place.latitude;
    final originLng = place.longitude;

    if (originLat == null || originLng == null) {
      return all.where((p) => p.id != place.id).take(limit).toList();
    }

    final nearby = all
        .where((p) =>
    p.id != place.id &&
        p.latitude != null &&
        p.longitude != null)
        .map(
          (p) => ExplorePlace(
        raw: p.raw,
        distanceKm: _haversineKm(
          originLat,
          originLng,
          p.latitude!,
          p.longitude!,
        ),
        source: p.source,
      ),
    )
        .toList();

    nearby.sort((a, b) =>
        (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity));

    return nearby.take(limit).toList();
  }

  static String _geoapifyCategories(Set<String> categories) {
    final result = <String>{};

    for (final category in categories) {
      switch (category) {
        case 'Food':
          result.addAll({
            'catering.restaurant',
            'catering.cafe',
            'catering.fast_food',
            'catering.food_court',
          });
          break;
        case 'Transport':
          result.addAll({
            'public_transport',
            'service.vehicle',
          });
          break;
        case 'Shopping':
          result.addAll({
            'commercial.shopping_mall',
            'commercial.supermarket',
            'commercial.convenience',
            'commercial.clothing',
          });
          break;
        case 'Nature':
          result.addAll({
            'natural',
            'leisure.park',
            'beach',
          });
          break;
        case 'Culture':
          result.addAll({
            'heritage',
            'entertainment.museum',
            'religion',
            'tourism.sights',
          });
          break;
        case 'Entertainment':
          result.addAll({
            'entertainment',
            'leisure',
          });
          break;
        case 'Accommodation':
          result.addAll({
            'accommodation',
          });
          break;
        case 'Attraction':
        default:
          result.addAll({
            'tourism',
            'entertainment',
            'heritage',
            'leisure',
          });
          break;
      }
    }

    return result.join(',');
  }

  static double _haversineKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    const earthRadiusKm = 6371.0;

    final dLat = _radians(lat2 - lat1);
    final dLon = _radians(lon2 - lon1);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_radians(lat1)) *
            math.cos(_radians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(
      math.sqrt(a),
      math.sqrt(1 - a),
    );

    return earthRadiusKm * c;
  }

  static double _radians(double degree) {
    return degree * math.pi / 180;
  }
}
