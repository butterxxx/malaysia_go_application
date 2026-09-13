import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AITravelGeoapifyService {
  // ============================================================
  // API KEY
  //
  // Loaded from project-root .env:
  //
  // GEOAPIFY_API_KEY=your_real_key_here
  //
  // main.dart must call:
  // await dotenv.load(fileName: '.env');
  // before runApp().
  // ============================================================

  String get _apiKey =>
      dotenv.env['GEOAPIFY_API_KEY']?.trim() ?? '';

  bool get hasApiKey => _apiKey.isNotEmpty;

  // ============================================================
  // HOST
  // ============================================================

  static const String _host = 'api.geoapify.com';

  // ============================================================
  // TIMEOUT
  // ============================================================

  static const Duration _timeout = Duration(
    seconds: 20,
  );

  // ============================================================
  // CHECK API KEY
  // ============================================================

  void _checkApiKey() {
    if (_apiKey.isEmpty) {
      throw Exception(
        'Geoapify API key is missing from .env. '
            'Add GEOAPIFY_API_KEY=YOUR_KEY to the project-root .env file.',
      );
    }
  }

  // ============================================================
  // SEARCH PLACES
  //
  // Used by itinerary planner when curated Supabase data
  // is not enough.
  // ============================================================

  Future<List<Map<String, dynamic>>> searchPlaces({
    required double latitude,
    required double longitude,
    required List<String> interests,
    int radiusMeters = 20000,
    int limit = 30,
  }) async {
    _checkApiKey();

    _validateCoordinates(
      latitude: latitude,
      longitude: longitude,
    );

    final List<String> categories = _categoriesForInterests(
      interests,
    );

    final Uri uri = Uri.https(
      _host,
      '/v2/places',
      {
        'categories': categories.join(','),
        'filter': 'circle:$longitude,$latitude,$radiusMeters',
        'bias': 'proximity:$longitude,$latitude',
        'limit': limit.toString(),
        'lang': 'en',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http
        .get(
      uri,
      headers: {
        'Accept': 'application/json',
      },
    )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        'Geoapify Places failed: '
            '${response.statusCode} ${_shortBody(response.body)}',
      );
    }

    final dynamic decoded = jsonDecode(
      response.body,
    );

    if (decoded is! Map<String, dynamic>) {
      throw Exception(
        'Invalid Geoapify Places response.',
      );
    }

    final dynamic rawFeatures = decoded['features'];

    if (rawFeatures is! List) {
      return [];
    }

    final List<Map<String, dynamic>> results = [];
    final Set<String> seen = {};

    for (final dynamic raw in rawFeatures) {
      if (raw is! Map<String, dynamic>) {
        continue;
      }

      final Map<String, dynamic> properties =
      Map<String, dynamic>.from(
        raw['properties'] ?? {},
      );

      final dynamic geometryRaw = raw['geometry'];

      if (geometryRaw is! Map<String, dynamic>) {
        continue;
      }

      final dynamic coordinatesRaw =
      geometryRaw['coordinates'];

      if (coordinatesRaw is! List ||
          coordinatesRaw.length < 2) {
        continue;
      }

      final double placeLongitude =
      _toDouble(coordinatesRaw[0]);

      final double placeLatitude =
      _toDouble(coordinatesRaw[1]);

      if (!_isValidCoordinate(
        placeLatitude,
        placeLongitude,
      )) {
        continue;
      }

      final String name =
          properties['name']?.toString().trim() ?? '';

      if (name.isEmpty) {
        continue;
      }

      final String externalPlaceId =
          properties['place_id']?.toString().trim() ?? '';

      final String duplicateKey =
      externalPlaceId.isNotEmpty
          ? externalPlaceId
          : '${name.toLowerCase()}-'
          '${placeLatitude.toStringAsFixed(5)}-'
          '${placeLongitude.toStringAsFixed(5)}';

      if (!seen.add(duplicateKey)) {
        continue;
      }

      final List<String> geoapifyCategories =
      _toStringList(
        properties['categories'],
      );

      results.add({
        // API place has no Supabase UUID until confirmed/saved.
        'id': null,

        'name': name,

        'city': _firstNonEmpty([
          properties['city'],
          properties['town'],
          properties['municipality'],
          properties['village'],
        ]),

        'state': properties['state']?.toString(),

        'address': properties['formatted']?.toString(),

        'description': null,

        'latitude': placeLatitude,

        'longitude': placeLongitude,

        'image_path': null,

        // Geoapify does not guarantee admission price.
        // null means unknown, NOT free.
        'entry_fee': null,

        'average_visit_minutes':
        _defaultVisitMinutes(
          geoapifyCategories,
        ),

        'rating': null,

        'besttime_venue_id': null,

        'place_type': _derivePlaceType(
          geoapifyCategories,
        ),

        'categories': geoapifyCategories,

        'is_featured': false,

        'popularity_score': 0,

        'external_source': 'geoapify',

        'external_place_id': externalPlaceId,

        'source_type': 'geoapify',

        'source_url': null,

        // Route fields are populated later by planner.
        'distance_km': 0.0,

        'travel_minutes': 0,

        'route_geometry': null,

        'routing_source': null,

        'transport_mode': null,

        'start_time': '',

        'end_time': '',
      });
    }

    return results;
  }

  // ============================================================
  // POINT-TO-POINT ROUTING
  //
  // Returns:
  // - real road distance
  // - travel duration
  // - GeoJSON geometry
  // - route legs
  // ============================================================

  Future<RouteResult> getRoute({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    String mode = 'drive',
    String routeType = 'balanced',
  }) async {
    _checkApiKey();

    _validateCoordinates(
      latitude: fromLatitude,
      longitude: fromLongitude,
    );

    _validateCoordinates(
      latitude: toLatitude,
      longitude: toLongitude,
    );

    final String safeMode = _normalizeMode(
      mode,
    );

    final Uri uri = Uri.https(
      _host,
      '/v1/routing',
      {
        // Geoapify Routing uses latitude,longitude here.
        'waypoints':
        '$fromLatitude,$fromLongitude|'
            '$toLatitude,$toLongitude',
        'mode': safeMode,
        'type': routeType,
        'format': 'geojson',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http
        .get(
      uri,
      headers: {
        'Accept': 'application/json',
      },
    )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        'Geoapify Routing failed: '
            '${response.statusCode} ${_shortBody(response.body)}',
      );
    }

    final dynamic decoded = jsonDecode(
      response.body,
    );

    if (decoded is! Map<String, dynamic>) {
      throw Exception(
        'Invalid Geoapify Routing response.',
      );
    }

    final dynamic rawFeatures = decoded['features'];

    if (rawFeatures is! List ||
        rawFeatures.isEmpty) {
      throw Exception(
        'No route returned by Geoapify.',
      );
    }

    final dynamic firstRaw = rawFeatures.first;

    if (firstRaw is! Map<String, dynamic>) {
      throw Exception(
        'Invalid route feature.',
      );
    }

    final Map<String, dynamic> feature =
    Map<String, dynamic>.from(
      firstRaw,
    );

    final Map<String, dynamic> properties =
    Map<String, dynamic>.from(
      feature['properties'] ?? {},
    );

    final double distanceMeters =
    _toDouble(properties['distance']);

    final double durationSeconds =
    _toDouble(properties['time']);

    final List<RouteLegResult> legs =
    _parseRouteLegs(
      properties['legs'],
    );

    return RouteResult(
      distanceKm: distanceMeters / 1000,
      travelMinutes: durationSeconds <= 0
          ? 0
          : (durationSeconds / 60).round(),
      geometry: feature['geometry'],
      mode: safeMode,
      routingSource: 'geoapify',
      legs: legs,
    );
  }

  // ============================================================
  // MULTI-WAYPOINT ROUTE
  //
  // IMPORTANT:
  // This DOES NOT optimize waypoint order.
  // It follows the order given.
  //
  // Useful after optimizer has decided:
  // A -> C -> B -> D
  // ============================================================

  Future<RouteResult> getRouteThroughStops({
    required List<Map<String, dynamic>> stops,
    String mode = 'drive',
    String routeType = 'balanced',
  }) async {
    _checkApiKey();

    if (stops.length < 2) {
      throw Exception(
        'At least two stops are required.',
      );
    }

    final List<String> waypointValues = [];

    for (final stop in stops) {
      final double lat = _toDouble(
        stop['latitude'],
      );

      final double lng = _toDouble(
        stop['longitude'],
      );

      _validateCoordinates(
        latitude: lat,
        longitude: lng,
      );

      waypointValues.add(
        '$lat,$lng',
      );
    }

    final String safeMode = _normalizeMode(
      mode,
    );

    final Uri uri = Uri.https(
      _host,
      '/v1/routing',
      {
        'waypoints': waypointValues.join('|'),
        'mode': safeMode,
        'type': routeType,
        'format': 'geojson',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http
        .get(
      uri,
      headers: {
        'Accept': 'application/json',
      },
    )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        'Geoapify multi-stop routing failed: '
            '${response.statusCode} ${_shortBody(response.body)}',
      );
    }

    final dynamic decoded = jsonDecode(
      response.body,
    );

    if (decoded is! Map<String, dynamic>) {
      throw Exception(
        'Invalid multi-stop route response.',
      );
    }

    final dynamic rawFeatures = decoded['features'];

    if (rawFeatures is! List ||
        rawFeatures.isEmpty) {
      throw Exception(
        'No multi-stop route returned.',
      );
    }

    final dynamic firstRaw = rawFeatures.first;

    if (firstRaw is! Map) {
      throw Exception(
        'Invalid multi-stop route feature.',
      );
    }

    final Map<String, dynamic> feature =
    Map<String, dynamic>.from(
      firstRaw,
    );

    final Map<String, dynamic> properties =
    Map<String, dynamic>.from(
      feature['properties'] ?? {},
    );

    final double distanceMeters =
    _toDouble(properties['distance']);

    final double durationSeconds =
    _toDouble(properties['time']);

    return RouteResult(
      distanceKm: distanceMeters / 1000,
      travelMinutes: durationSeconds <= 0
          ? 0
          : (durationSeconds / 60).round(),
      geometry: feature['geometry'],
      mode: safeMode,
      routingSource: 'geoapify',
      legs: _parseRouteLegs(
        properties['legs'],
      ),
    );
  }

  // ============================================================
  // ROUTE MATRIX
  //
  // Used by RouteOptimizerService.
  //
  // Example:
  //
  //          A    B    C
  // A        0   20    5
  // B       18    0    8
  // C        6    7    0
  //
  // The optimizer can see A -> C is better than A -> B.
  // ============================================================

  Future<RouteMatrixResult> getRouteMatrix({
    required List<Map<String, dynamic>> places,
    String mode = 'drive',
  }) async {
    _checkApiKey();

    if (places.isEmpty) {
      return const RouteMatrixResult(
        travelMinutes: [],
        distanceKm: [],
      );
    }

    if (places.length == 1) {
      return const RouteMatrixResult(
        travelMinutes: [
          [0],
        ],
        distanceKm: [
          [0],
        ],
      );
    }

    final List<Map<String, dynamic>> locations = [];

    for (final place in places) {
      final double latitude = _toDouble(
        place['latitude'],
      );

      final double longitude = _toDouble(
        place['longitude'],
      );

      _validateCoordinates(
        latitude: latitude,
        longitude: longitude,
      );

      // Geoapify Route Matrix body uses [longitude, latitude].
      locations.add({
        'location': [
          longitude,
          latitude,
        ],
      });
    }

    final String safeMode = _normalizeMode(
      mode,
    );

    final Uri uri = Uri.https(
      _host,
      '/v1/routematrix',
      {
        'apiKey': _apiKey,
      },
    );

    final Map<String, dynamic> body = {
      'mode': safeMode,
      'sources': locations,
      'targets': locations,
    };

    final http.Response response = await http
        .post(
      uri,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        'Geoapify Route Matrix failed: '
            '${response.statusCode} ${_shortBody(response.body)}',
      );
    }

    final dynamic decoded = jsonDecode(
      response.body,
    );

    if (decoded is! Map<String, dynamic>) {
      throw Exception(
        'Invalid Geoapify Route Matrix response.',
      );
    }

    final dynamic rawMatrix =
    decoded['sources_to_targets'];

    if (rawMatrix is! List) {
      throw Exception(
        'Geoapify Route Matrix data unavailable.',
      );
    }

    final List<List<int>> travelMinutes = [];
    final List<List<double>> distanceKm = [];

    for (
    int rowIndex = 0;
    rowIndex < rawMatrix.length;
    rowIndex++
    ) {
      final dynamic rawRow = rawMatrix[rowIndex];

      if (rawRow is! List) {
        travelMinutes.add(
          List<int>.filled(
            places.length,
            RouteMatrixResult.unreachableMinutes,
          ),
        );

        distanceKm.add(
          List<double>.filled(
            places.length,
            RouteMatrixResult.unreachableDistanceKm,
          ),
        );

        continue;
      }

      final List<int> timeRow = [];
      final List<double> distanceRow = [];

      for (
      int columnIndex = 0;
      columnIndex < places.length;
      columnIndex++
      ) {
        if (rowIndex == columnIndex) {
          timeRow.add(0);
          distanceRow.add(0);
          continue;
        }

        if (columnIndex >= rawRow.length) {
          timeRow.add(
            RouteMatrixResult.unreachableMinutes,
          );

          distanceRow.add(
            RouteMatrixResult.unreachableDistanceKm,
          );

          continue;
        }

        final dynamic rawCell = rawRow[columnIndex];

        if (rawCell is! Map) {
          timeRow.add(
            RouteMatrixResult.unreachableMinutes,
          );

          distanceRow.add(
            RouteMatrixResult.unreachableDistanceKm,
          );

          continue;
        }

        final Map<String, dynamic> cell =
        Map<String, dynamic>.from(
          rawCell,
        );

        final double seconds =
        _toDouble(cell['time']);

        final double meters =
        _toDouble(cell['distance']);

        if (seconds <= 0 && meters <= 0) {
          timeRow.add(
            RouteMatrixResult.unreachableMinutes,
          );

          distanceRow.add(
            RouteMatrixResult.unreachableDistanceKm,
          );

          continue;
        }

        timeRow.add(
          seconds <= 0
              ? RouteMatrixResult.unreachableMinutes
              : (seconds / 60).round(),
        );

        distanceRow.add(
          meters <= 0
              ? RouteMatrixResult.unreachableDistanceKm
              : meters / 1000,
        );
      }

      travelMinutes.add(timeRow);
      distanceKm.add(distanceRow);
    }

    if (travelMinutes.length != places.length ||
        distanceKm.length != places.length) {
      throw Exception(
        'Incomplete Route Matrix returned.',
      );
    }

    return RouteMatrixResult(
      travelMinutes: travelMinutes,
      distanceKm: distanceKm,
    );
  }

  // ============================================================
  // COMPARE TRANSPORT MODES
  //
  // One mode failing does not fail all options.
  // ============================================================

  Future<List<TransportRouteOption>>
  compareTransportModes({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    List<String> modes = const [
      'walk',
      'drive',
      'transit',
    ],
  }) async {
    final List<TransportRouteOption> options = [];

    for (final mode in modes) {
      try {
        final RouteResult route = await getRoute(
          fromLatitude: fromLatitude,
          fromLongitude: fromLongitude,
          toLatitude: toLatitude,
          toLongitude: toLongitude,
          mode: mode,
        );

        options.add(
          TransportRouteOption(
            mode: route.mode,
            distanceKm: route.distanceKm,
            travelMinutes: route.travelMinutes,
            geometry: route.geometry,
          ),
        );
      } catch (_) {
        // Ignore a single failed transport mode.
      }
    }

    options.sort(
          (a, b) => a.travelMinutes.compareTo(
        b.travelMinutes,
      ),
    );

    return options;
  }

  // ============================================================
  // SIMPLE SMART MODE SELECTION
  //
  // Does not replace your friend's transport module.
  // It is only a fallback/helper.
  // ============================================================

  Future<TransportRouteOption?>
  chooseBestTransportMode({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    String travelStyle = '',
    bool preferLowCost = false,
  }) async {
    final List<TransportRouteOption> options =
    await compareTransportModes(
      fromLatitude: fromLatitude,
      fromLongitude: fromLongitude,
      toLatitude: toLatitude,
      toLongitude: toLongitude,
    );

    if (options.isEmpty) {
      return null;
    }

    TransportRouteOption? walking;
    TransportRouteOption? driving;
    TransportRouteOption? transit;

    for (final option in options) {
      switch (option.mode) {
        case 'walk':
          walking = option;
          break;

        case 'drive':
          driving = option;
          break;

        case 'transit':
        case 'approximated_transit':
          transit = option;
          break;
      }
    }

    // Very short journey -> walk.
    if (walking != null &&
        walking.distanceKm <= 1.2 &&
        walking.travelMinutes <= 20) {
      return walking;
    }

    final String style =
    travelStyle.trim().toLowerCase();

    // Family -> prefer driving when available.
    if (style == 'family' &&
        driving != null) {
      return driving;
    }

    // Low-cost preference -> transit when available.
    if (preferLowCost &&
        transit != null) {
      return transit;
    }

    // Otherwise fastest successful option.
    return options.first;
  }

  // ============================================================
  // INTEREST -> GEOAPIFY CATEGORY
  // ============================================================

  List<String> _categoriesForInterests(
      List<String> interests,
      ) {
    final Set<String> categories = {};

    for (final raw in interests) {
      final String interest =
      raw.trim().toLowerCase();

      switch (interest) {
        case 'culture':
          categories.addAll([
            'entertainment.museum',
            'tourism.sights',
            'religion',
          ]);
          break;

        case 'food':
          categories.addAll([
            'catering.restaurant',
            'catering.cafe',
            'catering.fast_food',
            'catering.food_court',
          ]);
          break;

        case 'nature':
          categories.addAll([
            'natural',
            'leisure.park',
            'tourism.attraction',
          ]);
          break;

        case 'heritage':
          categories.addAll([
            'tourism.sights',
            'tourism.attraction',
            'religion',
          ]);
          break;

        case 'adventure':
          categories.addAll([
            'leisure',
            'sport',
            'tourism.attraction',
          ]);
          break;

        case 'shopping':
          categories.addAll([
            'commercial.shopping_mall',
            'commercial.marketplace',
          ]);
          break;

        default:
          break;
      }
    }

    // Generic fallback.
    if (categories.isEmpty) {
      categories.add(
        'tourism',
      );
    }

    return categories.toList();
  }

  // ============================================================
  // CATEGORY -> PLACE TYPE
  // ============================================================

  String _derivePlaceType(
      List<String> categories,
      ) {
    final String text =
    categories.join(' ').toLowerCase();

    if (_containsAny(
      text,
      [
        'restaurant',
        'cafe',
        'fast_food',
        'food_court',
        'catering',
      ],
    )) {
      return 'food';
    }

    if (text.contains('museum')) {
      return 'museum';
    }

    if (_containsAny(
      text,
      [
        'shopping_mall',
        'marketplace',
        'commercial',
      ],
    )) {
      return 'shopping';
    }

    if (_containsAny(
      text,
      [
        'park',
        'natural',
        'viewpoint',
      ],
    )) {
      return 'nature';
    }

    if (_containsAny(
      text,
      [
        'fort',
        'memorial',
        'sights',
        'historic',
        'religion',
      ],
    )) {
      return 'heritage';
    }

    if (_containsAny(
      text,
      [
        'sport',
        'leisure',
        'adventure',
      ],
    )) {
      return 'adventure';
    }

    return 'attraction';
  }

  // ============================================================
  // DEFAULT VISIT DURATION
  //
  // Geoapify POIs do not reliably provide visit duration.
  // These are planning fallbacks.
  // ============================================================

  int _defaultVisitMinutes(
      List<String> categories,
      ) {
    final String text =
    categories.join(' ').toLowerCase();

    if (_containsAny(
      text,
      [
        'restaurant',
        'cafe',
        'fast_food',
        'food_court',
        'catering',
      ],
    )) {
      return 60;
    }

    if (text.contains('museum')) {
      return 90;
    }

    if (text.contains('shopping_mall')) {
      return 120;
    }

    if (_containsAny(
      text,
      [
        'park',
        'natural',
        'viewpoint',
      ],
    )) {
      return 120;
    }

    return 90;
  }

  // ============================================================
  // ROUTE LEGS
  // ============================================================

  List<RouteLegResult> _parseRouteLegs(
      dynamic raw,
      ) {
    if (raw is! List) {
      return [];
    }

    final List<RouteLegResult> results = [];

    for (final dynamic item in raw) {
      if (item is! Map) {
        continue;
      }

      final Map<String, dynamic> leg =
      Map<String, dynamic>.from(
        item,
      );

      final double timeSeconds =
      _toDouble(leg['time']);

      results.add(
        RouteLegResult(
          distanceKm:
          _toDouble(leg['distance']) / 1000,
          travelMinutes: timeSeconds <= 0
              ? 0
              : (timeSeconds / 60).round(),
        ),
      );
    }

    return results;
  }

  // ============================================================
  // VALIDATE COORDINATES
  // ============================================================

  void _validateCoordinates({
    required double latitude,
    required double longitude,
  }) {
    if (!_isValidCoordinate(
      latitude,
      longitude,
    )) {
      throw Exception(
        'Invalid route coordinates.',
      );
    }
  }

  bool _isValidCoordinate(
      double latitude,
      double longitude,
      ) {
    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return false;
    }

    if (latitude == 0 &&
        longitude == 0) {
      return false;
    }

    return true;
  }

  // ============================================================
  // MODE
  // ============================================================

  String _normalizeMode(
      String value,
      ) {
    final String mode =
    value.trim().toLowerCase();

    const Set<String> allowed = {
      'walk',
      'hike',
      'scooter',
      'motorcycle',
      'drive',
      'bicycle',
      'mountain_bike',
      'road_bike',
      'bus',
      'transit',
      'approximated_transit',
    };

    if (allowed.contains(mode)) {
      return mode;
    }

    return 'drive';
  }

  // ============================================================
  // HELPERS
  // ============================================================

  double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  List<String> _toStringList(
      dynamic value,
      ) {
    if (value is! List) {
      return [];
    }

    return value
        .map(
          (e) => e.toString(),
    )
        .where(
          (e) => e.trim().isNotEmpty,
    )
        .toList();
  }

  String? _firstNonEmpty(
      List<dynamic> values,
      ) {
    for (final value in values) {
      final String text =
          value?.toString().trim() ?? '';

      if (text.isNotEmpty) {
        return text;
      }
    }

    return null;
  }

  bool _containsAny(
      String text,
      List<String> values,
      ) {
    for (final value in values) {
      if (text.contains(value)) {
        return true;
      }
    }

    return false;
  }

  String _shortBody(
      String body,
      ) {
    final String trimmed = body.trim();

    if (trimmed.length <= 250) {
      return trimmed;
    }

    return '${trimmed.substring(0, 250)}...';
  }
}

