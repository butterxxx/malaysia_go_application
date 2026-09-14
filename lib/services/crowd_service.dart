import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class CrowdService {
  CrowdService({
    SupabaseClient? client,
  }) : supabase =
      client ??
          Supabase.instance.client;

  final SupabaseClient supabase;

  String get _apiKey =>
      dotenv.env['BESTTIME_API_KEY']
          ?.trim() ??
          '';

  bool get hasApiKey =>
      _apiKey.isNotEmpty;

  static const String _host =
      'besttime.app';

  static const Duration _timeout =
  Duration(
    seconds: 12,
  );

  // ============================================================
  // BESTTIME VENUE RESOLUTION
  //
  // If places.besttime_venue_id is empty, the app asks a Supabase
  // Edge Function to resolve the nearest/matching BestTime venue
  // using place name + latitude + longitude.
  //
  // The PRIVATE BestTime key stays on the server.
  // ============================================================

  Future<String?> resolveVenueId({
    required String placeId,
    required String placeName,
    required double latitude,
    required double longitude,
    String? city,
    String? address,
  }) async {
    if (latitude == 0 ||
        longitude == 0) {
      return null;
    }

    try {
      final response =
      await supabase.functions.invoke(
        'resolve-besttime-venue',
        body: {
          'place_id': placeId,
          'name': placeName,
          'latitude': latitude,
          'longitude': longitude,
          'city': city,
          'address': address,
        },
      );

      final dynamic raw =
          response.data;

      if (raw is! Map) {
        return null;
      }

      final map =
      Map<String, dynamic>.from(
        raw,
      );

      final venueId =
          map['venue_id']
              ?.toString()
              .trim() ??
              '';

      return venueId.isEmpty
          ? null
          : venueId;
    } catch (e) {
      _debugPrintCrowd(
        'Venue resolution exception: $e',
      );

      return null;
    }
  }

  Future<CrowdResult?>
  getCurrentCrowdForPlace({
    required String placeId,
    required String placeName,
    required String? venueId,
    required double latitude,
    required double longitude,
    String? city,
    String? address,
  }) async {
    String? resolvedVenueId =
    venueId?.trim();

    if (resolvedVenueId == null ||
        resolvedVenueId.isEmpty) {
      resolvedVenueId =
      await resolveVenueId(
        placeId: placeId,
        placeName: placeName,
        latitude: latitude,
        longitude: longitude,
        city: city,
        address: address,
      );
    }

    if (resolvedVenueId == null ||
        resolvedVenueId.isEmpty) {
      return null;
    }

    return getCurrentCrowd(
      venueId: resolvedVenueId,
    );
  }

  Future<CrowdResult?> getCrowdForecast({
    required String? venueId,
    required DateTime dateTime,
  }) async {
    if (_apiKey.isEmpty) {
      _debugPrintCrowd(
        'BESTTIME_API_KEY is missing from .env.',
      );
      return null;
    }

    if (venueId == null ||
        venueId.trim().isEmpty) {
      return null;
    }

    final int dayInt =
        dateTime.weekday - 1;

    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts/hour',
      {
        'api_key_public':
        _apiKey,
        'venue_id':
        venueId.trim(),
        'day_int':
        dayInt.toString(),
        'hour':
        dateTime.hour
            .toString(),
      },
    );

    try {
      final response = await http
          .get(
        uri,
        headers: {
          'Accept':
          'application/json',
        },
      )
          .timeout(_timeout);

      if (response.statusCode !=
          200) {
        _debugPrintCrowd(
          'BestTime forecast failed: '
              '${response.statusCode} '
              '${_shortBody(response.body)}',
        );
        return null;
      }

      final decoded =
      jsonDecode(
        response.body,
      );

      if (decoded
      is! Map<String, dynamic>) {
        return null;
      }

      return _parseHourResponse(
        decoded,
        requestedDateTime:
        dateTime,
      );
    } catch (e) {
      _debugPrintCrowd(
        'BestTime forecast exception: $e',
      );
      return null;
    }
  }

  Future<CrowdResult?>
  getCurrentCrowd({
    required String? venueId,
  }) async {
    if (_apiKey.isEmpty ||
        venueId == null ||
        venueId.trim().isEmpty) {
      return null;
    }

    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts/now',
      {
        'api_key_public':
        _apiKey,
        'venue_id':
        venueId.trim(),
      },
    );

    try {
      final response = await http
          .get(
        uri,
        headers: {
          'Accept':
          'application/json',
        },
      )
          .timeout(_timeout);

      if (response.statusCode !=
          200) {
        _debugPrintCrowd(
          'BestTime current crowd failed: '
              '${response.statusCode} '
              '${_shortBody(response.body)}',
        );
        return null;
      }

      final decoded =
      jsonDecode(
        response.body,
      );

      if (decoded
      is! Map<String, dynamic>) {
        return null;
      }

      return _parseHourResponse(
        decoded,
        requestedDateTime:
        DateTime.now(),
      );
    } catch (e) {
      _debugPrintCrowd(
        'BestTime current crowd exception: $e',
      );
      return null;
    }
  }

  CrowdResult? _parseHourResponse(
      Map<String, dynamic> json, {
        required DateTime
        requestedDateTime,
      }) {
    final rawAnalysis =
    json['analysis'];

    if (rawAnalysis is! Map) {
      return null;
    }

    final analysis =
    Map<String, dynamic>.from(
      rawAnalysis,
    );

    final rawHour =
    analysis['hour_analysis'];

    if (rawHour is! Map) {
      return null;
    }

    final hourAnalysis =
    Map<String, dynamic>.from(
      rawHour,
    );

    final intensityText =
        hourAnalysis['intensity_txt']
            ?.toString()
            .trim() ??
            '';

    final rawIntensity =
    _toNullableDouble(
      hourAnalysis['intensity_nr'],
    );

    final returnedHour =
    _toInt(
      hourAnalysis['hour'],
      fallback:
      requestedDateTime.hour,
    );

    final score =
    _normalizeCrowdScore(
      rawIntensity:
      rawIntensity,
      intensityText:
      intensityText,
    );

    return CrowdResult(
      crowdScore: score,
      crowdLevel:
      _crowdLevel(
        score,
        intensityText,
      ),
      intensityText:
      intensityText,
      hour:
      returnedHour,
      dayOfWeek:
      requestedDateTime.weekday,
      source: 'besttime',
      fetchedAt:
      DateTime.now(),
    );
  }

  double _normalizeCrowdScore({
    required double? rawIntensity,
    required String intensityText,
  }) {
    final value =
    intensityText
        .toLowerCase()
        .trim();

    if (value.isNotEmpty) {
      if (value.contains(
        'very busy',
      )) {
        return 90;
      }

      if (value.contains('busy')) {
        return 75;
      }

      if (value.contains(
        'above average',
      )) {
        return 65;
      }

      if (value.contains(
        'average',
      )) {
        return 50;
      }

      if (value.contains(
        'below average',
      )) {
        return 35;
      }

      if (value.contains('quiet') ||
          value.contains(
            'not busy',
          )) {
        return 20;
      }
    }

    if (rawIntensity != null) {
      final value =
      rawIntensity
          .clamp(0, 100)
          .toDouble();

      if (value <= 5) {
        switch (value.round()) {
          case 0:
            return 10;
          case 1:
            return 25;
          case 2:
            return 40;
          case 3:
            return 55;
          case 4:
            return 75;
          case 5:
            return 90;
        }
      }

      return value;
    }

    return 50;
  }

  String _crowdLevel(
      double score,
      String intensityText,
      ) {
    final text =
    intensityText
        .toLowerCase();

    if (text.contains(
      'very busy',
    ) ||
        text.contains('busy')) {
      return 'High';
    }

    if (text.contains('quiet') ||
        text.contains(
          'not busy',
        )) {
      return 'Low';
    }

    if (score <= 30) {
      return 'Low';
    }

    if (score <= 60) {
      return 'Moderate';
    }

    return 'High';
  }

  double getPlannerCrowdScore(
      CrowdResult? result,
      ) {
    if (result == null) {
      return 50;
    }

    return 100 -
        result.crowdScore;
  }

  double? _toNullableDouble(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    );
  }

  int _toInt(
      dynamic value, {
        int fallback = 0,
      }) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        fallback;
  }

  String _shortBody(
      String body,
      ) {
    final trimmed =
    body.trim();

    if (trimmed.length <= 250) {
      return trimmed;
    }

    return '${trimmed.substring(0, 250)}...';
  }

  void _debugPrintCrowd(
      String message,
      ) {
    assert(() {
      // ignore: avoid_print
      print(
        '[CrowdService] $message',
      );
      return true;
    }());
  }
}

class CrowdResult {
  final double crowdScore;
  final String crowdLevel;
  final String intensityText;
  final int hour;
  final int dayOfWeek;
  final String source;
  final DateTime fetchedAt;

  const CrowdResult({
    required this.crowdScore,
    required this.crowdLevel,
    required this.intensityText,
    required this.hour,
    required this.dayOfWeek,
    required this.source,
    required this.fetchedAt,
  });

  Map<String, dynamic>
  toDatabaseMap({
    required String placeId,
  }) {
    return {
      'place_id': placeId,
      'day_of_week':
      dayOfWeek,
      'hour_of_day':
      hour,
      'crowd_score':
      crowdScore,
      'crowd_level':
      crowdLevel,
      'source': source,
      'is_live': false,
      'fetched_at':
      fetchedAt
          .toUtc()
          .toIso8601String(),
    };
  }
}
