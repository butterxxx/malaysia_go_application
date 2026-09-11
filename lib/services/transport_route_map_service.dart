import 'dart:math' as math;

import '../models/transport_gtfs_model.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import 'transport_gtfs_service.dart';
import 'transport_routing_service.dart';

class TransportRouteMapService {
  static const double _islandFerryLatitude = 5.4144453;

  static const double _islandFerryLongitude = 100.3420128;

  static const double _mainlandFerryLatitude = 5.3948602;

  static const double _mainlandFerryLongitude = 100.3653495;

  static const double _samePointToleranceKm = 0.002;

  static const double _walkingEndpointToleranceKm = 0.05;

  static const int _maxBusGuidePoints = 18;

  static const int _nearestPointCandidateCount = 15;

  final TransportGtfsService gtfsService;
  final TransportRoutingService routingService;

  TransportRouteMapService({
    TransportGtfsService? gtfsService,
    TransportRoutingService? routingService,
  }) : gtfsService = gtfsService ?? TransportGtfsService(),
       routingService = routingService ?? TransportRoutingService();

  Future<TransportRouteMapData> buildRouteData({
    required TransportRecommendationModel recommendation,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    await gtfsService.ensureLoaded();
    await gtfsService.ensureShapesLoaded();

    final TransportRouteMapPoint origin = TransportRouteMapPoint(
      latitude: originLatitude,
      longitude: originLongitude,
    );

    final TransportRouteMapPoint destination = TransportRouteMapPoint(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    final List<_ResolvedBusSegment> busSegments = await _resolveBusSegments(
      recommendation,
    );

    _alignSameStopTransfers(recommendation, busSegments);

    final List<TransportRouteMapSection> sections = [];

    final List<TransportRouteMapMarker> markers = [];

    final Set<String> addedBusStopIds = <String>{};

    markers.add(
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.origin,
        title: originName,
        point: origin,
      ),
    );

    markers.add(
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.destination,
        title: destinationName,
        point: destination,
      ),
    );

    TransportRouteMapPoint currentPoint = origin;

    for (int index = 0; index < recommendation.segments.length; index++) {
      final TransportJourneySegmentModel segment =
          recommendation.segments[index];

      if (segment.type == TransportJourneySegmentType.publicTransport) {
        if (_isFerrySegment(segment)) {
          final _FerryRoute ferry = _resolveFerryRoute(
            currentPoint: currentPoint,
            segment: segment,
          );

          if (_distanceKm(currentPoint, ferry.boardingPoint) >
              _samePointToleranceKm) {
            sections.add(
              await _buildWalkingSection(
                start: currentPoint,
                end: ferry.boardingPoint,
                title: 'Walk to ferry terminal',
                subtitle: ferry.boardingName,
                sourceSegmentIndex: index,
              ),
            );
          }

          sections.add(
            TransportRouteMapSection(
              type: TransportRouteMapSectionType.ferry,
              title: 'Penang Ferry',
              subtitle:
                  '${ferry.boardingName} → '
                  '${ferry.alightingName}',
              serviceNumber: 'Ferry',
              sourceSegmentIndex: index,
              points: [ferry.boardingPoint, ferry.alightingPoint],
            ),
          );

          markers.add(
            TransportRouteMapMarker(
              type: TransportRouteMapMarkerType.ferryTerminal,
              title: ferry.boardingName,
              point: ferry.boardingPoint,
            ),
          );

          markers.add(
            TransportRouteMapMarker(
              type: TransportRouteMapMarkerType.ferryTerminal,
              title: ferry.alightingName,
              point: ferry.alightingPoint,
            ),
          );

          currentPoint = ferry.alightingPoint;

          continue;
        }

        final _BusRoute? bus = busSegments[index].bus;

        if (bus == null) {
          continue;
        }

        if (_distanceKm(currentPoint, bus.boardingPoint) >
            _samePointToleranceKm) {
          sections.add(
            await _buildWalkingSection(
              start: currentPoint,
              end: bus.boardingPoint,
              title: 'Walk to ${bus.boardingStop.stopName}',
              subtitle: 'Walk to the boarding stop',
              sourceSegmentIndex: index,
            ),
          );
        }

        sections.add(
          TransportRouteMapSection(
            type: TransportRouteMapSectionType.bus,
            title: 'Bus ${segment.serviceNumber ?? ''}',
            subtitle:
                '${bus.boardingStop.stopName} → '
                '${bus.alightingStop.stopName}',
            serviceNumber: segment.serviceNumber,
            sourceSegmentIndex: index,
            points: bus.points,
          ),
        );

        _addBusStopMarker(
          markers: markers,
          addedBusStopIds: addedBusStopIds,
          stop: bus.boardingStop,
          point: bus.boardingPoint,
        );

        _addBusStopMarker(
          markers: markers,
          addedBusStopIds: addedBusStopIds,
          stop: bus.alightingStop,
          point: bus.alightingPoint,
        );

        currentPoint = bus.alightingPoint;

        continue;
      }

      if (segment.type == TransportJourneySegmentType.walking ||
          segment.type == TransportJourneySegmentType.transfer) {
        final TransportRouteMapPoint target = _findNextTarget(
          recommendation: recommendation,
          busSegments: busSegments,
          currentIndex: index,
          currentPoint: currentPoint,
          destination: destination,
        );

        if (_distanceKm(currentPoint, target) > _samePointToleranceKm) {
          sections.add(
            await _buildWalkingSection(
              start: currentPoint,
              end: target,
              title: segment.title,
              subtitle: segment.subtitle,
              sourceSegmentIndex: index,
            ),
          );
        }

        currentPoint = target;

        continue;
      }

      if (segment.type == TransportJourneySegmentType.cycling) {
        if (_distanceKm(currentPoint, destination) > _samePointToleranceKm) {
          sections.add(
            await _buildCyclingSection(
              start: currentPoint,
              end: destination,
              title: segment.title,
              subtitle: segment.subtitle,
              sourceSegmentIndex: index,
            ),
          );
        }

        currentPoint = destination;
      }
    }

    if (_distanceKm(currentPoint, destination) > _samePointToleranceKm) {
      if (recommendation.mode == TransportRecommendationMode.cycling) {
        sections.add(
          await _buildCyclingSection(
            start: currentPoint,
            end: destination,
            title: 'Cycle to destination',
            subtitle: destinationName,
            sourceSegmentIndex: recommendation.segments.length,
          ),
        );
      } else {
        sections.add(
          await _buildWalkingSection(
            start: currentPoint,
            end: destination,
            title: 'Walk to destination',
            subtitle: destinationName,
            sourceSegmentIndex: recommendation.segments.length,
          ),
        );
      }
    }

    return TransportRouteMapData(sections: sections, markers: markers);
  }

