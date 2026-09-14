import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

// =============================================================
// EXPLORE PLACE MODEL
// =============================================================

class ExplorePlace {
  final Map<String, dynamic> raw;
  final double? distanceKm;
  final String source;

  const ExplorePlace({
    required this.raw,
    required this.distanceKm,
    this.source = 'supabase',
  });

  // ===========================================================
  // BASIC FIELDS
  // ===========================================================

  String get id {
    return (raw['id'] ?? raw['place_id'] ?? '').toString();
  }

  String get name {
    return (raw['name'] ?? raw['formatted'] ?? 'Place').toString();
  }

  String get description {
    return (raw['description'] ?? '').toString();
  }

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

      if (text.isNotEmpty) {
        return text;
      }
    }

    return '';
  }

  double? get latitude {
    return _toDouble(raw['latitude'] ?? raw['lat']);
  }

  double? get longitude {
    return _toDouble(raw['longitude'] ?? raw['lon']);
  }

  double? get rating {
    return _toDouble(raw['rating']);
  }

  double? get entryFee {
    return _toDouble(raw['entry_fee']);
  }

  // ===========================================================
  // IMAGE
  // ===========================================================

  String get imagePath {
    return (raw['image_path'] ?? '').toString().trim();
  }

  String get imageUrl {
    // 1. Prefer a complete public/external URL stored in image_url.
    final direct = (raw['image_url'] ?? '').toString().trim();

    if (direct.startsWith('http://') || direct.startsWith('https://')) {
      return direct;
    }

    // 2. image_path may already contain a complete URL.
    String path = imagePath;

    if (path.isEmpty) {
      return '';
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    // 3. Otherwise treat image_path as a path inside the
    //    Supabase Storage bucket `place-images`.
    //
    //    Support both:
    //      penang/example.jpg
    //      place-images/penang/example.jpg
    if (path.startsWith('place-images/')) {
      path = path.substring('place-images/'.length);
    }

    try {
      return Supabase.instance.client.storage
          .from('place-images')
          .getPublicUrl(path);
    } catch (_) {
      return '';
    }
  }

  // ===========================================================
  // FOOD CHECK
  // ===========================================================

  bool get isFood {
    if (raw['is_food_destination'] == true) {
      return true;
    }

    final categories = _categoriesLower;

    return categories.any(
      (category) =>
          category.startsWith('catering') ||
          category.contains('restaurant') ||
          category.contains('cafe') ||
          category.contains('fast_food') ||
          category.contains('food'),
    );
  }

  // ===========================================================
  // PLACE TYPE
  // ===========================================================

  String get placeType {
    return (raw['place_type'] ?? raw['result_type'] ?? '').toString().trim();
  }

  // ===========================================================
  // EXTERNAL CATEGORIES
  // ===========================================================

  List<String> get _categoriesLower {
    final dynamic value = raw['external_categories'] ?? raw['categories'];

    if (value is List) {
      return value.map((item) => item.toString().toLowerCase()).toList();
    }

    return value
        .toString()
        .split(',')
        .map((item) => item.trim().toLowerCase())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  // ===========================================================
  // CATEGORY LABEL
  //
  // IMPORTANT:
  // Unknown places are NOT automatically classified as
  // Attraction anymore.
  // ===========================================================

  String get categoryLabel {
    if (isFood) {
      return 'Food';
    }

    final categories = _categoriesLower;
    final type = placeType.toLowerCase();

    // =========================================================
    // TRANSPORT
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('public_transport') ||
              category.startsWith('service.vehicle') ||
              category.contains('bus') ||
              category.contains('train') ||
              category.contains('ferry'),
        ) ||
        type.contains('station') ||
        type.contains('transport') ||
        type.contains('terminal') ||
        type.contains('airport') ||
        type.contains('bus') ||
        type.contains('ferry')) {
      return 'Transport';
    }

    // =========================================================
    // SHOPPING
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('commercial') ||
              category.contains('shopping') ||
              category.contains('mall') ||
              category.contains('market') ||
              category.contains('supermarket'),
        ) ||
        type.contains('shopping') ||
        type.contains('mall') ||
        type.contains('market')) {
      return 'Shopping';
    }

    // =========================================================
    // NATURE
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('natural') ||
              category.contains('park') ||
              category.contains('beach') ||
              category.contains('mountain') ||
              category.contains('garden'),
        ) ||
        type.contains('park') ||
        type.contains('beach') ||
        type.contains('nature') ||
        type.contains('garden')) {
      return 'Nature';
    }

    // =========================================================
    // CULTURE / HERITAGE
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('heritage') ||
              category.contains('museum') ||
              category.contains('culture') ||
              category.contains('religion') ||
              category.contains('historic'),
        ) ||
        type.contains('heritage') ||
        type.contains('museum') ||
        type.contains('religious') ||
        type.contains('historic') ||
        type.contains('temple') ||
        type.contains('church') ||
        type.contains('mosque')) {
      return 'Culture';
    }

    // =========================================================
    // ENTERTAINMENT
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('entertainment') ||
              category.contains('cinema') ||
              category.contains('theme_park') ||
              category.contains('zoo'),
        ) ||
        type.contains('entertainment') ||
        type.contains('cinema') ||
        type.contains('theme_park')) {
      return 'Entertainment';
    }

    // =========================================================
    // ACCOMMODATION
    // =========================================================

    if (categories.any(
          (category) =>
              category.startsWith('accommodation') ||
              category.contains('hotel') ||
              category.contains('hostel'),
        ) ||
        type.contains('hotel') ||
        type.contains('hostel') ||
        type.contains('accommodation')) {
      return 'Accommodation';
    }

    // =========================================================
    // ATTRACTION
    //
    // Only classify as Attraction when the data actually
    // indicates a tourist attraction / landmark / sight.
    // =========================================================

    if (categories.any(
          (category) =>
              category.contains('tourism.sights') ||
              category.contains('tourism.attraction') ||
              category.contains('tourist_attraction') ||
              category.contains('viewpoint'),
        ) ||
        type.contains('attraction') ||
        type.contains('landmark') ||
        type.contains('sight')) {
      return 'Attraction';
    }

    // =========================================================
    // UNKNOWN / UNCLASSIFIED
    // =========================================================

    return 'Other';
  }

  // ===========================================================
  // DOUBLE CONVERTER
  // ===========================================================

  static double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }
}

