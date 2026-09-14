import 'dart:math' as math;

import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import 'transport_recommendation_service.dart';
import 'transport_route_map_service.dart';
import 'transport_routing_service.dart';

class TransportMultiDestinationService {
  static const int minimumDestinations = 2;
  static const int _pairMetricConcurrency = 4;

  final TransportRoutingService routingService;

  final TransportRecommendationService recommendationService;

  final TransportRouteMapService routeMapService;

  TransportMultiDestinationService({
    TransportRoutingService? routingService,
    TransportRecommendationService? recommendationService,
    TransportRouteMapService? routeMapService,
  }) : routingService = routingService ?? TransportRoutingService(),
        recommendationService =
            recommendationService ?? TransportRecommendationService(),
        routeMapService = routeMapService ?? TransportRouteMapService();

  Future<TransportMultiDestinationPlan> createPlan({
    required TransportLocationModel origin,
    required List<TransportLocationModel> destinations,
  }) async {
    if (destinations.length < minimumDestinations) {
      throw Exception(
        'Please select at least $minimumDestinations destinations.',
      );
    }

    final List<TransportLocationModel> originalDestinations =
    List<TransportLocationModel>.from(destinations);

    final _OptimisedSequence optimisedSequence = await _optimiseSequence(
      origin: origin,
      destinations: destinations,
    );

    final List<TransportMultiDestinationLeg> legs = [];

    TransportLocationModel currentLocation = origin;

    for (
    int index = 0;
    index < optimisedSequence.destinations.length;
    index++
    ) {
      final TransportLocationModel destination =
      optimisedSequence.destinations[index];

      final List<TransportRecommendationModel> recommendations =
      await recommendationService.getRecommendations(
        originLatitude: currentLocation.latitude,
        originLongitude: currentLocation.longitude,
        destinationLatitude: destination.latitude,
        destinationLongitude: destination.longitude,
      );

      if (recommendations.isEmpty) {
        throw Exception(
          'No transportation option was found from '
              '${currentLocation.name} to ${destination.name}.',
        );
      }

      final TransportRecommendationModel bestRecommendation =
          recommendations.first;

      final TransportRouteMapData mapData = await buildRecommendationMap(
        from: currentLocation,
        to: destination,
        recommendation: bestRecommendation,
      );

      legs.add(
        TransportMultiDestinationLeg(
          index: index,
          from: currentLocation,
          to: destination,
          recommendations: recommendations,
          selectedRecommendation: bestRecommendation,
          selectedMapData: mapData,
        ),
      );

      currentLocation = destination;
    }

    return TransportMultiDestinationPlan(
      origin: origin,
      originalDestinations: originalDestinations,
      optimisedDestinations: optimisedSequence.destinations,
      legs: legs,
      planningStartTime: _penangNow(),
      optimisationDistanceKm: optimisedSequence.totalDistanceKm,
      optimisationTravelMinutes: optimisedSequence.totalDurationMinutes,
    );
  }

  Future<TransportRouteMapData> buildRecommendationMap({
    required TransportLocationModel from,
    required TransportLocationModel to,
    required TransportRecommendationModel recommendation,
  }) async {
    try {
      return await routeMapService.buildRouteData(
        recommendation: recommendation,
        originName: from.name,
        originLatitude: from.latitude,
        originLongitude: from.longitude,
        destinationName: to.name,
        destinationLatitude: to.latitude,
        destinationLongitude: to.longitude,
      );
    } catch (_) {
      return _fallbackMap(from: from, to: to, recommendation: recommendation);
    }
  }

  Future<TransportMultiDestinationLeg> changeRecommendation({
    required TransportMultiDestinationLeg leg,
    required TransportRecommendationModel recommendation,
  }) async {
    final TransportRouteMapData mapData = await buildRecommendationMap(
      from: leg.from,
      to: leg.to,
      recommendation: recommendation,
    );

    return leg.copyWith(
      selectedRecommendation: recommendation,
      selectedMapData: mapData,
    );
  }

  Future<void> saveLeg({required TransportMultiDestinationLeg leg}) async {
    await recommendationService.saveRecommendation(
      recommendation: leg.selectedRecommendation,
      originName: leg.from.name,
      originLatitude: leg.from.latitude,
      originLongitude: leg.from.longitude,
      destinationName: leg.to.name,
      destinationLatitude: leg.to.latitude,
      destinationLongitude: leg.to.longitude,
    );
  }

  Future<void> savePlan({required TransportMultiDestinationPlan plan}) async {
    for (final TransportMultiDestinationLeg leg in plan.legs) {
      await saveLeg(leg: leg);
    }
  }

