import 'dart:convert';

import 'transport_location_model.dart';
import 'transport_recommendation_model.dart';

enum TransportSavedRouteTab { transportations, optimizedRoutes }

class TransportSavedTransportationRoute {
  final String id;

  final String originName;
  final double originLatitude;
  final double originLongitude;

  final String destinationName;
  final double destinationLatitude;
  final double destinationLongitude;

  final String transportMode;

  final double totalDistanceKm;
  final double totalDurationMinutes;

  final double? estimatedCost;

  final int transferCount;

  final String routeSummary;

  final Map<String, dynamic> routePayload;

  final DateTime savedAt;

  const TransportSavedTransportationRoute({
    required this.id,
    required this.originName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationName,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.transportMode,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.estimatedCost,
    required this.transferCount,
    required this.routeSummary,
    required this.routePayload,
    required this.savedAt,
  });

  factory TransportSavedTransportationRoute.fromMap(Map<String, dynamic> map) {
    return TransportSavedTransportationRoute(
      id: (map['saved_recommendation_id'] ?? '').toString(),
      originName: (map['origin_name'] ?? 'Origin').toString(),
      originLatitude: _toDouble(map['origin_latitude']),
      originLongitude: _toDouble(map['origin_longitude']),
      destinationName: (map['destination_name'] ?? 'Destination').toString(),
      destinationLatitude: _toDouble(map['destination_latitude']),
      destinationLongitude: _toDouble(map['destination_longitude']),
      transportMode: (map['transport_mode'] ?? 'public_transport').toString(),
      totalDistanceKm: _toDouble(map['total_route_distance_km']),
      totalDurationMinutes: _toDouble(map['estimated_duration_minutes']),
      estimatedCost: _nullableDouble(map['estimated_cost']),
      transferCount: _toInt(map['transfer_count']),
      routeSummary: (map['route_summary'] ?? '').toString(),
      routePayload: _toJsonMap(map['route_payload']),
      savedAt: _toDateTime(map['created_at']) ?? DateTime.now(),
    );
  }

  String get title {
    return '${_shortName(originName)} → ${_shortName(destinationName)}';
  }

  String get modeLabel {
    switch (transportMode) {
      case 'walking':
        return 'Walking';

      case 'cycling':
        return 'LinkBike';

      case 'public_transport':
        if (routeSummary.toLowerCase().contains('ferry') &&
            !routeSummary.toLowerCase().contains('bus')) {
          return 'Ferry';
        }

        return 'Public Transport';

      default:
        return 'Transportation';
    }
  }

  String get formattedDuration {
    return _formatDuration(totalDurationMinutes);
  }

  String get formattedDistance {
    return _formatDistance(totalDistanceKm);
  }

  String get formattedCost {
    if (estimatedCost == null) {
      return 'RM --';
    }

    if (estimatedCost! <= 0) {
      return 'Free';
    }

    return 'RM ${estimatedCost!.toStringAsFixed(2)}';
  }

  String get formattedSavedDate {
    return _formatSavedDate(savedAt);
  }

  TransportRecommendationModel toRecommendation() {
    final List<dynamic> segmentPayloads = _toJsonList(routePayload['segments']);

    final List<TransportJourneySegmentModel> segments = segmentPayloads
        .whereType<Map>()
        .map(
          (Map value) => _segmentFromPayload(Map<String, dynamic>.from(value)),
        )
        .toList();

    final TransportRecommendationMode mode = _recommendationMode(
      routePayload['mode']?.toString() ?? transportMode,
    );

    final double walkingDistance =
        _payloadDouble(routePayload, 'walking_distance_km') ??
        _distanceForType(segments, const {
          TransportJourneySegmentType.walking,
          TransportJourneySegmentType.transfer,
        });

    final double cyclingDistance =
        _payloadDouble(routePayload, 'cycling_distance_km') ??
        _distanceForType(segments, const {TransportJourneySegmentType.cycling});

    final double busDistance =
        _payloadDouble(routePayload, 'bus_distance_km') ??
        _busDistance(segments);

    final double waitingMinutes =
        _payloadDouble(routePayload, 'total_waiting_minutes') ??
        segments.fold<double>(0, (
          double value,
          TransportJourneySegmentModel segment,
        ) {
          return value + segment.waitMinutes;
        });

    final double duration =
        _payloadDouble(routePayload, 'total_duration_minutes') ??
        totalDurationMinutes;

    final double distance =
        _payloadDouble(routePayload, 'total_distance_km') ?? totalDistanceKm;

    final double? cost = routePayload.containsKey('estimated_cost')
        ? _nullableDouble(routePayload['estimated_cost'])
        : estimatedCost;

    final int transfers = routePayload.containsKey('transfer_count')
        ? _toInt(routePayload['transfer_count'])
        : transferCount;

    final DateTime arrival =
        _toDateTime(routePayload['estimated_arrival']) ??
        savedAt.add(Duration(seconds: (duration * 60).round()));

    return TransportRecommendationModel(
      id: (routePayload['id'] ?? id).toString(),
      mode: mode,
      title: _recommendationTitle(mode, segments),
      routeSummary: (routePayload['route_summary'] ?? routeSummary).toString(),
      totalDurationMinutes: duration,
      totalWaitingMinutes: waitingMinutes,
      totalDistanceKm: distance,
      busDistanceKm: busDistance,
      walkingDistanceKm: walkingDistance,
      cyclingDistanceKm: cyclingDistance,
      estimatedCost: cost,
      transferCount: transfers,
      estimatedArrival: arrival,
      rankingScore: _payloadDouble(routePayload, 'ranking_score') ?? duration,
      segments: segments,
    );
  }
}

