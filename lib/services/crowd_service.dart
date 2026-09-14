import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class CrowdService {
  static const String _host = 'besttime.app';

  static const Duration _timeout = Duration(
    seconds: 20,
  );

  String get _publicApiKey =>
      dotenv.env['BESTTIME_API_KEY']?.trim() ?? '';

  String get _privateApiKey =>
      dotenv.env['BESTTIME_PRIVATE_API_KEY']?.trim() ?? '';

  bool get hasPublicApiKey =>
      _publicApiKey.isNotEmpty;

  bool get hasPrivateApiKey =>
      _privateApiKey.isNotEmpty;

  // ============================================================
  // FULL DAY CROWD
  //
  // Used by OngoingTripDetailPage.
  //
  // Existing venue:
  //   public key -> /forecasts/day/raw
  //
  // No venue ID:
  //   private key -> create/find forecast
  //   then public key -> /forecasts/day/raw
  //
  // No Supabase / Edge Function.
  // ============================================================

  Future<CrowdDayResult?> getDayCrowdForPlace({
    required String placeName,
    required String? venueId,
    required String? address,
    required String? city,
    DateTime? date,
  }) async {
    final DateTime requestedDate =
        date ?? DateTime.now();

    final String cleanVenueId =
        venueId?.trim() ?? '';

    final String cleanName =
    placeName.trim();

    final String cleanAddress =
    _buildAddress(
      address: address,
      city: city,
    );

    _log('');
    _log('========================================');
    _log('BESTTIME FULL DAY CROWD');
    _log('place = $cleanName');
    _log('venueId = $cleanVenueId');
    _log('address = $cleanAddress');
    _log('date = $requestedDate');
    _log(
      'public key loaded = $hasPublicApiKey',
    );
    _log(
      'private key loaded = $hasPrivateApiKey',
    );
    _log('========================================');

    if (_publicApiKey.isEmpty) {
      throw const CrowdServiceException(
        'BESTTIME_API_KEY is missing from .env.',
      );
    }

    // ==========================================================
    // EXISTING VENUE ID
    // ==========================================================

    if (cleanVenueId.isNotEmpty) {
      final CrowdDayResult? existing =
      await _getDayRaw(
        venueId: cleanVenueId,
        date: requestedDate,
      );

      if (existing != null) {
        return existing;
      }

      _log(
        'Existing venue_id could not return day data.',
      );
    }

    // ==========================================================
    // VENUE ID MISSING
    // ==========================================================

    if (_privateApiKey.isEmpty) {
      throw const CrowdServiceException(
        'This place has no BestTime venue_id and '
            'BESTTIME_PRIVATE_API_KEY is missing.',
      );
    }

    if (cleanName.isEmpty) {
      throw const CrowdServiceException(
        'Place name is missing.',
      );
    }

    if (cleanAddress.isEmpty) {
      throw const CrowdServiceException(
        'Place address is missing.',
      );
    }

    final String? resolvedVenueId =
    await _createForecast(
      placeName: cleanName,
      address: cleanAddress,
    );

    if (resolvedVenueId == null ||
        resolvedVenueId.isEmpty) {
      return null;
    }

    return _getDayRaw(
      venueId: resolvedVenueId,
      date: requestedDate,
    );
  }

  // ============================================================
  // COMPATIBILITY METHOD FOR ITINERARY PLANNER
  //
  // Your planner still calls:
  //
  // CrowdResult? crowd =
  //   crowdService.getCrowdForecast(
  //      venueId: ...,
  //      dateTime: ...
  //   );
  //
  // Keep this method so itinerary_planner_service.dart
  // does NOT need to be changed.
  // ============================================================

  Future<CrowdResult?> getCrowdForecast({
    required String? venueId,
    required DateTime dateTime,
  }) async {
    final String cleanVenueId =
        venueId?.trim() ?? '';

    if (_publicApiKey.isEmpty) {
      _log(
        'getCrowdForecast: BESTTIME_API_KEY missing.',
      );

      return null;
    }

    if (cleanVenueId.isEmpty) {
      return null;
    }

    try {
      // Use the SAME full-day raw forecast.
      // Then simply pick the hour requested by the planner.
      final CrowdDayResult? day =
      await _getDayRaw(
        venueId: cleanVenueId,
        date: dateTime,
      );

      if (day == null ||
          day.hours.isEmpty) {
        return null;
      }

      CrowdHour? matchingHour;

      for (final CrowdHour hour
      in day.hours) {
        if (hour.hour ==
            dateTime.hour &&
            !hour.isNextDay) {
          matchingHour = hour;
          break;
        }
      }

      // Handle midnight -> 5 AM section if requested.
      matchingHour ??=
          day.hours
              .where(
                (hour) =>
            hour.hour ==
                dateTime.hour,
          )
              .firstOrNull;

      if (matchingHour == null) {
        return null;
      }

      return CrowdResult(
        crowdScore:
        matchingHour.score,
        crowdLevel:
        matchingHour.level,
        intensityText:
        matchingHour.level,
        hour:
        matchingHour.hour,
        dayOfWeek:
        dateTime.weekday,
        source: 'besttime',
        fetchedAt:
        day.fetchedAt,
      );
    } catch (e) {
      _log(
        'getCrowdForecast failed: $e',
      );

      return null;
    }
  }

  // ============================================================
  // OPTIONAL COMPATIBILITY CURRENT CROWD
  //
  // Keep this as well in case another old file still calls it.
  // ============================================================

  Future<CrowdResult?> getCurrentCrowd({
    required String? venueId,
  }) async {
    return getCrowdForecast(
      venueId: venueId,
      dateTime: DateTime.now(),
    );
  }

  // ============================================================
  // GET RAW DAY FORECAST
  // ============================================================

  Future<CrowdDayResult?> _getDayRaw({
    required String venueId,
    required DateTime date,
  }) async {
    final int dayInt =
        date.weekday - 1;

    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts/day/raw',
      {
        'api_key_public':
        _publicApiKey,
        'venue_id':
        venueId,
        'day_int':
        dayInt.toString(),
      },
    );

    try {
      _log('');
      _log('GET /api/v1/forecasts/day/raw');
      _log('venue_id = $venueId');
      _log('day_int = $dayInt');

      final http.Response response =
      await http
          .get(
        uri,
        headers: const {
          'Accept':
          'application/json',
        },
      )
          .timeout(
        _timeout,
      );

      _log(
        'day/raw status = '
            '${response.statusCode}',
      );

      _log(
        'day/raw body = '
            '${_shortBody(response.body)}',
      );

      if (response.statusCode != 200) {
        return null;
      }

      final dynamic decoded =
      jsonDecode(
        response.body,
      );

      if (decoded is! Map) {
        return null;
      }

      final Map<String, dynamic> json =
      Map<String, dynamic>.from(
        decoded,
      );

      return _parseDayRaw(
        json,
        requestedDate:
        date,
        fallbackVenueId:
        venueId,
      );
    } catch (e, stack) {
      _log(
        'day/raw exception = $e',
      );

      debugPrintStack(
        stackTrace: stack,
      );

      return null;
    }
  }

  // ============================================================
  // CREATE / RESOLVE BESTTIME FORECAST
  //
  // Only used when venue_id is missing.
  // ============================================================

  Future<String?> _createForecast({
    required String placeName,
    required String address,
  }) async {
    final Uri uri = Uri.https(
      _host,
      '/api/v1/forecasts',
      {
        'api_key_private':
        _privateApiKey,
        'venue_name':
        placeName,
        'venue_address':
        address,
      },
    );

    try {
      _log('');
      _log('POST /api/v1/forecasts');
      _log(
        'venue_name = $placeName',
      );
      _log(
        'venue_address = $address',
      );

      final http.Response response =
      await http
          .post(
        uri,
        headers: const {
          'Accept':
          'application/json',
        },
      )
          .timeout(
        _timeout,
      );

      _log(
        'forecast create status = '
            '${response.statusCode}',
      );

      _log(
        'forecast create body = '
            '${_shortBody(response.body)}',
      );

      if (response.statusCode != 200 &&
          response.statusCode != 201) {
        return null;
      }

      final dynamic decoded =
      jsonDecode(
        response.body,
      );

      if (decoded is! Map) {
        return null;
      }

      final Map<String, dynamic> json =
      Map<String, dynamic>.from(
        decoded,
      );

      final String venueId =
      _readVenueId(
        json,
      );

      if (venueId.isEmpty) {
        _log(
          'Forecast response has no venue_id.',
        );

        return null;
      }

      _log(
        'Resolved venue_id = $venueId',
      );

      return venueId;
    } catch (e, stack) {
      _log(
        'forecast create exception = $e',
      );

      debugPrintStack(
        stackTrace: stack,
      );

      return null;
    }
  }

  // ============================================================
  // RAW DAY PARSER
  //
  // BestTime day_raw:
  //
  // index 0  -> 06:00
  // index 1  -> 07:00
  // ...
  // index 17 -> 23:00
  // index 18 -> 00:00 next day
  // ...
  // index 23 -> 05:00 next day
  // ============================================================

  CrowdDayResult? _parseDayRaw(
      Map<String, dynamic> json, {
        required DateTime requestedDate,
        required String fallbackVenueId,
      }) {
    final dynamic rawAnalysis =
    json['analysis'];

    if (rawAnalysis is! Map) {
      _log(
        'Missing analysis object.',
      );

      return null;
    }

    final Map<String, dynamic> analysis =
    Map<String, dynamic>.from(
      rawAnalysis,
    );

    dynamic rawDay =
    analysis['day_raw'];

    if (rawDay == null) {
      final dynamic dayInfo =
      analysis['day_info'];

      if (dayInfo is Map) {
        rawDay =
        dayInfo['day_raw'];
      }
    }

    if (rawDay is! List) {
      _log(
        'Missing analysis.day_raw array.',
      );

      return null;
    }

    final List<CrowdHour> hours =
    [];

    for (int index = 0;
    index < rawDay.length &&
        index < 24;
    index++) {
      final double? rawScore =
      _toNullableDouble(
        rawDay[index],
      );

      if (rawScore == null) {
        continue;
      }

      final int hour =
          (index + 6) % 24;

      final double score =
      rawScore
          .clamp(
        0,
        100,
      )
          .toDouble();

      hours.add(
        CrowdHour(
          hour: hour,
          score: score,
          level:
          _levelFromScore(
            score,
          ),
          isNextDay:
          index >= 18,
        ),
      );
    }

    if (hours.isEmpty) {
      return null;
    }

    final String apiVenueId =
    _readVenueId(
      json,
    );

    final String finalVenueId =
    apiVenueId.isNotEmpty
        ? apiVenueId
        : fallbackVenueId;

    final Map<String, dynamic>
    venueInfo =
    _readVenueInfo(
      json,
    );

    String dayText =
    _weekdayName(
      requestedDate.weekday,
    );

    final dynamic rawDayInfo =
    analysis['day_info'];

    if (rawDayInfo is Map) {
      final String apiDayText =
          rawDayInfo['day_text']
              ?.toString()
              .trim() ??
              '';

      if (apiDayText.isNotEmpty) {
        dayText =
            apiDayText;
      }
    }

    return CrowdDayResult(
      venueId:
      finalVenueId,
      venueName:
      _firstNonEmpty(
        [
          venueInfo['venue_name'],
          json['venue_name'],
        ],
      ),
      venueAddress:
      _firstNonEmpty(
        [
          venueInfo['venue_address'],
          json['venue_address'],
        ],
      ),
      dayText:
      dayText,
      dayInt:
      requestedDate.weekday -
          1,
      hours:
      hours,
      fetchedAt:
      DateTime.now(),
    );
  }

  // ============================================================
  // BEST HOUR
  // ============================================================

  CrowdHour? getBestHour(
      CrowdDayResult result, {
        int earliestHour = 7,
        int latestHour = 22,
      }) {
    final List<CrowdHour> candidates =
    result.hours
        .where(
          (CrowdHour hour) {
        if (hour.isNextDay) {
          return false;
        }

        if (hour.hour <
            earliestHour ||
            hour.hour >
                latestHour) {
          return false;
        }

        // BestTime raw zero is frequently
        // closed/no-data, so don't recommend it.
        return hour.score > 0;
      },
    ).toList();

    if (candidates.isEmpty) {
      return null;
    }

    candidates.sort(
          (
          CrowdHour a,
          CrowdHour b,
          ) =>
          a.score.compareTo(
            b.score,
          ),
    );

    return candidates.first;
  }

  // ============================================================
  // BEST VISIT WINDOW
  // ============================================================

  CrowdVisitWindow? getBestVisitWindow(
      CrowdDayResult result, {
        int windowHours = 2,
        int earliestHour = 7,
        int latestHour = 22,
      }) {
    final List<CrowdHour> candidates =
    result.hours
        .where(
          (CrowdHour hour) {
        if (hour.isNextDay) {
          return false;
        }

        if (hour.hour <
            earliestHour ||
            hour.hour >
                latestHour) {
          return false;
        }

        return hour.score > 0;
      },
    ).toList()
      ..sort(
            (
            CrowdHour a,
            CrowdHour b,
            ) =>
            a.hour.compareTo(
              b.hour,
            ),
      );

    if (candidates.isEmpty) {
      return null;
    }

    if (windowHours <= 1 ||
        candidates.length == 1) {
      final CrowdHour? best =
      getBestHour(
        result,
        earliestHour:
        earliestHour,
        latestHour:
        latestHour,
      );

      if (best == null) {
        return null;
      }

      return CrowdVisitWindow(
        startHour:
        best.hour,
        endHour:
        (best.hour + 1) %
            24,
        averageScore:
        best.score,
      );
    }

    CrowdVisitWindow? bestWindow;

    for (int i = 0;
    i <=
        candidates.length -
            windowHours;
    i++) {
      final List<CrowdHour> slice =
      candidates.sublist(
        i,
        i + windowHours,
      );

      bool consecutive = true;

      for (int j = 1;
      j < slice.length;
      j++) {
        if (slice[j].hour !=
            slice[j - 1].hour + 1) {
          consecutive = false;
          break;
        }
      }

      if (!consecutive) {
        continue;
      }

      final double average =
          slice.fold<double>(
            0,
                (
                double total,
                CrowdHour hour,
                ) =>
            total +
                hour.score,
          ) /
              slice.length;

      final CrowdVisitWindow candidate =
      CrowdVisitWindow(
        startHour:
        slice.first.hour,
        endHour:
        (slice.last.hour + 1) %
            24,
        averageScore:
        average,
      );

      if (bestWindow == null ||
          candidate.averageScore <
              bestWindow
                  .averageScore) {
        bestWindow =
            candidate;
      }
    }

    return bestWindow;
  }

  // ============================================================
  // PLANNER COMPATIBILITY
  // ============================================================

  double getPlannerCrowdScore(
      CrowdResult? result,
      ) {
    if (result == null) {
      return 50;
    }

    return 100 -
        result.crowdScore;
  }

  // ============================================================
  // HELPERS
  // ============================================================

  Map<String, dynamic> _readVenueInfo(
      Map<String, dynamic> json,
      ) {
    final dynamic raw =
    json['venue_info'];

    if (raw is Map) {
      return Map<String, dynamic>.from(
        raw,
      );
    }

    return <String, dynamic>{};
  }

  String _readVenueId(
      Map<String, dynamic> json,
      ) {
    final Map<String, dynamic>
    venueInfo =
    _readVenueInfo(
      json,
    );

    final String fromVenueInfo =
        venueInfo['venue_id']
            ?.toString()
            .trim() ??
            '';

    if (fromVenueInfo.isNotEmpty) {
      return fromVenueInfo;
    }

    return json['venue_id']
        ?.toString()
        .trim() ??
        '';
  }

  String _firstNonEmpty(
      List<dynamic> values,
      ) {
    for (final dynamic value
    in values) {
      final String text =
          value
              ?.toString()
              .trim() ??
              '';

      if (text.isNotEmpty) {
        return text;
      }
    }

    return '';
  }

  String _buildAddress({
    required String? address,
    required String? city,
  }) {
    final String cleanAddress =
        address?.trim() ?? '';

    final String cleanCity =
        city?.trim() ?? '';

    if (cleanAddress.isNotEmpty) {
      return cleanAddress;
    }

    if (cleanCity.isNotEmpty) {
      return '$cleanCity, Malaysia';
    }

    return '';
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

  String _levelFromScore(
      double score,
      ) {
    if (score <= 30) {
      return 'Low';
    }

    if (score <= 60) {
      return 'Moderate';
    }

    return 'High';
  }

  String _weekdayName(
      int weekday,
      ) {
    switch (weekday) {
      case DateTime.monday:
        return 'Monday';

      case DateTime.tuesday:
        return 'Tuesday';

      case DateTime.wednesday:
        return 'Wednesday';

      case DateTime.thursday:
        return 'Thursday';

      case DateTime.friday:
        return 'Friday';

      case DateTime.saturday:
        return 'Saturday';

      case DateTime.sunday:
        return 'Sunday';

      default:
        return '';
    }
  }

  String _shortBody(
      String body,
      ) {
    final String trimmed =
    body.trim();

    if (trimmed.length <= 1200) {
      return trimmed;
    }

    return '${trimmed.substring(0, 1200)}...';
  }

  void _log(
      String message,
      ) {
    if (kDebugMode) {
      debugPrint(
        '[CrowdService] $message',
      );
    }
  }
}

