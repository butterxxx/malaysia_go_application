import 'dart:math';

import '../models/itinerary_validation_result.dart';

class ItineraryEditService {
  static const int defaultDayStartMinutes =
      8 * 60;

  static const int defaultDayEndMinutes =
      20 * 60 + 30;

  static const int warningDayEndMinutes =
      21 * 60;

  static const double farAreaWarningKm =
  8.0;

  static const double veryFarAreaWarningKm =
  15.0;

  static const int defaultVisitMinutes =
  90;

  static const int defaultTravelMinutes =
  15;

  static const double assumedRoadFactor =
  1.25;

  static const double assumedAverageSpeedKmH =
  30.0;

  DayCapacityResult calculateDayCapacity(
      Map<String, dynamic> day, {
        int dayStartMinutes =
            defaultDayStartMinutes,
        int dayEndMinutes =
            defaultDayEndMinutes,
      }) {
    final stops =
    _stops(day);

    int used = 0;

    for (int i = 0;
    i < stops.length;
    i++) {
      final stop =
      stops[i];

      used +=
          _visitMinutes(stop);

      if (i > 0) {
        used +=
            _travelMinutes(stop);
      }
    }

    final available =
    max(
      1,
      dayEndMinutes -
          dayStartMinutes,
    );

    final ratio =
        used / available;

    return DayCapacityResult(
      usedMinutes: used,
      availableMinutes: available,
      loadRatio: ratio,
      label:
      _capacityLabel(
        ratio,
      ),
    );
  }

  Future<ItineraryValidationResult>
  validateAddPlace({
    required List<Map<String, dynamic>>
    days,
    required int targetDayIndex,
    required Map<String, dynamic> place,
    int dayStartMinutes =
        defaultDayStartMinutes,
    int dayEndMinutes =
        defaultDayEndMinutes,
  }) async {
    if (targetDayIndex < 0 ||
        targetDayIndex >=
            days.length) {
      return const ItineraryValidationResult(
        canProceed: false,
        issues: [
          ItineraryIssue(
            severity:
            ValidationSeverity.error,
            code: 'invalid_day',
            title: 'Invalid day',
            message:
            'The selected day no longer exists.',
          ),
        ],
        addedTravelMinutes: 0,
        addedDistanceKm: 0,
        projectedEndMinutes: 0,
        projectedLoadRatio: 0,
      );
    }

    final day =
    days[targetDayIndex];

    final stops =
    _stops(day);

    final issues =
    <ItineraryIssue>[];

    final duplicate =
    _findDuplicate(
      days,
      place,
    );

    if (duplicate != null) {
      issues.add(
        ItineraryIssue(
          severity:
          ValidationSeverity.error,
          code: 'duplicate_place',
          title:
          'Already in your trip',
          message:
          '${_name(place)} is already scheduled on Day ${duplicate + 1}.',
        ),
      );
    }

    final center =
    _centerOfStops(
      stops,
    );

    final placeLat =
    _double(
      place['latitude'],
    );

    final placeLng =
    _double(
      place['longitude'],
    );

    double addedDistanceKm = 0;
    int addedTravelMinutes = 0;

    if (center != null &&
        _validCoordinate(
          placeLat,
          placeLng,
        )) {
      final directKm =
      _distanceKm(
        center.$1,
        center.$2,
        placeLat,
        placeLng,
      );

      addedDistanceKm =
          directKm *
              assumedRoadFactor;

      addedTravelMinutes =
          _estimateTravelMinutes(
            addedDistanceKm,
          );

      if (directKm >=
          veryFarAreaWarningKm) {
        issues.add(
          ItineraryIssue(
            severity:
            ValidationSeverity.warning,
            code:
            'very_far_from_day_area',
            title:
            'Very far from today\'s area',
            message:
            '${_name(place)} is about ${directKm.toStringAsFixed(1)} km from the centre of this day. This may turn the day into a cross-area itinerary.',
          ),
        );
      } else if (directKm >=
          farAreaWarningKm) {
        issues.add(
          ItineraryIssue(
            severity:
            ValidationSeverity.warning,
            code:
            'far_from_day_area',
            title:
            'Far from today\'s area',
            message:
            '${_name(place)} is about ${directKm.toStringAsFixed(1)} km from the current day area and may add a noticeable detour.',
          ),
        );
      }
    }

    final currentCapacity =
    calculateDayCapacity(
      day,
      dayStartMinutes:
      dayStartMinutes,
      dayEndMinutes:
      dayEndMinutes,
    );

    final addedVisitMinutes =
    _visitMinutes(
      place,
    );

    final projectedUsed =
        currentCapacity.usedMinutes +
            addedVisitMinutes +
            addedTravelMinutes;

    final available =
        currentCapacity
            .availableMinutes;

    final projectedRatio =
        projectedUsed /
            max(
              1,
              available,
            );

    final projectedEndMinutes =
        dayStartMinutes +
            projectedUsed;

    if (projectedRatio > 1.0) {
      issues.add(
        ItineraryIssue(
          severity:
          ValidationSeverity.warning,
          code: 'day_overloaded',
          title:
          'This day may be too full',
          message:
          'Adding this place is estimated to use ${(projectedRatio * 100).round()}% of the available day and may end around ${formatMinutes(projectedEndMinutes)}.',
        ),
      );
    } else if (projectedRatio >=
        0.88) {
      issues.add(
        ItineraryIssue(
          severity:
          ValidationSeverity.warning,
          code: 'day_busy',
          title: 'Busy day',
          message:
          'This day would be about ${(projectedRatio * 100).round()}% full after the change.',
        ),
      );
    }

    if (projectedEndMinutes >
        warningDayEndMinutes) {
      issues.add(
        ItineraryIssue(
          severity:
          ValidationSeverity.warning,
          code: 'late_end',
          title: 'Late finish',
          message:
          'The estimated end time becomes ${formatMinutes(projectedEndMinutes)}.',
        ),
      );
    }

    _appendMealTimingWarnings(
      stops: [
        ...stops,
        place,
      ],
      issues: issues,
    );

    _appendOpeningHourWarnings(
      place,
      issues,
    );

    final suggestion =
    _suggestBestDay(
      days: days,
      place: place,
      excludeDayIndex:
      targetDayIndex,
    );

    return ItineraryValidationResult(
      canProceed:
      !issues.any(
            (issue) =>
        issue.severity ==
            ValidationSeverity.error,
      ),
      issues: issues,
      addedTravelMinutes:
      addedTravelMinutes,
      addedDistanceKm:
      addedDistanceKm,
      projectedEndMinutes:
      projectedEndMinutes,
      projectedLoadRatio:
      projectedRatio,
      suggestedDayIndex:
      suggestion?.$1,
      suggestedDayTitle:
      suggestion?.$2,
    );
  }

