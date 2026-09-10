import 'dart:convert';
import 'dart:io';

import '../utils/transport_api_config.dart';

class RoadRouteModel {
  final double distanceKm;
  final double durationMinutes;

  const RoadRouteModel({
    required this.distanceKm,
    required this.durationMinutes,
  });
}

class TransportRoutingService {
  static const String _endpoint =
      'https://api.geoapify.com/v1/routing';

  Future<RoadRouteModel> getWalkingRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return _getRoute(
      mode: 'walk',
      type: 'short',
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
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
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );
  }

  Future<RoadRouteModel> _getRoute({
    required String mode,
    required String type,
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final String apiKey =
        TransportApiConfig.geoapifyApiKey;

    if (apiKey.isEmpty ||
        apiKey == 'YOUR_GEOAPIFY_API_KEY') {
      throw Exception(
        'Geoapify API key is not configured.',
      );
    }

    final Uri uri = Uri.parse(
      _endpoint,
    ).replace(
      queryParameters: {
        'waypoints':
        '$originLatitude,$originLongitude'
            '|'
            '$destinationLatitude,$destinationLongitude',
        'mode': mode,
        'type': type,
        'format': 'json',
        'units': 'metric',
        'lang': 'en',
        'apiKey': apiKey,
      },
    );

    final Map<String, dynamic> json =
    await _getJson(
      uri,
    );

    final dynamic results =
    json['results'];

    if (results is! List ||
        results.isEmpty) {
      throw Exception(
        'No route was returned.',
      );
    }

    final Map<String, dynamic> route =
    Map<String, dynamic>.from(
      results.first as Map,
    );

    final double distanceMeters =
    _toDouble(
      route['distance'],
    );

    final double durationSeconds =
    _toDouble(
      route['time'],
    );

    if (distanceMeters <= 0 ||
        durationSeconds <= 0) {
      throw Exception(
        'Invalid route data.',
      );
    }

    return RoadRouteModel(
      distanceKm:
      distanceMeters / 1000.0,
      durationMinutes:
      durationSeconds / 60.0,
    );
  }

  Future<Map<String, dynamic>> _getJson(
      Uri uri,
      ) async {
    final HttpClient client =
    HttpClient();

    try {
      final HttpClientRequest request =
      await client
          .getUrl(
        uri,
      )
          .timeout(
        const Duration(
          seconds: 20,
        ),
      );

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json',
      );

      final HttpClientResponse response =
      await request
          .close()
          .timeout(
        const Duration(
          seconds: 25,
        ),
      );

      final String body =
      await utf8.decoder
          .bind(
        response,
      )
          .join();

      if (response.statusCode != 200) {
        throw Exception(
          'Routing request failed '
              '(${response.statusCode}).',
        );
      }

      final dynamic decoded =
      jsonDecode(
        body,
      );

      if (decoded
      is! Map<String, dynamic>) {
        throw Exception(
          'Invalid routing response.',
        );
      }

      return decoded;
    } finally {
      client.close(
        force: true,
      );
    }
  }

  static double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0.0;
  }
}