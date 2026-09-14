import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_recommendation_model.dart';
import 'transport_journey_service.dart';

class TransportRecommendationService {
  static const int _maxRecommendationResults = 30;

  static const int _debugFallbackAfterHour = 21;
  static const int _debugFallbackBeforeHour = 9;
  static const int _debugFallbackHour = 14;

  final SupabaseClient _client;

  late final TransportJourneyService journeyService;

  TransportRecommendationService({
    SupabaseClient? client,
    TransportJourneyService? journeyService,
  }) : _client = client ?? Supabase.instance.client {
    this.journeyService =
        journeyService ?? TransportJourneyService(client: _client);
  }

  Future<List<TransportRecommendationModel>> getRecommendations({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    DateTime? departureTime,
  }) async {
    final DateTime effectiveDepartureTime;

    if (departureTime != null) {
      effectiveDepartureTime = departureTime;
    } else {
      effectiveDepartureTime = _resolveDevelopmentTime(_penangNow());
    }

    final List<TransportJourneyModel> journeys = await journeyService
        .findJourneys(
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
          departureTime: effectiveDepartureTime,
        );

    final Map<String, TransportRecommendationModel> unique = {};

    for (final TransportJourneyModel journey in journeys) {
      final TransportRecommendationModel recommendation = _rankJourney(journey);

      final String key = _recommendationKey(recommendation);

      final TransportRecommendationModel? current = unique[key];

      if (current == null ||
          recommendation.rankingScore < current.rankingScore) {
        unique[key] = recommendation;
      }
    }

    final List<TransportRecommendationModel> result = unique.values.toList()
      ..sort((
        TransportRecommendationModel first,
        TransportRecommendationModel second,
      ) {
        return first.rankingScore.compareTo(second.rankingScore);
      });

    if (result.length > _maxRecommendationResults) {
      return result.take(_maxRecommendationResults).toList();
    }

    return result;
  }