  Future<ItineraryValidationResult>
  validateMovePlace({
    required List<Map<String, dynamic>>
    days,
    required int fromDayIndex,
    required int stopIndex,
    required int toDayIndex,
  }) async {
    if (fromDayIndex < 0 ||
        fromDayIndex >=
            days.length ||
        toDayIndex < 0 ||
        toDayIndex >=
            days.length) {
      return const ItineraryValidationResult(
        canProceed: false,
        issues: [
          ItineraryIssue(
            severity:
            ValidationSeverity.error,
            code: 'invalid_day',
            title: 'Invalid day',
            message:
            'One of the selected days no longer exists.',
          ),
        ],
        addedTravelMinutes: 0,
        addedDistanceKm: 0,
        projectedEndMinutes: 0,
        projectedLoadRatio: 0,
      );
    }

    final sourceStops =
    _stops(
      days[fromDayIndex],
    );

    if (stopIndex < 0 ||
        stopIndex >=
            sourceStops.length) {
      return const ItineraryValidationResult(
        canProceed: false,
        issues: [
          ItineraryIssue(
            severity:
            ValidationSeverity.error,
            code: 'invalid_stop',
            title: 'Invalid place',
            message:
            'The selected place is no longer available.',
          ),
        ],
        addedTravelMinutes: 0,
        addedDistanceKm: 0,
        projectedEndMinutes: 0,
        projectedLoadRatio: 0,
      );
    }

    final place =
    Map<String, dynamic>.from(
      sourceStops[stopIndex],
    );

    final simulated =
    deepCopyDays(days);

    final sourceCopy =
    _stops(
      simulated[fromDayIndex],
    );

    sourceCopy.removeAt(
      stopIndex,
    );

    simulated[fromDayIndex]['stops'] =
        sourceCopy;

    return validateAddPlace(
      days: simulated,
      targetDayIndex:
      toDayIndex,
      place: place,
    );
  }