class TransportSavedOptimizedRoute {
  final String id;

  final TransportLocationModel origin;

  final List<TransportLocationModel> destinations;

  final int stopCount;

  final double totalDistanceKm;
  final double totalDurationMinutes;

  final double? estimatedCost;

  final DateTime savedAt;

  const TransportSavedOptimizedRoute({
    required this.id,
    required this.origin,
    required this.destinations,
    required this.stopCount,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.estimatedCost,
    required this.savedAt,
  });

  factory TransportSavedOptimizedRoute.fromMap(Map<String, dynamic> map) {
    final List<dynamic> destinationRows = _toJsonList(map['destinations']);

    final List<TransportLocationModel> destinations = destinationRows
        .whereType<Map>()
        .map((Map value) {
          final Map<String, dynamic> row = Map<String, dynamic>.from(value);

          return TransportLocationModel(
            name: (row['name'] ?? 'Destination').toString(),
            latitude: _toDouble(row['latitude']),
            longitude: _toDouble(row['longitude']),
          );
        })
        .toList();

    return TransportSavedOptimizedRoute(
      id: (map['saved_optimized_route_id'] ?? '').toString(),
      origin: TransportLocationModel(
        name: (map['origin_name'] ?? 'Origin').toString(),
        latitude: _toDouble(map['origin_latitude']),
        longitude: _toDouble(map['origin_longitude']),
      ),
      destinations: destinations,
      stopCount: _toInt(map['stop_count']),
      totalDistanceKm: _toDouble(map['total_distance_km']),
      totalDurationMinutes: _toDouble(map['estimated_duration_minutes']),
      estimatedCost: _nullableDouble(map['estimated_cost']),
      savedAt: _toDateTime(map['created_at']) ?? DateTime.now(),
    );
  }

  String get title {
    final int count = stopCount > 0 ? stopCount : destinations.length;

    return 'Optimized Route ($count Stops)';
  }

  String get routeLabel {
    if (destinations.isEmpty) {
      return _shortName(origin.name);
    }

    return '${_shortName(origin.name)} → '
        '${_shortName(destinations.last.name)}';
  }

  String get sequenceLabel {
    final List<String> names = [
      _shortName(origin.name),
      ...destinations.map((TransportLocationModel location) {
        return _shortName(location.name);
      }),
    ];

    return names.join('  ›  ');
  }

  String get formattedDuration {
    return _formatDuration(totalDurationMinutes);
  }

  String get formattedDistance {
    return _formatDistance(totalDistanceKm);
  }

  String get formattedCost {
    if (estimatedCost == null) {
      return 'RM --';
    }

    if (estimatedCost! <= 0) {
      return 'Free';
    }

    return 'RM ${estimatedCost!.toStringAsFixed(2)}';
  }

  String get formattedSavedDate {
    return _formatSavedDate(savedAt);
  }
}

