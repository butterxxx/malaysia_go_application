import 'dart:convert';
import 'dart:io';

import '../utils/transport_api_config.dart';

class RoadRoutePoint {
  final double latitude;
  final double longitude;

  const RoadRoutePoint({required this.latitude, required this.longitude});
}

class RoadRouteModel {
  final double distanceKm;
  final double durationMinutes;
  final List<RoadRoutePoint> points;

  const RoadRouteModel({
    required this.distanceKm,
    required this.durationMinutes,
    required this.points,
  });
}

class TransportRoutingService {
  static const String _endpoint = 'https://api.geoapify.com/v1/routing';

  static const int _maxWaypointsPerRequest = 8;

  Future<RoadRouteModel> getWalkingRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return _getRoute(
      mode: 'walk',
      type: 'short',
      waypoints: [
        RoadRoutePoint(latitude: originLatitude, longitude: originLongitude),
        RoadRoutePoint(
          latitude: destinationLatitude,
          longitude: destinationLongitude,
        ),
      ],
    );
  }

  Future<RoadRouteModel> getCyclingRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return _getRoute(
      mode: 'bicycle',
      type: 'short',
      waypoints: [
        RoadRoutePoint(latitude: originLatitude, longitude: originLongitude),
        RoadRoutePoint(
          latitude: destinationLatitude,
          longitude: destinationLongitude,
        ),
      ],
    );
  }

  Future<RoadRouteModel> getDrivingRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return _getRoute(
      mode: 'drive',
      type: 'short',
      waypoints: [
        RoadRoutePoint(latitude: originLatitude, longitude: originLongitude),
        RoadRoutePoint(
          latitude: destinationLatitude,
          longitude: destinationLongitude,
        ),
      ],
    );
  }

  Future<RoadRouteModel> getDrivingRouteThroughPoints({
    required List<RoadRoutePoint> waypoints,
  }) async {
    if (waypoints.length < 2) {
      throw Exception('At least two waypoints are required.');
    }

    if (waypoints.length <= _maxWaypointsPerRequest) {
      return _getRoute(mode: 'drive', type: 'short', waypoints: waypoints);
    }

    final List<RoadRoutePoint> combinedPoints = [];

    double totalDistanceKm = 0;
    double totalDurationMinutes = 0;

    int startIndex = 0;

    while (startIndex < waypoints.length - 1) {
      int endIndex = startIndex + _maxWaypointsPerRequest - 1;

      if (endIndex >= waypoints.length) {
        endIndex = waypoints.length - 1;
      }

      final List<RoadRoutePoint> chunk = waypoints.sublist(
        startIndex,
        endIndex + 1,
      );

      final RoadRouteModel route = await _getRoute(
        mode: 'drive',
        type: 'short',
        waypoints: chunk,
      );

      totalDistanceKm += route.distanceKm;

      totalDurationMinutes += route.durationMinutes;

      for (final RoadRoutePoint point in route.points) {
        if (combinedPoints.isEmpty || !_samePoint(combinedPoints.last, point)) {
          combinedPoints.add(point);
        }
      }

      if (endIndex == waypoints.length - 1) {
        break;
      }

      startIndex = endIndex;
    }

    if (combinedPoints.length < 2) {
      throw Exception('No driving geometry was returned.');
    }

    return RoadRouteModel(
      distanceKm: totalDistanceKm,
      durationMinutes: totalDurationMinutes,
      points: combinedPoints,
    );
  }

  Future<RoadRouteModel> _getRoute({
    required String mode,
    required String type,
    required List<RoadRoutePoint> waypoints,
  }) async {
    final String apiKey = TransportApiConfig.geoapifyApiKey;

    if (apiKey.isEmpty || apiKey == 'YOUR_GEOAPIFY_API_KEY') {
      throw Exception('Geoapify API key is not configured.');
    }

    if (waypoints.length < 2) {
      throw Exception('At least two waypoints are required.');
    }

    final String waypointText = waypoints
        .map((point) => '${point.latitude},${point.longitude}')
        .join('|');

    final Uri uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'waypoints': waypointText,
        'mode': mode,
        'type': type,
        'format': 'geojson',
        'units': 'metric',
        'lang': 'en',
        'apiKey': apiKey,
      },
    );

    final Map<String, dynamic> json = await _getJson(uri);

    final dynamic features = json['features'];

    if (features is! List || features.isEmpty) {
      throw Exception('No route was returned.');
    }

    final Map<String, dynamic> feature = Map<String, dynamic>.from(
      features.first as Map,
    );

    final Map<String, dynamic> properties = feature['properties'] is Map
        ? Map<String, dynamic>.from(feature['properties'] as Map)
        : <String, dynamic>{};

    final double distanceMeters = _toDouble(properties['distance']);

    final double durationSeconds = _toDouble(properties['time']);

    final List<RoadRoutePoint> points = _extractGeometry(feature['geometry']);

    if (points.length < 2) {
      throw Exception('Route geometry was not returned.');
    }

    return RoadRouteModel(
      distanceKm: distanceMeters > 0 ? distanceMeters / 1000.0 : 0,
      durationMinutes: durationSeconds > 0 ? durationSeconds / 60.0 : 0,
      points: points,
    );
  }

  List<RoadRoutePoint> _extractGeometry(dynamic geometryData) {
    if (geometryData is! Map) {
      return [];
    }

    final Map<String, dynamic> geometry = Map<String, dynamic>.from(
      geometryData,
    );

    final String type = geometry['type']?.toString().trim() ?? '';

    final dynamic coordinates = geometry['coordinates'];

    if (coordinates is! List) {
      return [];
    }

    if (type == 'LineString') {
      return _parseLineString(coordinates);
    }

    if (type == 'MultiLineString') {
      final List<RoadRoutePoint> result = [];

      for (final dynamic line in coordinates) {
        if (line is! List) {
          continue;
        }

        final List<RoadRoutePoint> linePoints = _parseLineString(line);

        for (final RoadRoutePoint point in linePoints) {
          if (result.isEmpty || !_samePoint(result.last, point)) {
            result.add(point);
          }
        }
      }

      return result;
    }

    return [];
  }

  List<RoadRoutePoint> _parseLineString(List<dynamic> coordinates) {
    final List<RoadRoutePoint> result = [];

    for (final dynamic coordinate in coordinates) {
      if (coordinate is! List || coordinate.length < 2) {
        continue;
      }

      final double longitude = _toDouble(coordinate[0]);

      final double latitude = _toDouble(coordinate[1]);

      if (latitude == 0 || longitude == 0) {
        continue;
      }

      final RoadRoutePoint point = RoadRoutePoint(
        latitude: latitude,
        longitude: longitude,
      );

      if (result.isEmpty || !_samePoint(result.last, point)) {
        result.add(point);
      }
    }

    return result;
  }

  bool _samePoint(RoadRoutePoint first, RoadRoutePoint second) {
    const double tolerance = 0.0000001;

    return (first.latitude - second.latitude).abs() < tolerance &&
        (first.longitude - second.longitude).abs() < tolerance;
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final HttpClient client = HttpClient();

    try {
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 20));

      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 25),
      );

      final String body = await utf8.decoder.bind(response).join();

      if (response.statusCode != 200) {
        throw Exception(
          'Routing request failed '
          '(${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid routing response.');
      }

      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }
}