// =============================================================
// FILTER STATE
// =============================================================

class ExploreFilterState {
  final Set<String> categories;

  final double radiusKm;

  final bool includeLivePlaces;

  final bool curatedOnlyWithImages;

  const ExploreFilterState({
    this.categories = const {'Attraction'},

    // Reduced from 20 km to 10 km.
    // User can still select 20 / 50 km from Filters.
    this.radiusKm = 10,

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

// =============================================================
// PLACE EXPLORE SERVICE
// =============================================================

class PlaceExploreService {
  PlaceExploreService({SupabaseClient? client})
    : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  // ===========================================================
  // GEOAPIFY KEY
  // ===========================================================

  String get _geoapifyKey {
    return (dotenv.env['GEOAPIFY_API_KEY'] ?? '').trim();
  }

  // ===========================================================
  // CURRENT LOCATION
  // ===========================================================

  Future<Position?> getCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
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

  // ===========================================================
  // LOAD CURATED PLACES FROM SUPABASE
  // ===========================================================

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

      // Skip invalid coordinates entirely.
      if (lat == null || lng == null) {
        continue;
      }

      double? distance;

      if (currentLatitude != null && currentLongitude != null) {
        distance = _haversineKm(currentLatitude, currentLongitude, lat, lng);
      }

      result.add(
        ExplorePlace(raw: row, distanceKm: distance, source: 'supabase'),
      );
    }

    return result;
  }

  // ===========================================================
  // LOAD LIVE PLACES FROM GEOAPIFY
  // ===========================================================

  Future<List<ExplorePlace>> loadLivePlaces({
    required double centerLat,

    required double centerLng,

    required ExploreFilterState filters,

    // Reduced from 120.
    int limit = 60,
  }) async {
    if (_geoapifyKey.isEmpty || !filters.includeLivePlaces) {
      return [];
    }

    final categories = _geoapifyCategories(filters.categories);

    if (categories.trim().isEmpty) {
      return [];
    }

    final uri = Uri.https('api.geoapify.com', '/v2/places', {
      'categories': categories,

      'filter':
          'circle:$centerLng,$centerLat,'
          '${(filters.radiusKm * 1000).round()}',

      'bias': 'proximity:$centerLng,$centerLat',

      'limit': '$limit',

      'apiKey': _geoapifyKey,
    });

    final response = await http.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Geoapify Places API '
        '${response.statusCode}: '
        '${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;

    final features = decoded['features'] as List? ?? const [];

    final result = <ExplorePlace>[];

    for (final feature in features) {
      final f = Map<String, dynamic>.from(feature as Map);

      final properties = Map<String, dynamic>.from(
        (f['properties'] ?? const {}) as Map,
      );

      final geometry = Map<String, dynamic>.from(
        (f['geometry'] ?? const {}) as Map,
      );

      final coords = geometry['coordinates'] as List? ?? const [];

      if (coords.length >= 2) {
        properties['longitude'] = coords[0];

        properties['latitude'] = coords[1];
      }

      properties['external_source'] = 'geoapify_live';

      properties['external_place_id'] = properties['place_id'];

      properties['external_categories'] = properties['categories'];

      properties['address'] = properties['formatted'];

      properties['city'] =
          properties['city'] ??
          properties['county'] ??
          properties['state_district'];

      final lat = ExplorePlace._toDouble(properties['latitude']);

      final lng = ExplorePlace._toDouble(properties['longitude']);

      if (lat == null || lng == null) {
        continue;
      }

      final name = (properties['name'] ?? properties['formatted'] ?? '')
          .toString()
          .trim();

      // Ignore totally unnamed API results.
      if (name.isEmpty) {
        continue;
      }

      final distance = _haversineKm(centerLat, centerLng, lat, lng);

      final place = ExplorePlace(
        raw: properties,
        distanceKm: distance,
        source: 'geoapify',
      );

      // Ignore unclassified live API results.
      // They are usually not useful for the Explore map.
      if (place.categoryLabel == 'Other') {
        continue;
      }

      result.add(place);
    }

    return result;
  }

  // ===========================================================
  // TEXT SEARCH
  //
  // This remains separate from browsing because a user may
  // intentionally search something such as "ZUS Coffee" and
  // expect multiple branch results.
  // ===========================================================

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

    final uri = Uri.https('api.geoapify.com', '/v1/geocode/search', {
      'text': query.trim(),

      'filter':
          'circle:$centerLng,$centerLat,'
          '${(radiusKm * 1000).round()}',

      'bias': 'proximity:$centerLng,$centerLat',

      'limit': '$limit',

      'format': 'geojson',

      'apiKey': _geoapifyKey,
    });

    final response = await http.get(uri);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Geoapify Search API '
        '${response.statusCode}: '
        '${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;

    final features = decoded['features'] as List? ?? const [];

    final result = <ExplorePlace>[];

    for (final feature in features) {
      final f = Map<String, dynamic>.from(feature as Map);

      final properties = Map<String, dynamic>.from(
        (f['properties'] ?? const {}) as Map,
      );

      final geometry = Map<String, dynamic>.from(
        (f['geometry'] ?? const {}) as Map,
      );

      final coords = geometry['coordinates'] as List? ?? const [];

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

      if (lat == null || lng == null) {
        continue;
      }

      final distance = _haversineKm(centerLat, centerLng, lat, lng);

      result.add(
        ExplorePlace(
          raw: properties,
          distanceKm: distance,
          source: 'geoapify_search',
        ),
      );
    }

    return result;
  }