  Future<List<_ResolvedBusSegment>> _resolveBusSegments(
    TransportRecommendationModel recommendation,
  ) async {
    final List<_ResolvedBusSegment> result = [];

    for (final TransportJourneySegmentModel segment
        in recommendation.segments) {
      if (segment.type != TransportJourneySegmentType.publicTransport ||
          _isFerrySegment(segment)) {
        result.add(const _ResolvedBusSegment());

        continue;
      }

      result.add(
        _ResolvedBusSegment(bus: await _buildBusRoute(segment: segment)),
      );
    }

    return result;
  }

  Future<_BusRoute?> _buildBusRoute({
    required TransportJourneySegmentModel segment,
  }) async {
    final String? boardingStopId = segment.boardingStopId;

    final String? alightingStopId = segment.alightingStopId;

    if (boardingStopId == null || alightingStopId == null) {
      return null;
    }

    final TransportGtfsStop? boardingStop = gtfsService.getStopById(
      boardingStopId,
    );

    final TransportGtfsStop? alightingStop = gtfsService.getStopById(
      alightingStopId,
    );

    if (boardingStop == null || alightingStop == null) {
      return null;
    }

    TransportGtfsTrip? trip;

    final String? tripId = segment.routeDirectionId;

    if (tripId != null && tripId.trim().isNotEmpty) {
      final TransportGtfsTrip? candidate = gtfsService.getTripById(tripId);

      if (candidate != null &&
          _tripContainsStopsInOrder(
            tripId: candidate.tripId,
            boardingStopId: boardingStop.stopId,
            alightingStopId: alightingStop.stopId,
          )) {
        trip = candidate;
      }
    }

    trip ??= _findMatchingTrip(
      segment: segment,
      boardingStop: boardingStop,
      alightingStop: alightingStop,
    );

    if (trip == null) {
      return null;
    }

    final _BusRoute? shapeRoute = await _buildShapeGuidedBusRoute(
      trip: trip,
      boardingStop: boardingStop,
      alightingStop: alightingStop,
    );

    if (shapeRoute != null) {
      return shapeRoute;
    }

    return _buildStopGuidedBusRoute(
      trip: trip,
      boardingStop: boardingStop,
      alightingStop: alightingStop,
    );
  }