// ============================================================
// FULL DAY RESULT
// ============================================================

class CrowdDayResult {
  final String venueId;
  final String venueName;
  final String venueAddress;

  final String dayText;
  final int dayInt;

  final List<CrowdHour> hours;

  final DateTime fetchedAt;

  const CrowdDayResult({
    required this.venueId,
    required this.venueName,
    required this.venueAddress,
    required this.dayText,
    required this.dayInt,
    required this.hours,
    required this.fetchedAt,
  });
}

// ============================================================
// ONE HOUR
// ============================================================

class CrowdHour {
  final int hour;
  final double score;
  final String level;

  final bool isNextDay;

  const CrowdHour({
    required this.hour,
    required this.score,
    required this.level,
    required this.isNextDay,
  });
}

// ============================================================
// PLANNER / SINGLE HOUR RESULT
//
// Keep this because itinerary_planner_service.dart still uses it.
// ============================================================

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

  Map<String, dynamic> toDatabaseMap({
    required String placeId,
  }) {
    return {
      'place_id':
      placeId,
      'day_of_week':
      dayOfWeek,
      'hour_of_day':
      hour,
      'crowd_score':
      crowdScore,
      'crowd_level':
      crowdLevel,
      'source':
      source,
      'is_live':
      false,
      'fetched_at':
      fetchedAt
          .toUtc()
          .toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'CrowdResult('
        'crowdScore: $crowdScore, '
        'crowdLevel: $crowdLevel, '
        'hour: $hour, '
        'dayOfWeek: $dayOfWeek, '
        'source: $source'
        ')';
  }
}

// ============================================================
// RECOMMENDED WINDOW
// ============================================================

class CrowdVisitWindow {
  final int startHour;
  final int endHour;

  final double averageScore;

  const CrowdVisitWindow({
    required this.startHour,
    required this.endHour,
    required this.averageScore,
  });
}

// ============================================================
// EXCEPTION
// ============================================================

class CrowdServiceException
    implements Exception {
  final String message;

  const CrowdServiceException(
      this.message,
      );

  @override
  String toString() =>
      message;
}

// ============================================================
// SMALL ITERABLE HELPER
//
// Avoid requiring collection package just for firstOrNull.
// ============================================================

extension _FirstOrNullExtension<T>
on Iterable<T> {
  T? get firstOrNull {
    final Iterator<T> iterator =
        this.iterator;

    if (!iterator.moveNext()) {
      return null;
    }

    return iterator.current;
  }
}