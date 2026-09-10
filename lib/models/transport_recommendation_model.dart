enum TransportRecommendationMode {
  publicTransport,
  walking,
  cycling,
}

enum TransportJourneySegmentType {
  walking,
  publicTransport,
  transfer,
  cycling,
}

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
  });

  double get totalMinutes =>
      travelMinutes + waitMinutes;

  String get formattedDistance {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()} m';
    }

    return '${distanceKm.toStringAsFixed(1)} km';
  }

  String get formattedTravelTime =>
      formatTransportDuration(
        travelMinutes,
      );

  String get formattedCost {
    if (type ==
        TransportJourneySegmentType.walking ||
        type ==
            TransportJourneySegmentType.cycling ||
        type ==
            TransportJourneySegmentType.transfer) {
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

  Map<String, dynamic> toPayload() {
    return {
      'type': type.name,
      'title': title,
      'subtitle': subtitle,
      'route_direction_id':
      routeDirectionId,
      'service_number':
      serviceNumber,
      'boarding_stop_id':
      boardingStopId,
      'boarding_stop_name':
      boardingStopName,
      'alighting_stop_id':
      alightingStopId,
      'alighting_stop_name':
      alightingStopName,
      'distance_km':
      distanceKm,
      'travel_minutes':
      travelMinutes,
      'wait_minutes':
      waitMinutes,
      'cost':
      cost,
    };
  }
}

class TransportRecommendationModel {
  final String id;

  final TransportRecommendationMode mode;

  final String title;
  final String routeSummary;

  final double totalDurationMinutes;
  final double totalDistanceKm;

  final double busDistanceKm;
  final double walkingDistanceKm;

  final double? estimatedCost;

  final int transferCount;

  final DateTime estimatedArrival;

  final double rankingScore;

  final List<TransportJourneySegmentModel>
  segments;

  const TransportRecommendationModel({
    required this.id,
    required this.mode,
    required this.title,
    required this.routeSummary,
    required this.totalDurationMinutes,
    required this.totalDistanceKm,
    required this.busDistanceKm,
    required this.walkingDistanceKm,
    required this.estimatedCost,
    required this.transferCount,
    required this.estimatedArrival,
    required this.rankingScore,
    required this.segments,
  });

  String get modeLabel {
    switch (mode) {
      case TransportRecommendationMode
          .publicTransport:
        return 'Public Transport';

      case TransportRecommendationMode
          .walking:
        return 'Walking';

      case TransportRecommendationMode
          .cycling:
        return 'Cycling';
    }
  }

  String get databaseMode {
    switch (mode) {
      case TransportRecommendationMode
          .publicTransport:
        return 'public_transport';

      case TransportRecommendationMode
          .walking:
        return 'walking';

      case TransportRecommendationMode
          .cycling:
        return 'cycling';
    }
  }

  String get formattedDuration =>
      formatTransportDuration(
        totalDurationMinutes,
      );

  String get formattedDistance {
    if (totalDistanceKm < 1) {
      return '${(totalDistanceKm * 1000).round()} m';
    }

    return '${totalDistanceKm.toStringAsFixed(1)} km';
  }

  String get formattedCost {
    if (mode ==
        TransportRecommendationMode
            .walking ||
        mode ==
            TransportRecommendationMode
                .cycling) {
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

  String get formattedArrival =>
      formatTransportClockTime(
        estimatedArrival,
      );

  Map<String, dynamic> toPayload() {
    return {
      'id': id,
      'mode': databaseMode,
      'route_summary': routeSummary,
      'total_duration_minutes':
      totalDurationMinutes,
      'total_distance_km':
      totalDistanceKm,
      'bus_distance_km':
      busDistanceKm,
      'walking_distance_km':
      walkingDistanceKm,
      'estimated_cost':
      estimatedCost,
      'transfer_count':
      transferCount,
      'estimated_arrival':
      estimatedArrival
          .toIso8601String(),
      'segments':
      segments
          .map(
            (segment) =>
            segment.toPayload(),
      )
          .toList(),
    };
  }
}

String formatTransportDuration(
    double minutes,
    ) {
  final int rounded =
  minutes.round();

  if (rounded <= 0) {
    return '< 1 min';
  }

  if (rounded < 60) {
    return '$rounded min';
  }

  final int hours =
      rounded ~/ 60;

  final int remaining =
      rounded % 60;

  if (remaining == 0) {
    return '$hours hr';
  }

  return '$hours hr $remaining min';
}

String formatTransportClockTime(
    DateTime time,
    ) {
  int hour = time.hour;

  final String period =
  hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;

  if (hour == 0) {
    hour = 12;
  }

  final String minute =
  time.minute
      .toString()
      .padLeft(
    2,
    '0',
  );

  return '$hour:$minute $period';
}