  Future<_BusRoute?> _buildShapeGuidedBusRoute({
    required TransportGtfsTrip trip,
    required TransportGtfsStop boardingStop,
    required TransportGtfsStop alightingStop,
  }) async {
    final String? shapeId = trip.shapeId;

    if (shapeId == null || shapeId.trim().isEmpty) {
      return null;
    }

    final List<TransportGtfsShapePoint> shape = gtfsService.getShapePoints(
      shapeId,
    );

    if (shape.length < 2) {
      return null;
    }

    final List<TransportGtfsShapePoint> clippedShape = _clipShapeBetweenStops(
      shapePoints: shape,
      boardingStop: boardingStop,
      alightingStop: alightingStop,
    );

    if (clippedShape.length < 2) {
      return null;
    }

    final List<RoadRoutePoint> guidePoints = _prepareShapeGuidePoints(
      clippedShape,
    );

    if (guidePoints.length < 2) {
      return null;
    }

    try {
      final RoadRouteModel roadRoute = await routingService
          .getDrivingRouteThroughPoints(waypoints: guidePoints);

      final List<TransportRouteMapPoint> roadPoints = _roadPointsToMapPoints(
        roadRoute.points,
      );

      if (roadPoints.length < 2) {
        return null;
      }

      final _RoadRouteClip? clippedRoad = _clipRoadRouteBetweenStops(
        roadPoints: roadPoints,
        boardingStop: boardingStop,
        alightingStop: alightingStop,
      );

      if (clippedRoad == null || clippedRoad.points.length < 2) {
        return null;
      }

      return _BusRoute(
        boardingStop: boardingStop,
        alightingStop: alightingStop,
        boardingPoint: clippedRoad.boardingPoint,
        alightingPoint: clippedRoad.alightingPoint,
        points: clippedRoad.points,
      );
    } catch (_) {
      final List<TransportRouteMapPoint> rawShape = clippedShape
          .map(
            (TransportGtfsShapePoint point) => TransportRouteMapPoint(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
          )
          .toList();

      final _RoadRouteClip? clipped = _clipRoadRouteBetweenStops(
        roadPoints: rawShape,
        boardingStop: boardingStop,
        alightingStop: alightingStop,
      );

      if (clipped == null) {
        return null;
      }

      return _BusRoute(
        boardingStop: boardingStop,
        alightingStop: alightingStop,
        boardingPoint: clipped.boardingPoint,
        alightingPoint: clipped.alightingPoint,
        points: clipped.points,
      );
    }
  }

  Future<_BusRoute?> _buildStopGuidedBusRoute({
    required TransportGtfsTrip trip,
    required TransportGtfsStop boardingStop,
    required TransportGtfsStop alightingStop,
  }) async {
    final List<TransportGtfsStop> stops = _getTripStopsBetween(
      tripId: trip.tripId,
      boardingStopId: boardingStop.stopId,
      alightingStopId: alightingStop.stopId,
    );

    if (stops.length < 2) {
      return null;
    }

    final List<RoadRoutePoint> waypoints = _prepareStopGuidePoints(stops);

    if (waypoints.length < 2) {
      return null;
    }

    try {
      final RoadRouteModel roadRoute = await routingService
          .getDrivingRouteThroughPoints(waypoints: waypoints);

      final List<TransportRouteMapPoint> roadPoints = _roadPointsToMapPoints(
        roadRoute.points,
      );

      if (roadPoints.length < 2) {
        return null;
      }

      final _RoadRouteClip? clipped = _clipRoadRouteBetweenStops(
        roadPoints: roadPoints,
        boardingStop: boardingStop,
        alightingStop: alightingStop,
      );

      if (clipped == null) {
        return null;
      }

      return _BusRoute(
        boardingStop: boardingStop,
        alightingStop: alightingStop,
        boardingPoint: clipped.boardingPoint,
        alightingPoint: clipped.alightingPoint,
        points: clipped.points,
      );
    } catch (_) {
      return null;
    }
  }

  _RoadRouteClip? _clipRoadRouteBetweenStops({
    required List<TransportRouteMapPoint> roadPoints,
    required TransportGtfsStop boardingStop,
    required TransportGtfsStop alightingStop,
  }) {
    if (roadPoints.length < 2) {
      return null;
    }

    final List<int> boardingCandidates = _nearestRouteIndexes(
      points: roadPoints,
      latitude: boardingStop.latitude,
      longitude: boardingStop.longitude,
      count: _nearestPointCandidateCount,
    );

    final List<int> alightingCandidates = _nearestRouteIndexes(
      points: roadPoints,
      latitude: alightingStop.latitude,
      longitude: alightingStop.longitude,
      count: _nearestPointCandidateCount,
    );

    int? bestBoardingIndex;
    int? bestAlightingIndex;

    double bestScore = double.infinity;

    for (final int boardingIndex in boardingCandidates) {
      for (final int alightingIndex in alightingCandidates) {
        if (alightingIndex <= boardingIndex) {
          continue;
        }

        final double boardingDistance = _coordinateDistanceKm(
          boardingStop.latitude,
          boardingStop.longitude,
          roadPoints[boardingIndex].latitude,
          roadPoints[boardingIndex].longitude,
        );

        final double alightingDistance = _coordinateDistanceKm(
          alightingStop.latitude,
          alightingStop.longitude,
          roadPoints[alightingIndex].latitude,
          roadPoints[alightingIndex].longitude,
        );

        final double startPenalty = boardingIndex / roadPoints.length * 0.01;

        final double endPenalty =
            (roadPoints.length - 1 - alightingIndex) / roadPoints.length * 0.01;

        final double score =
            boardingDistance + alightingDistance + startPenalty + endPenalty;

        if (score < bestScore) {
          bestScore = score;

          bestBoardingIndex = boardingIndex;

          bestAlightingIndex = alightingIndex;
        }
      }
    }

    if (bestBoardingIndex == null || bestAlightingIndex == null) {
      return null;
    }

    final List<TransportRouteMapPoint> result = roadPoints.sublist(
      bestBoardingIndex,
      bestAlightingIndex + 1,
    );

    if (result.length < 2) {
      return null;
    }

    return _RoadRouteClip(
      boardingPoint: result.first,
      alightingPoint: result.last,
      points: result,
    );
  }

  List<int> _nearestRouteIndexes({
    required List<TransportRouteMapPoint> points,
    required double latitude,
    required double longitude,
    required int count,
  }) {
    final List<_RoutePointDistance> distances = [];

    for (int index = 0; index < points.length; index++) {
      final TransportRouteMapPoint point = points[index];

      distances.add(
        _RoutePointDistance(
          index: index,
          distanceKm: _coordinateDistanceKm(
            latitude,
            longitude,
            point.latitude,
            point.longitude,
          ),
        ),
      );
    }

    distances.sort(
      (_RoutePointDistance first, _RoutePointDistance second) =>
          first.distanceKm.compareTo(second.distanceKm),
    );

    final int maximum = math.min(count, distances.length);

    return distances
        .take(maximum)
        .map((_RoutePointDistance value) => value.index)
        .toList();
  }

  List<TransportGtfsShapePoint> _clipShapeBetweenStops({
    required List<TransportGtfsShapePoint> shapePoints,
    required TransportGtfsStop boardingStop,
    required TransportGtfsStop alightingStop,
  }) {
    if (shapePoints.length < 2) {
      return [];
    }

    final List<int> boardingCandidates = _nearestShapeIndexes(
      shapePoints: shapePoints,
      latitude: boardingStop.latitude,
      longitude: boardingStop.longitude,
      count: 12,
    );

    final List<int> alightingCandidates = _nearestShapeIndexes(
      shapePoints: shapePoints,
      latitude: alightingStop.latitude,
      longitude: alightingStop.longitude,
      count: 12,
    );

    int? boardingIndex;
    int? alightingIndex;

    double bestScore = double.infinity;

    for (final int first in boardingCandidates) {
      for (final int second in alightingCandidates) {
        if (second <= first) {
          continue;
        }

        final TransportGtfsShapePoint boardPoint = shapePoints[first];

        final TransportGtfsShapePoint alightPoint = shapePoints[second];

        final double score =
            _coordinateDistanceKm(
              boardingStop.latitude,
              boardingStop.longitude,
              boardPoint.latitude,
              boardPoint.longitude,
            ) +
            _coordinateDistanceKm(
              alightingStop.latitude,
              alightingStop.longitude,
              alightPoint.latitude,
              alightPoint.longitude,
            );

        if (score < bestScore) {
          bestScore = score;

          boardingIndex = first;

          alightingIndex = second;
        }
      }
    }

    if (boardingIndex == null || alightingIndex == null) {
      return [];
    }

    return shapePoints.sublist(boardingIndex, alightingIndex + 1);
  }

  List<int> _nearestShapeIndexes({
    required List<TransportGtfsShapePoint> shapePoints,
    required double latitude,
    required double longitude,
    required int count,
  }) {
    final List<_ShapePointDistance> distances = [];

    for (int index = 0; index < shapePoints.length; index++) {
      final TransportGtfsShapePoint point = shapePoints[index];

      distances.add(
        _ShapePointDistance(
          index: index,
          distanceKm: _coordinateDistanceKm(
            latitude,
            longitude,
            point.latitude,
            point.longitude,
          ),
        ),
      );
    }

    distances.sort(
      (_ShapePointDistance first, _ShapePointDistance second) =>
          first.distanceKm.compareTo(second.distanceKm),
    );

    final int maximum = math.min(count, distances.length);

    return distances
        .take(maximum)
        .map((_ShapePointDistance value) => value.index)
        .toList();
  }

  List<RoadRoutePoint> _prepareShapeGuidePoints(
    List<TransportGtfsShapePoint> shape,
  ) {
    if (shape.length <= _maxBusGuidePoints) {
      return shape
          .map(
            (TransportGtfsShapePoint point) => RoadRoutePoint(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
          )
          .toList();
    }

    final List<RoadRoutePoint> result = [];

    final double step = (shape.length - 1) / (_maxBusGuidePoints - 1);

    int previousIndex = -1;

    for (int i = 0; i < _maxBusGuidePoints; i++) {
      int index = (i * step).round();

      if (index >= shape.length) {
        index = shape.length - 1;
      }

      if (index == previousIndex) {
        continue;
      }

      previousIndex = index;

      final TransportGtfsShapePoint point = shape[index];

      result.add(
        RoadRoutePoint(latitude: point.latitude, longitude: point.longitude),
      );
    }

    return result;
  }

  List<RoadRoutePoint> _prepareStopGuidePoints(List<TransportGtfsStop> stops) {
    if (stops.length <= _maxBusGuidePoints) {
      return stops
          .map(
            (TransportGtfsStop stop) => RoadRoutePoint(
              latitude: stop.latitude,
              longitude: stop.longitude,
            ),
          )
          .toList();
    }

    final List<RoadRoutePoint> result = [];

    final double step = (stops.length - 1) / (_maxBusGuidePoints - 1);

    int previousIndex = -1;

    for (int i = 0; i < _maxBusGuidePoints; i++) {
      int index = (i * step).round();

      if (index >= stops.length) {
        index = stops.length - 1;
      }

      if (index == previousIndex) {
        continue;
      }

      previousIndex = index;

      final TransportGtfsStop stop = stops[index];

      result.add(
        RoadRoutePoint(latitude: stop.latitude, longitude: stop.longitude),
      );
    }

    return result;
  }

  List<TransportRouteMapPoint> _roadPointsToMapPoints(
    List<RoadRoutePoint> points,
  ) {
    return points
        .map(
          (RoadRoutePoint point) => TransportRouteMapPoint(
            latitude: point.latitude,
            longitude: point.longitude,
          ),
        )
        .toList();
  }

  void _alignSameStopTransfers(
    TransportRecommendationModel recommendation,
    List<_ResolvedBusSegment> busSegments,
  ) {
    for (int index = 0; index < recommendation.segments.length; index++) {
      final _BusRoute? currentBus = busSegments[index].bus;

      if (currentBus == null) {
        continue;
      }

      int? nextBusIndex;

      for (
        int nextIndex = index + 1;
        nextIndex < recommendation.segments.length;
        nextIndex++
      ) {
        final TransportJourneySegmentModel next =
            recommendation.segments[nextIndex];

        if (next.type == TransportJourneySegmentType.publicTransport) {
          if (!_isFerrySegment(next)) {
            nextBusIndex = nextIndex;
          }

          break;
        }

        if (next.type == TransportJourneySegmentType.walking ||
            next.type == TransportJourneySegmentType.transfer) {
          continue;
        }

        break;
      }

      if (nextBusIndex == null) {
        continue;
      }

      final _BusRoute? nextBus = busSegments[nextBusIndex].bus;

      if (nextBus == null) {
        continue;
      }

      if (currentBus.alightingStop.stopId != nextBus.boardingStop.stopId) {
        continue;
      }

      final double gap = _distanceKm(
        currentBus.alightingPoint,
        nextBus.boardingPoint,
      );

      if (gap > 0.03) {
        continue;
      }

      final TransportRouteMapPoint sharedPoint = TransportRouteMapPoint(
        latitude:
            (currentBus.alightingPoint.latitude +
                nextBus.boardingPoint.latitude) /
            2,
        longitude:
            (currentBus.alightingPoint.longitude +
                nextBus.boardingPoint.longitude) /
            2,
      );

      final List<TransportRouteMapPoint> currentPoints =
          List<TransportRouteMapPoint>.from(currentBus.points);

      final List<TransportRouteMapPoint> nextPoints =
          List<TransportRouteMapPoint>.from(nextBus.points);

      if (currentPoints.isNotEmpty) {
        currentPoints[currentPoints.length - 1] = sharedPoint;
      }

      if (nextPoints.isNotEmpty) {
        nextPoints[0] = sharedPoint;
      }

      busSegments[index] = _ResolvedBusSegment(
        bus: _BusRoute(
          boardingStop: currentBus.boardingStop,
          alightingStop: currentBus.alightingStop,
          boardingPoint: currentBus.boardingPoint,
          alightingPoint: sharedPoint,
          points: currentPoints,
        ),
      );

      busSegments[nextBusIndex] = _ResolvedBusSegment(
        bus: _BusRoute(
          boardingStop: nextBus.boardingStop,
          alightingStop: nextBus.alightingStop,
          boardingPoint: sharedPoint,
          alightingPoint: nextBus.alightingPoint,
          points: nextPoints,
        ),
      );
    }
  }

  TransportGtfsTrip? _findMatchingTrip({
    required TransportJourneySegmentModel segment,
    required TransportGtfsStop boardingStop,
    required TransportGtfsStop alightingStop,
  }) {
    final String wantedRoute = _normaliseServiceNumber(segment.serviceNumber);

    final List<TransportGtfsStopTime> boardings = gtfsService
        .getStopTimesForStop(boardingStop.stopId);

    for (final TransportGtfsStopTime boarding in boardings) {
      final TransportGtfsTrip? trip = gtfsService.getTripById(boarding.tripId);

      if (trip == null) {
        continue;
      }

      final TransportGtfsRoute? route = gtfsService.getRouteById(trip.routeId);

      if (route == null) {
        continue;
      }

      if (wantedRoute.isNotEmpty &&
          _normaliseServiceNumber(route.displayName) != wantedRoute) {
        continue;
      }

      final TransportGtfsStopTime? alighting = gtfsService.findStopTimeInTrip(
        tripId: trip.tripId,
        stopId: alightingStop.stopId,
        afterSequence: boarding.stopSequence,
      );

      if (alighting != null) {
        return trip;
      }
    }

    return null;
  }

  List<TransportGtfsStop> _getTripStopsBetween({
    required String tripId,
    required String boardingStopId,
    required String alightingStopId,
  }) {
    final List<TransportGtfsStopTime> stopTimes = gtfsService
        .getStopTimesForTrip(tripId);

    int? boardingSequence;
    int? alightingSequence;

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (boardingSequence == null && stopTime.stopId == boardingStopId) {
        boardingSequence = stopTime.stopSequence;

        continue;
      }

      if (boardingSequence != null &&
          stopTime.stopId == alightingStopId &&
          stopTime.stopSequence > boardingSequence) {
        alightingSequence = stopTime.stopSequence;

        break;
      }
    }

    if (boardingSequence == null || alightingSequence == null) {
      return [];
    }

    final List<TransportGtfsStop> result = [];

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopSequence < boardingSequence) {
        continue;
      }

      if (stopTime.stopSequence > alightingSequence) {
        break;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(stopTime.stopId);

      if (stop != null) {
        result.add(stop);
      }
    }

    return result;
  }