  // ===========================================================
  // MERGE + DEDUPE
  // ===========================================================

  List<ExplorePlace> mergeAndDedupe(
    List<ExplorePlace> curated,
    List<ExplorePlace> live,
  ) {
    final map = <String, ExplorePlace>{};

    String keyFor(ExplorePlace place) {
      final externalId =
          (place.raw['external_place_id'] ?? place.raw['place_id'] ?? '')
              .toString()
              .trim();

      if (externalId.isNotEmpty) {
        return 'external:$externalId';
      }

      final lat = place.latitude?.toStringAsFixed(5) ?? '';

      final lng = place.longitude?.toStringAsFixed(5) ?? '';

      final normalizedName = place.name.trim().toLowerCase();

      return '$normalizedName|$lat|$lng';
    }

    // Geoapify first.
    for (final place in live) {
      map[keyFor(place)] = place;
    }

    // Supabase curated places override duplicates.
    for (final place in curated) {
      map[keyFor(place)] = place;
    }

    return map.values.toList();
  }

  // ===========================================================
  // APPLY FILTERS
  // ===========================================================

  List<ExplorePlace> applyFilters({
    required List<ExplorePlace> places,

    required ExploreFilterState filters,

    required String query,
  }) {
    final q = query.trim().toLowerCase();

    final filtered = places.where((place) {
      // -----------------------------------------------------
      // VALID LOCATION
      // -----------------------------------------------------

      if (place.latitude == null || place.longitude == null) {
        return false;
      }

      // -----------------------------------------------------
      // INVALID / EMPTY NAME
      // -----------------------------------------------------

      final normalizedName = place.name.trim().toLowerCase();

      if (normalizedName.isEmpty ||
          normalizedName == 'place' ||
          normalizedName == 'unnamed') {
        return false;
      }

      // -----------------------------------------------------
      // IMAGE FILTER
      // -----------------------------------------------------

      if (filters.curatedOnlyWithImages &&
          place.source == 'supabase' &&
          place.imageUrl.isEmpty) {
        return false;
      }

      // -----------------------------------------------------
      // CATEGORY FILTER
      // -----------------------------------------------------

      if (filters.categories.isNotEmpty &&
          !filters.categories.contains(place.categoryLabel)) {
        return false;
      }

      // -----------------------------------------------------
      // RADIUS FILTER
      // -----------------------------------------------------

      if (place.distanceKm != null && place.distanceKm! > filters.radiusKm) {
        return false;
      }

      // -----------------------------------------------------
      // NO TEXT SEARCH
      // -----------------------------------------------------

      if (q.isEmpty) {
        return true;
      }

      // -----------------------------------------------------
      // TEXT SEARCH
      // -----------------------------------------------------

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

    // =========================================================
    // NEAREST FIRST
    // =========================================================

    filtered.sort((ExplorePlace a, ExplorePlace b) {
      if (a.distanceKm == null && b.distanceKm == null) {
        return a.name.compareTo(b.name);
      }

      if (a.distanceKm == null) {
        return 1;
      }

      if (b.distanceKm == null) {
        return -1;
      }

      return a.distanceKm!.compareTo(b.distanceKm!);
    });

    return filtered;
  }

  // ===========================================================
  // OPENING HOURS
  // ===========================================================

  Future<List<Map<String, dynamic>>> loadOpeningHours(String placeId) async {
    if (placeId.trim().isEmpty) {
      return [];
    }

    try {
      final rows = await supabase
          .from('place_opening_hours')
          .select()
          .eq('place_id', placeId);

      return (rows as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ===========================================================
  // PRICES
  // ===========================================================

  Future<List<Map<String, dynamic>>> loadPrices(String placeId) async {
    if (placeId.trim().isEmpty) {
      return [];
    }

    try {
      final rows = await supabase
          .from('place_prices')
          .select()
          .eq('place_id', placeId);

      return (rows as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ===========================================================
  // NEARBY PLACES
  // ===========================================================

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
      return all.where((item) => item.id != place.id).take(limit).toList();
    }

    final nearby = all
        .where(
          (item) =>
              item.id != place.id &&
              item.latitude != null &&
              item.longitude != null,
        )
        .map(
          (item) => ExplorePlace(
            raw: item.raw,

            distanceKm: _haversineKm(
              originLat,
              originLng,
              item.latitude!,
              item.longitude!,
            ),

            source: item.source,
          ),
        )
        .toList();

    nearby.sort(
      (ExplorePlace a, ExplorePlace b) => (a.distanceKm ?? double.infinity)
          .compareTo(b.distanceKm ?? double.infinity),
    );

    return nearby.take(limit).toList();
  }

  // ===========================================================
  // GEOAPIFY CATEGORY MAPPING
  //
  // Attraction has intentionally been narrowed so the Explore
  // map does not load every tourism/leisure POI in the area.
  // ===========================================================

  static String _geoapifyCategories(Set<String> categories) {
    final result = <String>{};

    for (final category in categories) {
      switch (category) {
        // =====================================================
        // FOOD
        // =====================================================

        case 'Food':
          result.addAll({
            'catering.restaurant',
            'catering.cafe',
            'catering.fast_food',
            'catering.food_court',
          });

          break;

        // =====================================================
        // TRANSPORT
        // =====================================================

        case 'Transport':
          result.addAll({'public_transport', 'service.vehicle'});

          break;

        // =====================================================
        // SHOPPING
        // =====================================================

        case 'Shopping':
          result.addAll({
            'commercial.shopping_mall',
            'commercial.supermarket',
            'commercial.convenience',
            'commercial.clothing',
          });

          break;

        // =====================================================
        // NATURE
        // =====================================================

        case 'Nature':
          result.addAll({'natural', 'leisure.park', 'beach'});

          break;

        // =====================================================
        // CULTURE
        // =====================================================

        case 'Culture':
          result.addAll({
            'heritage',
            'entertainment.museum',
            'religion',
            'tourism.sights',
          });

          break;

        // =====================================================
        // ENTERTAINMENT
        // =====================================================

        case 'Entertainment':
          result.addAll({'entertainment'});

          break;

        // =====================================================
        // ACCOMMODATION
        // =====================================================

        case 'Accommodation':
          result.addAll({'accommodation'});

          break;

        // =====================================================
        // ATTRACTION
        //
        // Previously:
        // tourism + entertainment + heritage + leisure
        //
        // That was far too broad and created hundreds of pins.
        // =====================================================

        case 'Attraction':
          result.addAll({'tourism.sights', 'heritage', 'entertainment.museum'});

          break;

        // =====================================================
        // UNKNOWN CATEGORY
        // =====================================================

        default:
          break;
      }
    }

    return result.join(',');
  }

  // ===========================================================
  // HAVERSINE DISTANCE
  // ===========================================================

  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;

    final dLat = _radians(lat2 - lat1);

    final dLon = _radians(lon2 - lon1);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_radians(lat1)) *
            math.cos(_radians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusKm * c;
  }

  // ===========================================================
  // DEGREE TO RADIAN
  // ===========================================================

  static double _radians(double degree) {
    return degree * math.pi / 180;
  }
}