  List<Map<String, dynamic>> addPlace({
    required List<Map<String, dynamic>>
    days,
    required int dayIndex,
    required Map<String, dynamic> place,
    int? insertIndex,
  }) {
    final copy =
    deepCopyDays(
      days,
    );

    final stops =
    _stops(
      copy[dayIndex],
    );

    final newStop =
    Map<String, dynamic>.from(
      place,
    );

    final index =
    insertIndex == null
        ? stops.length
        : insertIndex.clamp(
      0,
      stops.length,
    ).toInt();

    stops.insert(
      index,
      newStop,
    );

    copy[dayIndex]['stops'] =
        stops;

    return copy;
  }

  List<Map<String, dynamic>> movePlace({
    required List<Map<String, dynamic>>
    days,
    required int fromDayIndex,
    required int stopIndex,
    required int toDayIndex,
    int? insertIndex,
  }) {
    final copy =
    deepCopyDays(
      days,
    );

    final source =
    _stops(
      copy[fromDayIndex],
    );

    final place =
    Map<String, dynamic>.from(
      source.removeAt(
        stopIndex,
      ),
    );

    copy[fromDayIndex]['stops'] =
        source;

    final target =
    _stops(
      copy[toDayIndex],
    );

    final index =
    insertIndex == null
        ? target.length
        : insertIndex.clamp(
      0,
      target.length,
    ).toInt();

    target.insert(
      index,
      place,
    );

    copy[toDayIndex]['stops'] =
        target;

    return copy;
  }

  List<Map<String, dynamic>> deepCopyDays(
      List<Map<String, dynamic>> days,
      ) {
    return days.map(
          (day) {
        final copied =
        Map<String, dynamic>.from(
          day,
        );

        copied['stops'] =
            _stops(day)
                .map(
                  (stop) =>
              Map<String, dynamic>.from(
                stop,
              ),
            )
                .toList();

        return copied;
      },
    ).toList();
  }

  int? _findDuplicate(
      List<Map<String, dynamic>> days,
      Map<String, dynamic> place,
      ) {
    final id =
    place['id']
        ?.toString();

    final externalId =
    place['external_place_id']
        ?.toString();

    final normalizedName =
    _name(place)
        .trim()
        .toLowerCase();

    for (int dayIndex = 0;
    dayIndex < days.length;
    dayIndex++) {
      for (final stop
      in _stops(
        days[dayIndex],
      )) {
        if (id != null &&
            id.isNotEmpty &&
            stop['id']
                ?.toString() ==
                id) {
          return dayIndex;
        }

        if (externalId != null &&
            externalId.isNotEmpty &&
            stop['external_place_id']
                ?.toString() ==
                externalId) {
          return dayIndex;
        }

        if (normalizedName.isNotEmpty &&
            _name(stop)
                .trim()
                .toLowerCase() ==
                normalizedName) {
          return dayIndex;
        }
      }
    }

    return null;
  }

  (int, String)? _suggestBestDay({
    required List<Map<String, dynamic>>
    days,
    required Map<String, dynamic> place,
    required int excludeDayIndex,
  }) {
    if (!_validCoordinate(
      _double(place['latitude']),
      _double(place['longitude']),
    )) {
      return null;
    }

    double bestScore =
        double.infinity;
    int? bestIndex;

    for (int dayIndex = 0;
    dayIndex < days.length;
    dayIndex++) {
      if (dayIndex ==
          excludeDayIndex) {
        continue;
      }

      final day =
      days[dayIndex];

      final stops =
      _stops(day);

      final capacity =
      calculateDayCapacity(
        day,
      );

      final center =
      _centerOfStops(
        stops,
      );

      double distancePenalty = 0;

      if (center != null) {
        distancePenalty =
            _distanceKm(
              center.$1,
              center.$2,
              _double(place['latitude']),
              _double(place['longitude']),
            );
      }

      final loadPenalty =
          capacity.loadRatio *
              12;

      final localityBonus =
      _sameLocality(
        place,
        stops,
      )
          ? -6.0
          : 0.0;

      final score =
          distancePenalty +
              loadPenalty +
              localityBonus;

      if (score <
          bestScore) {
        bestScore = score;
        bestIndex = dayIndex;
      }
    }

    if (bestIndex == null) {
      return null;
    }

    final title =
        days[bestIndex]['title']
            ?.toString()
            .trim() ??
            '';

    return (
    bestIndex,
    title.isEmpty
        ? 'Day ${bestIndex + 1}'
        : title,
    );
  }