  bool _tripContainsStopsInOrder({
    required String tripId,
    required String boardingStopId,
    required String alightingStopId,
  }) {
    final TransportGtfsStopTime? boarding = gtfsService.findStopTimeInTrip(
      tripId: tripId,
      stopId: boardingStopId,
    );

    if (boarding == null) {
      return false;
    }

    return gtfsService.findStopTimeInTrip(
          tripId: tripId,
          stopId: alightingStopId,
          afterSequence: boarding.stopSequence,
        ) !=
        null;
  }

  Future<TransportRouteMapSection> _buildWalkingSection({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
    required String title,
    required String subtitle,
    required int sourceSegmentIndex,
  }) async {
    final List<TransportRouteMapPoint> points = await _getWalkingGeometry(
      start: start,
      end: end,
    );

    return TransportRouteMapSection(
      type: TransportRouteMapSectionType.walking,
      title: title,
      subtitle: subtitle,
      sourceSegmentIndex: sourceSegmentIndex,
      points: points,
    );
  }

  Future<List<TransportRouteMapPoint>> _getWalkingGeometry({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
  }) async {
    if (_distanceKm(start, end) <= _samePointToleranceKm) {
      return [start, end];
    }

    try {
      final RoadRouteModel route = await routingService.getWalkingRoute(
        originLatitude: start.latitude,
        originLongitude: start.longitude,
        destinationLatitude: end.latitude,
        destinationLongitude: end.longitude,
      );

      final List<TransportRouteMapPoint> points = _roadPointsToMapPoints(
        route.points,
      );

      if (points.length < 2) {
        return [start, end];
      }

      if (_distanceKm(points.first, start) <= _walkingEndpointToleranceKm) {
        points[0] = start;
      }

      if (_distanceKm(points.last, end) <= _walkingEndpointToleranceKm) {
        points[points.length - 1] = end;
      }

      return points;
    } catch (_) {
      return [start, end];
    }
  }