  DateTime _resolveDevelopmentTime(DateTime currentTime) {
    if (!kDebugMode) {
      return currentTime;
    }

    final bool useFallbackTime =
        currentTime.hour >= _debugFallbackAfterHour ||
        currentTime.hour < _debugFallbackBeforeHour;

    if (!useFallbackTime) {
      return currentTime;
    }

    return DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      _debugFallbackHour,
      0,
      0,
    );
  }

  TransportRecommendationModel _rankJourney(TransportJourneyModel journey) {
    double finalWalkingDistance = 0;

    if (journey.segments.isNotEmpty) {
      final TransportJourneySegmentModel last = journey.segments.last;

      if (last.type == TransportJourneySegmentType.walking) {
        finalWalkingDistance = last.distanceKm;
      }
    }

    final double costPenalty = journey.estimatedCost == null
        ? 0
        : journey.estimatedCost! * 0.3;

    final double rankingScore =
        journey.totalDurationMinutes +
        journey.walkingDistanceKm * 2.0 +
        _finalWalkingPenalty(finalWalkingDistance) +
        _transferPenalty(journey.transferCount) +
        journey.totalWaitingMinutes * 0.25 +
        costPenalty;

    return TransportRecommendationModel(
      id: journey.id,
      mode: _journeyMode(journey),
      title: journey.title,
      routeSummary: journey.routeSummary,
      totalDurationMinutes: journey.totalDurationMinutes,
      totalWaitingMinutes: journey.totalWaitingMinutes,
      totalDistanceKm: journey.totalDistanceKm,
      busDistanceKm: journey.busDistanceKm,
      walkingDistanceKm: journey.walkingDistanceKm,
      cyclingDistanceKm: journey.cyclingDistanceKm,
      estimatedCost: journey.estimatedCost,
      transferCount: journey.transferCount,
      estimatedArrival: journey.arrivalTime,
      rankingScore: rankingScore,
      segments: journey.segments,
    );
  }

  double _transferPenalty(int transferCount) {
    switch (transferCount) {
      case 0:
        return 0;

      case 1:
        return 15;

      case 2:
        return 35;

      case 3:
        return 70;

      default:
        return 70 + ((transferCount - 3) * 40);
    }
  }

  double _finalWalkingPenalty(double distanceKm) {
    if (distanceKm <= 0.5) {
      return 0;
    }

    if (distanceKm <= 1.0) {
      return (distanceKm - 0.5) * 8.0;
    }

    if (distanceKm <= 2.0) {
      return 4.0 + (distanceKm - 1.0) * 30.0;
    }

    return 34.0 + (distanceKm - 2.0) * 60.0;
  }

  TransportRecommendationMode _journeyMode(TransportJourneyModel journey) {
    bool hasPublicTransport = false;
    bool hasCycling = false;

    for (final TransportJourneySegmentModel segment in journey.segments) {
      if (segment.type == TransportJourneySegmentType.publicTransport) {
        hasPublicTransport = true;
      }

      if (segment.type == TransportJourneySegmentType.cycling) {
        hasCycling = true;
      }
    }

    if (hasPublicTransport) {
      return TransportRecommendationMode.publicTransport;
    }

    if (hasCycling) {
      return TransportRecommendationMode.cycling;
    }

    return TransportRecommendationMode.walking;
  }

  String _recommendationKey(TransportRecommendationModel recommendation) {
    final String segments = recommendation.segments
        .map((TransportJourneySegmentModel segment) {
          return '${segment.type.name}|'
              '${segment.serviceNumber ?? ''}|'
              '${segment.boardingStopId ?? ''}|'
              '${segment.alightingStopId ?? ''}';
        })
        .join('>');

    return '${recommendation.mode.name}|$segments';
  }

  Future<void> saveRecommendation({
    required TransportRecommendationModel recommendation,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final String? userId = _client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in before saving a route.');
    }

    await _ensureRouteNotAlreadySaved(
      userId: userId,
      recommendation: recommendation,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );

    final dynamic response = await _client
        .from('saved_transport_recommendation')
        .insert({
          'user_id': userId,
          'origin_name': originName,
          'origin_latitude': originLatitude,
          'origin_longitude': originLongitude,
          'destination_name': destinationName,
          'destination_latitude': destinationLatitude,
          'destination_longitude': destinationLongitude,
          'transport_mode': recommendation.databaseMode,
          'total_route_distance_km': recommendation.totalDistanceKm,
          'estimated_duration_minutes': recommendation.totalDurationMinutes
              .round(),
          'estimated_cost': recommendation.estimatedCost,
          'transfer_count': recommendation.transferCount,
          'route_summary': recommendation.routeSummary,
          'route_payload': recommendation.toPayload(),
        })
        .select('saved_recommendation_id')
        .single();

    final String savedRecommendationId = response['saved_recommendation_id']
        .toString();

    final List<Map<String, dynamic>> segmentRows = [];

    for (int index = 0; index < recommendation.segments.length; index++) {
      final TransportJourneySegmentModel segment =
          recommendation.segments[index];

      segmentRows.add({
        'saved_recommendation_id': savedRecommendationId,
        'segment_sequence': index + 1,
        'segment_type': _segmentType(segment.type),
        'route_direction_id': segment.routeDirectionId,
        'service_number': segment.serviceNumber,
        'boarding_stop_id': segment.boardingStopId,
        'alighting_stop_id': segment.alightingStopId,
        'route_distance_km': segment.distanceKm,
        'estimated_duration_minutes': segment.totalMinutes.round(),
        'estimated_cost': segment.cost,
        'instruction': '${segment.title}: ${segment.subtitle}',
      });
    }

    if (segmentRows.isNotEmpty) {
      await _client
          .from('saved_transport_recommendation_segment')
          .insert(segmentRows);
    }
  }

  Future<void> _ensureRouteNotAlreadySaved({
    required String userId,
    required TransportRecommendationModel recommendation,
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final dynamic response = await _client
        .from('saved_transport_recommendation')
        .select(
          'origin_latitude, '
          'origin_longitude, '
          'destination_latitude, '
          'destination_longitude, '
          'transport_mode, '
          'route_summary',
        )
        .eq('user_id', userId)
        .eq('transport_mode', recommendation.databaseMode)
        .eq('route_summary', recommendation.routeSummary);

    if (response is! List || response.isEmpty) {
      return;
    }

    for (final dynamic raw in response) {
      if (raw is! Map) {
        continue;
      }

      final double? savedOriginLatitude = _toDouble(raw['origin_latitude']);

      final double? savedOriginLongitude = _toDouble(raw['origin_longitude']);

      final double? savedDestinationLatitude = _toDouble(
        raw['destination_latitude'],
      );

      final double? savedDestinationLongitude = _toDouble(
        raw['destination_longitude'],
      );

      if (savedOriginLatitude == null ||
          savedOriginLongitude == null ||
          savedDestinationLatitude == null ||
          savedDestinationLongitude == null) {
        continue;
      }

      final bool sameOrigin = _coordinatesClose(
        originLatitude,
        originLongitude,
        savedOriginLatitude,
        savedOriginLongitude,
      );

      final bool sameDestination = _coordinatesClose(
        destinationLatitude,
        destinationLongitude,
        savedDestinationLatitude,
        savedDestinationLongitude,
      );

      if (sameOrigin && sameDestination) {
        throw Exception('This route has already been saved.');
      }
    }
  }

  bool _coordinatesClose(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    const double tolerance = 0.00015;

    return (latitude1 - latitude2).abs() <= tolerance &&
        (longitude1 - longitude2).abs() <= tolerance;
  }

  double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  String _segmentType(TransportJourneySegmentType type) {
    switch (type) {
      case TransportJourneySegmentType.walking:
        return 'walking';

      case TransportJourneySegmentType.publicTransport:
        return 'public_transport';

      case TransportJourneySegmentType.transfer:
        return 'transfer';

      case TransportJourneySegmentType.cycling:
        return 'cycling';
    }
  }

  DateTime _penangNow() {
    final DateTime value = DateTime.now().toUtc().add(const Duration(hours: 8));

    return DateTime(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
      value.second,
    );
  }
}