  bool _sameLocality(
      Map<String, dynamic> place,
      List<Map<String, dynamic>> stops,
      ) {
    final locality =
    _locality(place);

    if (locality.isEmpty ||
        stops.isEmpty) {
      return false;
    }

    int matches = 0;

    for (final stop in stops) {
      if (_locality(stop) ==
          locality) {
        matches++;
      }
    }

    return matches >=
        max(
          1,
          (stops.length / 2)
              .ceil(),
        );
  }

  void _appendMealTimingWarnings({
    required List<Map<String, dynamic>>
    stops,
    required List<ItineraryIssue>
    issues,
  }) {
    final hasLunch =
    stops.any(
          (stop) =>
      _itemType(stop) ==
          'lunch',
    );

    final hasDinner =
    stops.any(
          (stop) =>
      _itemType(stop) ==
          'dinner',
    );

    final hasBreakfast =
    stops.any(
          (stop) =>
      _itemType(stop) ==
          'breakfast',
    );

    if (hasBreakfast ||
        hasLunch ||
        hasDinner) {
      final meals =
      [
        if (hasBreakfast)
          'breakfast',
        if (hasLunch)
          'lunch',
        if (hasDinner)
          'dinner',
      ];

      for (final meal
      in meals) {
        final stop =
        stops.firstWhere(
              (s) =>
          _itemType(s) ==
              meal,
        );

        final start =
        _parseTimeToMinutes(
          stop['start_time']
              ?.toString(),
        );

        if (start == null) {
          continue;
        }

        final valid =
        switch (meal) {
          'breakfast' =>
          start >= 7 * 60 &&
              start <=
                  10 * 60,
          'lunch' =>
          start >= 11 * 60 + 30 &&
              start <=
                  14 * 60 + 30,
          'dinner' =>
          start >= 17 * 60 + 30 &&
              start <=
                  20 * 60 + 30,
          _ => true,
        };

        if (!valid) {
          issues.add(
            ItineraryIssue(
              severity:
              ValidationSeverity.warning,
              code:
              '${meal}_timing',
              title:
              '${_titleCase(meal)} timing conflict',
              message:
              '${_titleCase(meal)} is currently scheduled around ${formatMinutes(start)}, which is outside the preferred meal window.',
            ),
          );
        }
      }
    }
  }

  void _appendOpeningHourWarnings(
      Map<String, dynamic> place,
      List<ItineraryIssue> issues,
      ) {
    final explicitlyClosed =
        place['is_closed'] == true ||
            place['closed'] == true;

    if (explicitlyClosed) {
      issues.add(
        ItineraryIssue(
          severity:
          ValidationSeverity.error,
          code: 'closed',
          title:
          'Place is closed',
          message:
          '${_name(place)} is marked as closed for this visit.',
        ),
      );
    }
  }