  Future<_OptimisedSequence> _optimiseSequence({
    required TransportLocationModel origin,
    required List<TransportLocationModel> destinations,
  }) async {
    final Map<String, TransportMultiDestinationPairMetric> metrics = {};

    final List<TransportLocationModel> possibleOrigins = [
      origin,
      ...destinations,
    ];

    final Set<String> scheduledKeys = {};

    final List<_PairMetricRequest> requests = [];

    for (final TransportLocationModel from in possibleOrigins) {
      for (final TransportLocationModel to in destinations) {
        if (_samePlace(from, to)) {
          continue;
        }

        final String key = _pairKey(from, to);

        if (!scheduledKeys.add(key)) {
          continue;
        }

        requests.add(
          _PairMetricRequest(
            key: key,
            from: from,
            to: to,
          ),
        );
      }
    }

    for (
    int startIndex = 0;
    startIndex < requests.length;
    startIndex += _pairMetricConcurrency
    ) {
      final int endIndex = math.min(
        startIndex + _pairMetricConcurrency,
        requests.length,
      );

      final List<_PairMetricRequest> batch = requests.sublist(
        startIndex,
        endIndex,
      );

      final List<TransportMultiDestinationPairMetric> batchResults =
      await Future.wait(
        batch.map((_PairMetricRequest request) {
          return _calculatePairMetric(
            from: request.from,
            to: request.to,
          );
        }),
      );

      for (int index = 0; index < batch.length; index++) {
        metrics[batch[index].key] = batchResults[index];
      }
    }

    final int destinationCount = destinations.length;
    final int fullMask = (1 << destinationCount) - 1;

    final Map<int, Map<int, _OptimisationState>> states = {};

    for (int index = 0; index < destinationCount; index++) {
      final TransportMultiDestinationPairMetric? metric =
      metrics[_pairKey(origin, destinations[index])];

      if (metric == null) {
        continue;
      }

      final int mask = 1 << index;

      states.putIfAbsent(mask, () => {})[index] = _OptimisationState(
        score: metric.score,
        distanceKm: metric.distanceKm,
        durationMinutes: metric.durationMinutes,
        orderIndices: [index],
      );
    }

    for (int mask = 1; mask <= fullMask; mask++) {
      final Map<int, _OptimisationState>? currentStates = states[mask];

      if (currentStates == null || currentStates.isEmpty) {
        continue;
      }

      for (final MapEntry<int, _OptimisationState> entry
      in currentStates.entries) {
        final int lastIndex = entry.key;
        final _OptimisationState current = entry.value;

        for (int nextIndex = 0;
        nextIndex < destinationCount;
        nextIndex++) {
          final int nextBit = 1 << nextIndex;

          if ((mask & nextBit) != 0) {
            continue;
          }

          final TransportMultiDestinationPairMetric? metric = metrics[
          _pairKey(
            destinations[lastIndex],
            destinations[nextIndex],
          )];

          if (metric == null) {
            continue;
          }

          final int nextMask = mask | nextBit;

          final _OptimisationState candidate = _OptimisationState(
            score: current.score + metric.score,
            distanceKm: current.distanceKm + metric.distanceKm,
            durationMinutes:
            current.durationMinutes + metric.durationMinutes,
            orderIndices: [
              ...current.orderIndices,
              nextIndex,
            ],
          );

          final Map<int, _OptimisationState> targetStates =
          states.putIfAbsent(nextMask, () => {});

          final _OptimisationState? existing =
          targetStates[nextIndex];

          if (existing == null ||
              candidate.score < existing.score ||
              (candidate.score == existing.score &&
                  _isLexicographicallyEarlier(
                    candidate.orderIndices,
                    existing.orderIndices,
                  ))) {
            targetStates[nextIndex] = candidate;
          }
        }
      }
    }

    final Map<int, _OptimisationState>? finalStates = states[fullMask];

    if (finalStates == null || finalStates.isEmpty) {
      throw Exception('Unable to optimise the selected destinations.');
    }

    _OptimisationState? bestState;

    for (final _OptimisationState candidate in finalStates.values) {
      if (bestState == null ||
          candidate.score < bestState.score ||
          (candidate.score == bestState.score &&
              _isLexicographicallyEarlier(
                candidate.orderIndices,
                bestState.orderIndices,
              ))) {
        bestState = candidate;
      }
    }

    if (bestState == null) {
      throw Exception('Unable to optimise the selected destinations.');
    }

    final List<TransportLocationModel> bestOrder = bestState.orderIndices
        .map((int index) => destinations[index])
        .toList();

    return _OptimisedSequence(
      destinations: bestOrder,
      totalDistanceKm: bestState.distanceKm,
      totalDurationMinutes: bestState.durationMinutes,
    );
  }

  bool _isLexicographicallyEarlier(
      List<int> first,
      List<int> second,
      ) {
    final int length = math.min(
      first.length,
      second.length,
    );

    for (int index = 0; index < length; index++) {
      if (first[index] < second[index]) {
        return true;
      }

      if (first[index] > second[index]) {
        return false;
      }
    }

    return first.length < second.length;
  }

