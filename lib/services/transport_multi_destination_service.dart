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
  static const int maximumDestinations = 5;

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
        'Please select at least '
        '$minimumDestinations destinations.',
      );
    }

    if (destinations.length > maximumDestinations) {
      throw Exception(
        'A maximum of '
        '$maximumDestinations destinations is supported.',
      );
    }

    final List<TransportLocationModel> original =
        List<TransportLocationModel>.from(destinations);

    final _OptimisedSequence sequence = await _optimiseSequence(
      origin: origin,
      destinations: destinations,
    );

    final List<TransportMultiDestinationLeg> legs = [];

    TransportLocationModel current = origin;

    for (int index = 0; index < sequence.destinations.length; index++) {
      final TransportLocationModel destination = sequence.destinations[index];

      final List<TransportRecommendationModel> recommendations =
          await recommendationService.getRecommendations(
            originLatitude: current.latitude,
            originLongitude: current.longitude,
            destinationLatitude: destination.latitude,
            destinationLongitude: destination.longitude,
          );

      if (recommendations.isEmpty) {
        throw Exception(
          'No transportation route was found '
          'from ${current.name} '
          'to ${destination.name}.',
        );
      }

      recommendations.sort((
        TransportRecommendationModel first,
        TransportRecommendationModel second,
      ) {
        return first.rankingScore.compareTo(second.rankingScore);
      });

      final TransportRecommendationModel best = recommendations.first;

      final TransportRouteMapData mapData = await buildRecommendationMap(
        from: current,
        to: destination,
        recommendation: best,
      );

      legs.add(
        TransportMultiDestinationLeg(
          index: index,
          from: current,
          to: destination,
          recommendations: recommendations,
          selectedRecommendation: best,
          selectedMapData: mapData,
        ),
      );

      current = destination;
    }

    return TransportMultiDestinationPlan(
      origin: origin,
      originalDestinations: original,
      optimisedDestinations: sequence.destinations,
      legs: legs,
      optimisationDistanceKm: sequence.totalDistanceKm,
      optimisationTravelMinutes: sequence.totalDurationMinutes,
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
      return _fallbackMapData(
        from: from,
        to: to,
        recommendation: recommendation,
      );
    }
  }

  Future<_OptimisedSequence> _optimiseSequence({
    required TransportLocationModel origin,
    required List<TransportLocationModel> destinations,
  }) async {
    final List<TransportLocationModel> allPlaces = [origin, ...destinations];

    final Map<String, TransportMultiDestinationPairMetric> metrics = {};

    for (int fromIndex = 0; fromIndex < allPlaces.length; fromIndex++) {
      for (int toIndex = 0; toIndex < allPlaces.length; toIndex++) {
        if (fromIndex == toIndex) {
          continue;
        }

        final TransportLocationModel from = allPlaces[fromIndex];

        final TransportLocationModel to = allPlaces[toIndex];

        final String key = _pairKey(from, to);

        if (metrics.containsKey(key)) {
          continue;
        }

        metrics[key] = await _calculatePairMetric(from: from, to: to);
      }
    }

    final List<List<TransportLocationModel>> permutations =
        _generatePermutations(destinations);

    List<TransportLocationModel>? bestOrder;

    double bestScore = double.infinity;

    double bestDistance = 0;

    double bestDuration = 0;

    for (final List<TransportLocationModel> order in permutations) {
      TransportLocationModel current = origin;

      double score = 0;

      double distance = 0;

      double duration = 0;

      bool valid = true;

      for (final TransportLocationModel next in order) {
        final TransportMultiDestinationPairMetric? metric =
            metrics[_pairKey(current, next)];

        if (metric == null) {
          valid = false;
          break;
        }

        score += metric.optimisationScore;

        distance += metric.distanceKm;

        duration += metric.durationMinutes;

        current = next;
      }

      if (!valid) {
        continue;
      }

      if (score < bestScore) {
        bestScore = score;

        bestOrder = List<TransportLocationModel>.from(order);

        bestDistance = distance;

        bestDuration = duration;
      }
    }

    if (bestOrder == null) {
      throw Exception('Unable to optimise the selected destinations.');
    }

    return _OptimisedSequence(
      destinations: bestOrder,
      totalDistanceKm: bestDistance,
      totalDurationMinutes: bestDuration,
      score: bestScore,
    );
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

    final double straightDistance = _distanceKm(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );

    final double estimatedRoadDistance = straightDistance * 1.25;

    final double estimatedMinutes = estimatedRoadDistance / 30.0 * 60.0;

    return TransportMultiDestinationPairMetric(
      from: from,
      to: to,
      distanceKm: estimatedRoadDistance,
      durationMinutes: estimatedMinutes,
    );
  }

  List<List<TransportLocationModel>> _generatePermutations(
    List<TransportLocationModel> values,
  ) {
    if (values.length <= 1) {
      return [List<TransportLocationModel>.from(values)];
    }

    final List<List<TransportLocationModel>> result = [];

    for (int index = 0; index < values.length; index++) {
      final TransportLocationModel current = values[index];

      final List<TransportLocationModel> remaining =
          List<TransportLocationModel>.from(values)..removeAt(index);

      final List<List<TransportLocationModel>> childPermutations =
          _generatePermutations(remaining);

      for (final List<TransportLocationModel> child in childPermutations) {
        result.add([current, ...child]);
      }
    }

    return result;
  }

  TransportRouteMapData _fallbackMapData({
    required TransportLocationModel from,
    required TransportLocationModel to,
    required TransportRecommendationModel recommendation,
  }) {
    final TransportRouteMapSectionType type;

    switch (recommendation.mode) {
      case TransportRecommendationMode.walking:
        type = TransportRouteMapSectionType.walking;
        break;

      case TransportRecommendationMode.cycling:
        type = TransportRouteMapSectionType.cycling;
        break;

      case TransportRecommendationMode.publicTransport:
        type = TransportRouteMapSectionType.bus;
        break;
    }

    final TransportRouteMapPoint start = TransportRouteMapPoint(
      latitude: from.latitude,
      longitude: from.longitude,
    );

    final TransportRouteMapPoint end = TransportRouteMapPoint(
      latitude: to.latitude,
      longitude: to.longitude,
    );

    return TransportRouteMapData(
      sections: [
        TransportRouteMapSection(
          type: type,
          title: recommendation.title,
          subtitle: recommendation.routeSummary,
          sourceSegmentIndex: 0,
          points: [start, end],
        ),
      ],
      markers: const [],
    );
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

    final double latitudeDelta = _radians(latitude2 - latitude1);

    final double longitudeDelta = _radians(longitude2 - longitude1);

    final double firstLatitude = _radians(latitude1);

    final double secondLatitude = _radians(latitude2);

    final double value =
        math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
        math.cos(firstLatitude) *
            math.cos(secondLatitude) *
            math.sin(longitudeDelta / 2) *
            math.sin(longitudeDelta / 2);

    final double angle = 2 * math.atan2(math.sqrt(value), math.sqrt(1 - value));

    return earthRadiusKm * angle;
  }

  double _radians(double value) {
    return value * math.pi / 180.0;
  }
}

class _OptimisedSequence {
  final List<TransportLocationModel> destinations;

  final double totalDistanceKm;

  final double totalDurationMinutes;

  final double score;

  const _OptimisedSequence({
    required this.destinations,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.score,
  });
}