  String formatMinutes(
      int minutes,
      ) {
    final normalized =
        minutes % (24 * 60);

    final hour =
        normalized ~/ 60;

    final minute =
        normalized % 60;

    final period =
    hour >= 12
        ? 'PM'
        : 'AM';

    final displayHour =
    hour == 0
        ? 12
        : hour > 12
        ? hour - 12
        : hour;

    return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  List<Map<String, dynamic>> _stops(
      Map<String, dynamic> day,
      ) {
    return List<Map<String, dynamic>>.from(
      (day['stops'] ?? const [])
          .map(
            (item) =>
        Map<String, dynamic>.from(
          item,
        ),
      ),
    );
  }

  int _visitMinutes(
      Map<String, dynamic> stop,
      ) {
    final candidates = [
      stop['visit_duration_minutes'],
      stop['average_visit_minutes'],
      stop['duration_minutes'],
    ];

    for (final value
    in candidates) {
      final parsed =
      _int(value);

      if (parsed > 0) {
        return parsed;
      }
    }

    return _isMeal(stop)
        ? 60
        : defaultVisitMinutes;
  }

  int _travelMinutes(
      Map<String, dynamic> stop,
      ) {
    final value =
    _int(
      stop['travel_minutes'],
    );

    return value > 0
        ? value
        : defaultTravelMinutes;
  }

  int _estimateTravelMinutes(
      double roadDistanceKm,
      ) {
    if (roadDistanceKm <= 0) {
      return 0;
    }

    return max(
      5,
      (roadDistanceKm /
          assumedAverageSpeedKmH *
          60)
          .round(),
    );
  }

  String _capacityLabel(
      double ratio,
      ) {
    if (ratio < 0.62) {
      return 'Relaxed';
    }

    if (ratio < 0.82) {
      return 'Balanced';
    }

    if (ratio <= 1.0) {
      return 'Busy';
    }

    return 'Overloaded';
  }

  (double, double)? _centerOfStops(
      List<Map<String, dynamic>> stops,
      ) {
    double lat = 0;
    double lng = 0;
    int count = 0;

    for (final stop in stops) {
      final stopLat =
      _double(
        stop['latitude'],
      );

      final stopLng =
      _double(
        stop['longitude'],
      );

      if (!_validCoordinate(
        stopLat,
        stopLng,
      )) {
        continue;
      }

      lat += stopLat;
      lng += stopLng;
      count++;
    }

    if (count == 0) {
      return null;
    }

    return (
    lat / count,
    lng / count,
    );
  }

  double _distanceKm(
      double lat1,
      double lng1,
      double lat2,
      double lng2,
      ) {
    const radius =
    6371.0;

    final dLat =
    _radians(
      lat2 - lat1,
    );

    final dLng =
    _radians(
      lng2 - lng1,
    );

    final a =
        sin(dLat / 2) *
            sin(dLat / 2) +
            cos(_radians(lat1)) *
                cos(_radians(lat2)) *
                sin(dLng / 2) *
                sin(dLng / 2);

    final c =
        2 *
            atan2(
              sqrt(a),
              sqrt(1 - a),
            );

    return radius * c;
  }

  double _radians(
      double degrees,
      ) {
    return degrees *
        pi /
        180;
  }

  bool _validCoordinate(
      double lat,
      double lng,
      ) {
    return lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180 &&
        !(lat == 0 &&
            lng == 0);
  }

  String _itemType(
      Map<String, dynamic> stop,
      ) {
    return stop['item_type']
        ?.toString()
        .trim()
        .toLowerCase() ??
        '';
  }

  bool _isMeal(
      Map<String, dynamic> stop,
      ) {
    return const {
      'breakfast',
      'lunch',
      'dinner',
      'snack',
    }.contains(
      _itemType(stop),
    );
  }

  String _locality(
      Map<String, dynamic> place,
      ) {
    final city =
    place['city']
        ?.toString()
        .trim()
        .toLowerCase();

    if (city != null &&
        city.isNotEmpty) {
      return city;
    }

    final locality =
    place['locality']
        ?.toString()
        .trim()
        .toLowerCase();

    return locality ?? '';
  }

  String _name(
      Map<String, dynamic> place,
      ) {
    return place['name']
        ?.toString()
        .trim() ??
        'This place';
  }

  String _titleCase(
      String value,
      ) {
    if (value.isEmpty) {
      return value;
    }

    return value[0]
        .toUpperCase() +
        value.substring(1);
  }

  int? _parseTimeToMinutes(
      String? value,
      ) {
    if (value == null ||
        value.trim().isEmpty) {
      return null;
    }

    final text =
    value.trim();

    final parts =
    text.split(':');

    if (parts.length < 2) {
      return null;
    }

    final hour =
    int.tryParse(
      parts[0],
    );

    final minute =
    int.tryParse(
      parts[1]
          .replaceAll(
        RegExp(
          r'[^0-9]',
        ),
        '',
      ),
    );

    if (hour == null ||
        minute == null) {
      return null;
    }

    return hour * 60 +
        minute;
  }

  double _double(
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

  int _int(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}