  Future<TransportMultiDestinationPairMetric> _calculatePairMetric({
    required TransportLocationModel from,
    required TransportLocationModel to,
  }) async {
    try {
      final RoadRouteModel route = await routingService.getDrivingRoute(
        originLatitude: from.latitude,
        originLongitude: from.longitude,
        destinationLatitude: to.latitude,
        destinationLongitude: to.longitude,
      );

      if (route.distanceKm > 0 && route.durationMinutes > 0) {
        return TransportMultiDestinationPairMetric(
          from: from,
          to: to,
          distanceKm: route.distanceKm,
          durationMinutes: route.durationMinutes,
        );
      }
    } catch (_) {}

    final double straightLineDistance = _distanceKm(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );

    final double estimatedRoadDistance = straightLineDistance * 1.25;

    final double estimatedTravelMinutes = estimatedRoadDistance / 30.0 * 60.0;

    return TransportMultiDestinationPairMetric(
      from: from,
      to: to,
      distanceKm: estimatedRoadDistance,
      durationMinutes: estimatedTravelMinutes,
    );
  }

  TransportRouteMapData _fallbackMap({
    required TransportLocationModel from,
    required TransportLocationModel to,
    required TransportRecommendationModel recommendation,
  }) {
    final TransportRouteMapSectionType sectionType;

    switch (recommendation.mode) {
      case TransportRecommendationMode.publicTransport:
        sectionType = TransportRouteMapSectionType.bus;
        break;

      case TransportRecommendationMode.walking:
        sectionType = TransportRouteMapSectionType.walking;
        break;

      case TransportRecommendationMode.cycling:
        sectionType = TransportRouteMapSectionType.cycling;
        break;
    }

    final TransportRouteMapPoint originPoint = TransportRouteMapPoint(
      latitude: from.latitude,
      longitude: from.longitude,
    );

    final TransportRouteMapPoint destinationPoint = TransportRouteMapPoint(
      latitude: to.latitude,
      longitude: to.longitude,
    );

    return TransportRouteMapData(
      sections: [
        TransportRouteMapSection(
          type: sectionType,
          title: recommendation.title,
          subtitle: recommendation.routeSummary,
          sourceSegmentIndex: 0,
          points: [originPoint, destinationPoint],
        ),
      ],
      markers: const [],
    );
  }

  bool _samePlace(TransportLocationModel first, TransportLocationModel second) {
    final double latitudeDifference = (first.latitude - second.latitude).abs();

    final double longitudeDifference = (first.longitude - second.longitude)
        .abs();

    return latitudeDifference < 0.00001 && longitudeDifference < 0.00001;
  }

  String _pairKey(TransportLocationModel from, TransportLocationModel to) {
    return '${from.latitude.toStringAsFixed(6)},'
        '${from.longitude.toStringAsFixed(6)}>'
        '${to.latitude.toStringAsFixed(6)},'
        '${to.longitude.toStringAsFixed(6)}';
  }

  double _distanceKm(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    const double earthRadiusKm = 6371.0;

    final double latitudeDifference = _toRadians(latitude2 - latitude1);

    final double longitudeDifference = _toRadians(longitude2 - longitude1);

    final double firstLatitude = _toRadians(latitude1);

    final double secondLatitude = _toRadians(latitude2);

    final double value =
        math.sin(latitudeDifference / 2) * math.sin(latitudeDifference / 2) +
            math.cos(firstLatitude) *
                math.cos(secondLatitude) *
                math.sin(longitudeDifference / 2) *
                math.sin(longitudeDifference / 2);

    final double angle = 2 * math.atan2(math.sqrt(value), math.sqrt(1 - value));

    return earthRadiusKm * angle;
  }

  double _toRadians(double value) {
    return value * math.pi / 180.0;
  }

  DateTime _penangNow() {
    final DateTime malaysiaTime = DateTime.now().toUtc().add(
      const Duration(hours: 8),
    );

    return DateTime(
      malaysiaTime.year,
      malaysiaTime.month,
      malaysiaTime.day,
      malaysiaTime.hour,
      malaysiaTime.minute,
      malaysiaTime.second,
    );
  }
}

class _PairMetricRequest {
  final String key;
  final TransportLocationModel from;
  final TransportLocationModel to;

  const _PairMetricRequest({
    required this.key,
    required this.from,
    required this.to,
  });
}

class _OptimisationState {
  final double score;
  final double distanceKm;
  final double durationMinutes;
  final List<int> orderIndices;

  const _OptimisationState({
    required this.score,
    required this.distanceKm,
    required this.durationMinutes,
    required this.orderIndices,
  });
}

class _OptimisedSequence {
  final List<TransportLocationModel> destinations;

  final double totalDistanceKm;

  final double totalDurationMinutes;

  const _OptimisedSequence({
    required this.destinations,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
  });
}