  Future<TransportRouteMapSection> _buildCyclingSection({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
    required String title,
    required String subtitle,
    required int sourceSegmentIndex,
  }) async {
    final List<TransportRouteMapPoint> points = await _getCyclingGeometry(
      start: start,
      end: end,
    );

    return TransportRouteMapSection(
      type: TransportRouteMapSectionType.walking,
      title: title,
      subtitle: subtitle,
      sourceSegmentIndex: sourceSegmentIndex,
      points: points,
    );
  }

  Future<List<TransportRouteMapPoint>> _getCyclingGeometry({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
  }) async {
    try {
      final RoadRouteModel route = await routingService.getCyclingRoute(
        originLatitude: start.latitude,
        originLongitude: start.longitude,
        destinationLatitude: end.latitude,
        destinationLongitude: end.longitude,
      );

      final List<TransportRouteMapPoint> points = _roadPointsToMapPoints(
        route.points,
      );

      if (points.length < 2) {
        return [start, end];
      }

      if (_distanceKm(points.first, start) <= _walkingEndpointToleranceKm) {
        points[0] = start;
      }

      if (_distanceKm(points.last, end) <= _walkingEndpointToleranceKm) {
        points[points.length - 1] = end;
      }

      return points;
    } catch (_) {
      return [start, end];
    }
  }