// ============================================================
// ROUTE RESULT
// ============================================================

class RouteResult {
  final double distanceKm;

  final int travelMinutes;

  final dynamic geometry;

  final String mode;

  final String routingSource;

  final List<RouteLegResult> legs;

  const RouteResult({
    required this.distanceKm,
    required this.travelMinutes,
    required this.geometry,
    required this.mode,
    required this.routingSource,
    required this.legs,
  });
}

// ============================================================
// ROUTE LEG
// ============================================================

class RouteLegResult {
  final double distanceKm;

  final int travelMinutes;

  const RouteLegResult({
    required this.distanceKm,
    required this.travelMinutes,
  });
}

// ============================================================
// ROUTE MATRIX RESULT
// ============================================================

class RouteMatrixResult {
  static const int unreachableMinutes =
  999999;

  static const double unreachableDistanceKm =
  999999;

  final List<List<int>> travelMinutes;

  final List<List<double>> distanceKm;

  const RouteMatrixResult({
    required this.travelMinutes,
    required this.distanceKm,
  });

  int timeBetween(
      int from,
      int to,
      ) {
    if (from < 0 ||
        to < 0 ||
        from >= travelMinutes.length ||
        to >= travelMinutes[from].length) {
      return unreachableMinutes;
    }

    return travelMinutes[from][to];
  }

  double distanceBetween(
      int from,
      int to,
      ) {
    if (from < 0 ||
        to < 0 ||
        from >= distanceKm.length ||
        to >= distanceKm[from].length) {
      return unreachableDistanceKm;
    }

    return distanceKm[from][to];
  }

  bool isReachable(
      int from,
      int to,
      ) {
    return timeBetween(
      from,
      to,
    ) <
        unreachableMinutes;
  }
}

// ============================================================
// TRANSPORT OPTION
// ============================================================

class TransportRouteOption {
  final String mode;

  final double distanceKm;

  final int travelMinutes;

  final dynamic geometry;

  const TransportRouteOption({
    required this.mode,
    required this.distanceKm,
    required this.travelMinutes,
    required this.geometry,
  });

  @override
  String toString() {
    return 'TransportRouteOption('
        'mode: $mode, '
        'distance: ${distanceKm.toStringAsFixed(2)} km, '
        'time: $travelMinutes min'
        ')';
  }
}
