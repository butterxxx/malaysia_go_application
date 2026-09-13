import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class CrowdService {
  // ============================================================
  // API KEY
  //
  // Loaded from project-root .env:
  //
  // BESTTIME_API_KEY=your_public_key_here
  //
  // main.dart must call:
  //
  // await dotenv.load(fileName: '.env');
  //
  // before runApp().
  // ============================================================

  String get _apiKey =>
      dotenv.env['BESTTIME_API_KEY']?.trim() ?? '';

  bool get hasApiKey => _apiKey.isNotEmpty;

  // ============================================================
  // HOST
  // ============================================================

  static const String _host = 'besttime.app';

  // ============================================================
  // TIMEOUT
  // ============================================================

  static const Duration _timeout = Duration(
    seconds: 12,
  );

  // ============================================================
  // GET CROWD FORECAST FOR A SPECIFIC DATE + TIME
  //
  // IMPORTANT:
  // BestTime forecast data is weekly-pattern based.
  //
  // We use the actual itinerary date only to determine the
  // correct weekday + requested hour.
  //
  // If API key is missing, venue id is missing, or BestTime
  // fails, this returns null instead of breaking the itinerary.
  // ============================================================

  Future<CrowdResult?> getCrowdForecast({
    required String? venueId,
    required DateTime dateTime,
  }) async {
    if (_apiKey.isEmpty) {
      _debugPrintCrowd(
        'BESTTIME_API_KEY is missing from .env. '
            'Crowd forecast will be skipped.',
      );

      return null;
    }

    if (venueId == null ||
        venueId.trim().isEmpty) {
      return null;
    }

    final int dayInt = _bestTimeDayIndex(
      dateTime,
    );

    final int hour = dateTime.hour;

    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts/hour',
      {
        'api_key_public': _apiKey,
        'venue_id': venueId.trim(),
        'day_int': dayInt.toString(),
        'hour': hour.toString(),
      },
    );

    try {
      final http.Response response = await http
          .get(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        _debugPrintCrowd(
          'BestTime forecast failed: '
              '${response.statusCode} '
              '${_shortBody(response.body)}',
        );

        return null;
      }

      final dynamic decoded = jsonDecode(
        response.body,
      );

      if (decoded is! Map<String, dynamic>) {
        _debugPrintCrowd(
          'BestTime forecast returned an invalid response.',
        );

        return null;
      }

      return _parseHourResponse(
        decoded,
        requestedDateTime: dateTime,
      );
    } catch (e) {
      _debugPrintCrowd(
        'BestTime forecast exception: $e',
      );

      return null;
    }
  }

  // ============================================================
  // GET CURRENT CROWD
  //
  // Optional helper for a live/current crowd view.
  //
  // This must never break the itinerary flow.
  // ============================================================

  Future<CrowdResult?> getCurrentCrowd({
    required String? venueId,
  }) async {
    if (_apiKey.isEmpty) {
      return null;
    }

    if (venueId == null ||
        venueId.trim().isEmpty) {
      return null;
    }

    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts/now',
      {
        'api_key_public': _apiKey,
        'venue_id': venueId.trim(),
      },
    );

    try {
      final http.Response response = await http
          .get(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        _debugPrintCrowd(
          'BestTime current crowd failed: '
              '${response.statusCode} '
              '${_shortBody(response.body)}',
        );

        return null;
      }

      final dynamic decoded = jsonDecode(
        response.body,
      );

      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return _parseHourResponse(
        decoded,
        requestedDateTime: DateTime.now(),
      );
    } catch (e) {
      _debugPrintCrowd(
        'BestTime current crowd exception: $e',
      );

      return null;
    }
  }

  // ============================================================
  // PARSE BESTTIME HOUR RESPONSE
  //
  // NOTE:
  // BestTime's "intensity_nr" is not guaranteed to be a
  // literal 0-100 foot-traffic percentage.
  //
  // Therefore we:
  // 1. Prefer textual intensity when available.
  // 2. Only use numeric intensity as a relative indicator.
  //
  // This avoids falsely presenting intensity_nr as an exact
  // percentage of visitors.
  // ============================================================

  CrowdResult? _parseHourResponse(
      Map<String, dynamic> json, {
        required DateTime requestedDateTime,
      }) {
    final dynamic rawAnalysis = json['analysis'];

    if (rawAnalysis is! Map) {
      return null;
    }

    final Map<String, dynamic> analysis =
    Map<String, dynamic>.from(
      rawAnalysis,
    );

    final dynamic rawHourAnalysis =
    analysis['hour_analysis'];

    if (rawHourAnalysis is! Map) {
      return null;
    }

    final Map<String, dynamic> hourAnalysis =
    Map<String, dynamic>.from(
      rawHourAnalysis,
    );

    final String intensityText =
        hourAnalysis['intensity_txt']
            ?.toString()
            .trim() ??
            '';

    final double? rawIntensity =
    _toNullableDouble(
      hourAnalysis['intensity_nr'],
    );

    final int returnedHour = _toInt(
      hourAnalysis['hour'],
      fallback: requestedDateTime.hour,
    );

    final double score = _normalizeCrowdScore(
      rawIntensity: rawIntensity,
      intensityText: intensityText,
    );

    return CrowdResult(
      crowdScore: score,
      crowdLevel: _crowdLevel(
        score,
        intensityText,
      ),
      intensityText: intensityText,
      hour: returnedHour,
      dayOfWeek: requestedDateTime.weekday,
      source: 'besttime',
      fetchedAt: DateTime.now(),
    );
  }

  // ============================================================
  // BESTTIME DAY INDEX
  //
  // Dart:
  // Monday = 1 ... Sunday = 7
  //
  // BestTime:
  // Monday = 0 ... Sunday = 6
  // ============================================================

  int _bestTimeDayIndex(
      DateTime date,
      ) {
    return date.weekday - 1;
  }

  // ============================================================
  // NORMALIZE CROWD SCORE
  //
  // Planner stores a 0-100 score.
  //
  // We prefer text mapping because intensity_nr is not treated
  // as an exact crowd percentage.
  // ============================================================

  double _normalizeCrowdScore({
    required double? rawIntensity,
    required String intensityText,
  }) {
    final String value =
    intensityText.toLowerCase().trim();

    // Text-based mapping first.
    if (value.isNotEmpty) {
      if (value.contains('very busy')) {
        return 90;
      }

      if (value.contains('busy')) {
        return 75;
      }

      if (value.contains('above average')) {
        return 65;
      }

      if (value.contains('average')) {
        return 50;
      }

      if (value.contains('below average')) {
        return 35;
      }

      if (value.contains('quiet') ||
          value.contains('not busy')) {
        return 20;
      }
    }

    // Numeric fallback only.
    if (rawIntensity != null) {
      final double value =
      rawIntensity.clamp(0, 100).toDouble();

      // If the API returns a small ordinal-like intensity
      // such as 0-5, map it into a broader relative scale.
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

    // Unknown crowd = neutral.
    return 50;
  }

  // ============================================================
  // CROWD LEVEL
  // ============================================================

  String _crowdLevel(
      double score,
      String intensityText,
      ) {
    final String text =
    intensityText.toLowerCase();

    if (text.contains('very busy')) {
      return 'High';
    }

    if (text.contains('busy')) {
      return 'High';
    }

    if (text.contains('quiet') ||
        text.contains('not busy')) {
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

  // ============================================================
  // PLANNER CROWD SCORE
  //
  // Higher = better for itinerary planning.
  //
  // Low crowd:
  // 100 - 20 = 80
  //
  // High crowd:
  // 100 - 90 = 10
  // ============================================================

  double getPlannerCrowdScore(
      CrowdResult? result,
      ) {
    if (result == null) {
      // Unknown should remain neutral.
      return 50;
    }

    return 100 - result.crowdScore;
  }

  // ============================================================
  // HELPERS
  // ============================================================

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
    final String trimmed = body.trim();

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

// ============================================================
// CROWD RESULT MODEL
// ============================================================

class CrowdResult {
  final double crowdScore;

  final String crowdLevel;

  final String intensityText;

  final int hour;

  /// Dart weekday:
  /// Monday = 1
  /// Sunday = 7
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

  // ============================================================
  // CONVERT TO SUPABASE ROW
  //
  // Matches place_crowd_forecasts.
  // ============================================================

  Map<String, dynamic> toDatabaseMap({
    required String placeId,
  }) {
    return {
      'place_id': placeId,

      // Your DB weekday uses 1-7.
      'day_of_week': dayOfWeek,

      'hour_of_day': hour,

      'crowd_score': crowdScore,

      'crowd_level': crowdLevel,

      'source': source,

      'is_live': false,

      'fetched_at': fetchedAt
          .toUtc()
          .toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'CrowdResult('
        'score: $crowdScore, '
        'level: $crowdLevel, '
        'text: $intensityText, '
        'hour: $hour'
        ')';
  }
}
