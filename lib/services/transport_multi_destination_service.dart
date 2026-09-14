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
        'Please select at least $minimumDestinations destinations.',
      );
    }

    if (destinations.length > maximumDestinations) {
      throw Exception(
        'A maximum of $maximumDestinations destinations is supported.',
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

    for (final TransportLocationModel from in possibleOrigins) {
      for (final TransportLocationModel to in destinations) {
        if (_samePlace(from, to)) {
          continue;
        }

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
      TransportLocationModel currentLocation = origin;

      double totalScore = 0;
      double totalDistance = 0;
      double totalDuration = 0;

      bool valid = true;

      for (final TransportLocationModel nextLocation in order) {
        final TransportMultiDestinationPairMetric? metric =
            metrics[_pairKey(currentLocation, nextLocation)];

        if (metric == null) {
          valid = false;
          break;
        }

        totalScore += metric.score;
        totalDistance += metric.distanceKm;
        totalDuration += metric.durationMinutes;

        currentLocation = nextLocation;
      }

      if (!valid) {
        continue;
      }

      if (totalScore < bestScore) {
        bestScore = totalScore;

        bestDistance = totalDistance;

        bestDuration = totalDuration;

        bestOrder = List<TransportLocationModel>.from(order);
      }
    }

    if (bestOrder == null) {
      throw Exception('Unable to optimise the selected destinations.');
    }

    return _OptimisedSequence(
      destinations: bestOrder,
      totalDistanceKm: bestDistance,
      totalDurationMinutes: bestDuration,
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