  TransportRouteMapPoint _findNextTarget({
    required TransportRecommendationModel recommendation,
    required List<_ResolvedBusSegment> busSegments,
    required int currentIndex,
    required TransportRouteMapPoint currentPoint,
    required TransportRouteMapPoint destination,
  }) {
    for (
      int index = currentIndex + 1;
      index < recommendation.segments.length;
      index++
    ) {
      final TransportJourneySegmentModel next = recommendation.segments[index];

      if (next.type != TransportJourneySegmentType.publicTransport) {
        continue;
      }

      if (_isFerrySegment(next)) {
        return _resolveFerryRoute(
          currentPoint: currentPoint,
          segment: next,
        ).boardingPoint;
      }

      final _BusRoute? bus = busSegments[index].bus;

      if (bus != null) {
        return bus.boardingPoint;
      }
    }

    return destination;
  }

  void _addBusStopMarker({
    required List<TransportRouteMapMarker> markers,
    required Set<String> addedBusStopIds,
    required TransportGtfsStop stop,
    required TransportRouteMapPoint point,
  }) {
    if (addedBusStopIds.contains(stop.stopId)) {
      return;
    }

    addedBusStopIds.add(stop.stopId);

    markers.add(
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.busStop,
        title: stop.stopName,
        point: point,
      ),
    );
  }

  bool _isFerrySegment(TransportJourneySegmentModel segment) {
    final String service = segment.serviceNumber?.trim().toLowerCase() ?? '';

    final String title = segment.title.trim().toLowerCase();

    return service == 'ferry' || title.contains('ferry');
  }

  _FerryRoute _resolveFerryRoute({
    required TransportRouteMapPoint currentPoint,
    required TransportJourneySegmentModel segment,
  }) {
    const TransportRouteMapPoint island = TransportRouteMapPoint(
      latitude: _islandFerryLatitude,
      longitude: _islandFerryLongitude,
    );

    const TransportRouteMapPoint mainland = TransportRouteMapPoint(
      latitude: _mainlandFerryLatitude,
      longitude: _mainlandFerryLongitude,
    );

    final String direction = segment.routeDirectionId ?? '';

    if (direction == 'ferry_island_mainland') {
      return const _FerryRoute(
        boardingPoint: island,
        alightingPoint: mainland,
        boardingName: 'Raja Tun Uda Ferry Terminal',
        alightingName: 'Sultan Abdul Halim Ferry Terminal',
      );
    }

    if (direction == 'ferry_mainland_island') {
      return const _FerryRoute(
        boardingPoint: mainland,
        alightingPoint: island,
        boardingName: 'Sultan Abdul Halim Ferry Terminal',
        alightingName: 'Raja Tun Uda Ferry Terminal',
      );
    }

    final double islandDistance = _distanceKm(currentPoint, island);

    final double mainlandDistance = _distanceKm(currentPoint, mainland);

    if (islandDistance <= mainlandDistance) {
      return const _FerryRoute(
        boardingPoint: island,
        alightingPoint: mainland,
        boardingName: 'Raja Tun Uda Ferry Terminal',
        alightingName: 'Sultan Abdul Halim Ferry Terminal',
      );
    }

    return const _FerryRoute(
      boardingPoint: mainland,
      alightingPoint: island,
      boardingName: 'Sultan Abdul Halim Ferry Terminal',
      alightingName: 'Raja Tun Uda Ferry Terminal',
    );
  }

  String _normaliseServiceNumber(String? value) {
    return value?.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '') ?? '';
  }

  double _distanceKm(
    TransportRouteMapPoint first,
    TransportRouteMapPoint second,
  ) {
    return _coordinateDistanceKm(
      first.latitude,
      first.longitude,
      second.latitude,
      second.longitude,
    );
  }

  double _coordinateDistanceKm(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    const double radiusKm = 6371.0;

    final double lat1 = latitude1 * math.pi / 180.0;

    final double lat2 = latitude2 * math.pi / 180.0;

    final double dLat = (latitude2 - latitude1) * math.pi / 180.0;

    final double dLon = (longitude2 - longitude1) * math.pi / 180.0;

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return radiusKm * c;
  }
}

