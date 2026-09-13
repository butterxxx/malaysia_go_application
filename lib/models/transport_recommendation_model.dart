enum TransportRecommendationMode { publicTransport, walking, cycling }

enum TransportJourneySegmentType { walking, publicTransport, transfer, cycling }

class TransportJourneySegmentModel {
  final TransportJourneySegmentType type;

  final String title;
  final String subtitle;

  final String? routeDirectionId;
  final String? serviceNumber;

  final String? boardingStopId;
  final String? boardingStopName;

  final String? alightingStopId;
  final String? alightingStopName;

  final double distanceKm;
  final double travelMinutes;
  final double waitMinutes;

  final double? cost;

  final DateTime? startTime;
  final DateTime? departureTime;
  final DateTime? arrivalTime;

  const TransportJourneySegmentModel({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.distanceKm,
    required this.travelMinutes,
    this.waitMinutes = 0,
    this.cost,
    this.routeDirectionId,
    this.serviceNumber,
    this.boardingStopId,
    this.boardingStopName,
    this.alightingStopId,
    this.alightingStopName,
    this.startTime,
    this.departureTime,
    this.arrivalTime,
  });

  double get totalMinutes {
    return travelMinutes + waitMinutes;
  }

  String get formattedDistance {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()} m';
    }

    return '${distanceKm.toStringAsFixed(1)} km';
  }

  String get formattedTravelTime {
    return formatTransportDuration(travelMinutes);
  }

  String get formattedWaitTime {
    return formatTransportDuration(waitMinutes);
  }

  String get formattedCost {
    if (type == TransportJourneySegmentType.walking ||
        type == TransportJourneySegmentType.transfer) {
      return 'Free';
    }

    if (cost == null) {
      return 'RM --';
    }

    if (cost == 0) {
      return 'Free';
    }

    return 'RM ${cost!.toStringAsFixed(2)}';
  }

  String? get formattedDepartureTime {
    if (departureTime == null) {
      return null;
    }

    return formatTransportClockTime(departureTime!);
  }

  String? get formattedArrivalTime {
    if (arrivalTime == null) {
      return null;
    }

    return formatTransportClockTime(arrivalTime!);
  }

  Map<String, dynamic> toPayload() {
    return {
      'type': type.name,
      'title': title,
      'subtitle': subtitle,
      'route_direction_id': routeDirectionId,
      'service_number': serviceNumber,
      'boarding_stop_id': boardingStopId,
      'boarding_stop_name': boardingStopName,
      'alighting_stop_id': alightingStopId,
      'alighting_stop_name': alightingStopName,
      'distance_km': distanceKm,
      'travel_minutes': travelMinutes,
      'wait_minutes': waitMinutes,
      'cost': cost,
      'start_time': startTime?.toIso8601String(),
      'departure_time': departureTime?.toIso8601String(),
      'arrival_time': arrivalTime?.toIso8601String(),
    };
  }
}

class TransportJourneyModel {
  final String id;

  final String title;
  final String routeSummary;

  final DateTime departureTime;
  final DateTime arrivalTime;

  final double totalDurationMinutes;
  final double totalWaitingMinutes;

  final double totalDistanceKm;

  final double busDistanceKm;
  final double walkingDistanceKm;
  final double cyclingDistanceKm;

  final double? estimatedCost;

  final int transferCount;

  final List<TransportJourneySegmentModel> segments;

  const TransportJourneyModel({
    required this.id,
    required this.title,
    required this.routeSummary,
    required this.departureTime,
    required this.arrivalTime,
    required this.totalDurationMinutes,
    required this.totalWaitingMinutes,
    required this.totalDistanceKm,
    required this.busDistanceKm,
    required this.walkingDistanceKm,
    required this.cyclingDistanceKm,
    required this.estimatedCost,
    required this.transferCount,
    required this.segments,
  });
}

class TransportRecommendationModel {
  final String id;

  final TransportRecommendationMode mode;

  final String title;
  final String routeSummary;

  final double totalDurationMinutes;
  final double totalWaitingMinutes;

  final double totalDistanceKm;

  final double busDistanceKm;
  final double walkingDistanceKm;
  final double cyclingDistanceKm;

  final double? estimatedCost;

  final int transferCount;

  final DateTime estimatedArrival;

  final double rankingScore;

  final List<TransportJourneySegmentModel> segments;

  const TransportRecommendationModel({
    required this.id,
    required this.mode,
    required this.title,
    required this.routeSummary,
    required this.totalDurationMinutes,
    this.totalWaitingMinutes = 0,
    required this.totalDistanceKm,
    required this.busDistanceKm,
    required this.walkingDistanceKm,
    this.cyclingDistanceKm = 0,
    required this.estimatedCost,
    required this.transferCount,
    required this.estimatedArrival,
    required this.rankingScore,
    required this.segments,
  });

  String get modeLabel {
    switch (mode) {
      case TransportRecommendationMode.publicTransport:
        return 'Public Transport';

      case TransportRecommendationMode.walking:
        return 'Walking';

      case TransportRecommendationMode.cycling:
        return 'Cycling';
    }
  }

  String get databaseMode {
    switch (mode) {
      case TransportRecommendationMode.publicTransport:
        return 'public_transport';

      case TransportRecommendationMode.walking:
        return 'walking';

      case TransportRecommendationMode.cycling:
        return 'cycling';
    }
  }

  String get formattedDuration {
    return formatTransportDuration(totalDurationMinutes);
  }

  String get formattedWaitingTime {
    return formatTransportDuration(totalWaitingMinutes);
  }

  String get formattedDistance {
    if (totalDistanceKm < 1) {
      return '${(totalDistanceKm * 1000).round()} m';
    }

    return '${totalDistanceKm.toStringAsFixed(1)} km';
  }

  String get formattedCost {
    if (mode == TransportRecommendationMode.walking) {
      return 'Free';
    }

    if (estimatedCost == null) {
      return 'RM --';
    }

    if (estimatedCost == 0) {
      return 'Free';
    }

    return 'RM ${estimatedCost!.toStringAsFixed(2)}';
  }

  String get formattedArrival {
    return formatTransportClockTime(estimatedArrival);
  }

  Map<String, dynamic> toPayload() {
    return {
      'id': id,
      'mode': databaseMode,
      'route_summary': routeSummary,
      'total_duration_minutes': totalDurationMinutes,
      'total_waiting_minutes': totalWaitingMinutes,
      'total_distance_km': totalDistanceKm,
      'bus_distance_km': busDistanceKm,
      'walking_distance_km': walkingDistanceKm,
      'cycling_distance_km': cyclingDistanceKm,
      'estimated_cost': estimatedCost,
      'transfer_count': transferCount,
      'estimated_arrival': estimatedArrival.toIso8601String(),
      'segments': segments.map((segment) => segment.toPayload()).toList(),
    };
  }
}

String formatTransportDuration(double minutes) {
  final int rounded = minutes.round();

  if (rounded <= 0) {
    return '< 1 min';
  }

  if (rounded < 60) {
    return '$rounded min';
  }

  final int hours = rounded ~/ 60;

  final int remaining = rounded % 60;

  if (remaining == 0) {
    return '$hours hr';
  }

  return '$hours hr $remaining min';
}

String formatTransportClockTime(DateTime time) {
  int hour = time.hour;

  final String period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;

  if (hour == 0) {
    hour = 12;
  }

  final String minute = time.minute.toString().padLeft(2, '0');

  return '$hour:$minute $period';
}