TransportJourneySegmentModel _segmentFromPayload(Map<String, dynamic> map) {
  return TransportJourneySegmentModel(
    type: _segmentType(map['type']?.toString()),
    title: (map['title'] ?? 'Route').toString(),
    subtitle: (map['subtitle'] ?? '').toString(),
    routeDirectionId: _nullableString(map['route_direction_id']),
    serviceNumber: _nullableString(map['service_number']),
    boardingStopId: _nullableString(map['boarding_stop_id']),
    boardingStopName: _nullableString(map['boarding_stop_name']),
    alightingStopId: _nullableString(map['alighting_stop_id']),
    alightingStopName: _nullableString(map['alighting_stop_name']),
    distanceKm: _toDouble(map['distance_km']),
    travelMinutes: _toDouble(map['travel_minutes']),
    waitMinutes: _toDouble(map['wait_minutes']),
    cost: _nullableDouble(map['cost']),
    startTime: _toDateTime(map['start_time']),
    departureTime: _toDateTime(map['departure_time']),
    arrivalTime: _toDateTime(map['arrival_time']),
  );
}

TransportJourneySegmentType _segmentType(String? value) {
  switch (value) {
    case 'publicTransport':
    case 'public_transport':
      return TransportJourneySegmentType.publicTransport;

    case 'transfer':
      return TransportJourneySegmentType.transfer;

    case 'cycling':
      return TransportJourneySegmentType.cycling;

    default:
      return TransportJourneySegmentType.walking;
  }
}

TransportRecommendationMode _recommendationMode(String value) {
  switch (value) {
    case 'publicTransport':
    case 'public_transport':
      return TransportRecommendationMode.publicTransport;

    case 'cycling':
      return TransportRecommendationMode.cycling;

    default:
      return TransportRecommendationMode.walking;
  }
}

String _recommendationTitle(
  TransportRecommendationMode mode,
  List<TransportJourneySegmentModel> segments,
) {
  final bool hasPublic = segments.any((TransportJourneySegmentModel segment) {
    return segment.type == TransportJourneySegmentType.publicTransport;
  });

  final bool hasCycling = segments.any((TransportJourneySegmentModel segment) {
    return segment.type == TransportJourneySegmentType.cycling;
  });

  if (hasPublic && hasCycling) {
    return 'Multi-Modal';
  }

  if (hasPublic) {
    return 'Public Transport';
  }

  if (hasCycling || mode == TransportRecommendationMode.cycling) {
    return 'LinkBike';
  }

  return 'Walking';
}

double _distanceForType(
  List<TransportJourneySegmentModel> segments,
  Set<TransportJourneySegmentType> types,
) {
  return segments.fold<double>(0, (
    double value,
    TransportJourneySegmentModel segment,
  ) {
    if (types.contains(segment.type)) {
      return value + segment.distanceKm;
    }

    return value;
  });
}

double _busDistance(List<TransportJourneySegmentModel> segments) {
  return segments.fold<double>(0, (
    double value,
    TransportJourneySegmentModel segment,
  ) {
    if (segment.type == TransportJourneySegmentType.publicTransport &&
        segment.title.trim().toLowerCase().startsWith('bus ')) {
      return value + segment.distanceKm;
    }

    return value;
  });
}

Map<String, dynamic> _toJsonMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  if (value is String && value.trim().isNotEmpty) {
    try {
      final dynamic decoded = jsonDecode(value);

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
  }

  return <String, dynamic>{};
}

List<dynamic> _toJsonList(dynamic value) {
  if (value is List) {
    return value;
  }

  if (value is String && value.trim().isNotEmpty) {
    try {
      final dynamic decoded = jsonDecode(value);

      if (decoded is List) {
        return decoded;
      }
    } catch (_) {}
  }

  return <dynamic>[];
}

double? _payloadDouble(Map<String, dynamic> map, String key) {
  if (!map.containsKey(key)) {
    return null;
  }

  return _nullableDouble(map[key]);
}

double _toDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value?.toString() ?? '') ?? 0;
}

double? _nullableDouble(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value.toString());
}

int _toInt(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }

  final String text = value.toString().trim();

  if (text.isEmpty) {
    return null;
  }

  return text;
}

DateTime? _toDateTime(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is DateTime) {
    return value;
  }

  return DateTime.tryParse(value.toString());
}

String _shortName(String value) {
  final String name = value.trim();

  if (name.contains(',')) {
    return name.split(',').first.trim();
  }

  return name;
}

String _formatDuration(double minutes) {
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

String _formatDistance(double distanceKm) {
  if (distanceKm < 1) {
    return '${(distanceKm * 1000).round()} m';
  }

  return '${distanceKm.toStringAsFixed(1)} km';
}

String _formatSavedDate(DateTime value) {
  const List<String> months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final DateTime local = value.toLocal();

  return '${local.day} '
      '${months[local.month - 1]} '
      '${local.year}';
}