class _ResolvedBusSegment {
  final _BusRoute? bus;

  const _ResolvedBusSegment({this.bus});
}

class _BusRoute {
  final TransportGtfsStop boardingStop;
  final TransportGtfsStop alightingStop;

  final TransportRouteMapPoint boardingPoint;
  final TransportRouteMapPoint alightingPoint;

  final List<TransportRouteMapPoint> points;

  const _BusRoute({
    required this.boardingStop,
    required this.alightingStop,
    required this.boardingPoint,
    required this.alightingPoint,
    required this.points,
  });
}

class _RoadRouteClip {
  final TransportRouteMapPoint boardingPoint;
  final TransportRouteMapPoint alightingPoint;

  final List<TransportRouteMapPoint> points;

  const _RoadRouteClip({
    required this.boardingPoint,
    required this.alightingPoint,
    required this.points,
  });
}

class _FerryRoute {
  final TransportRouteMapPoint boardingPoint;
  final TransportRouteMapPoint alightingPoint;

  final String boardingName;
  final String alightingName;

  const _FerryRoute({
    required this.boardingPoint,
    required this.alightingPoint,
    required this.boardingName,
    required this.alightingName,
  });
}

class _RoutePointDistance {
  final int index;
  final double distanceKm;

  const _RoutePointDistance({required this.index, required this.distanceKm});
}

class _ShapePointDistance {
  final int index;
  final double distanceKm;

  const _ShapePointDistance({required this.index, required this.distanceKm});
}
