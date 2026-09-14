import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_gtfs_model.dart';
import '../models/transport_recommendation_model.dart';
import 'transport_fare_service.dart';
import 'transport_gtfs_service.dart';
import 'transport_routing_service.dart';

class TransportJourneyService {
  static const int _maxSearchStates = 180;
  static const int _maxJourneyResults = 8;
  static const int _maxSegments = 8;

  static const double _maxJourneyMinutes = 240.0;

  static const double _originBusConnectorKm = 2.0;
  static const double _originLinkBikeConnectorKm = 4.0;
  static const double _transferConnectorKm = 0.8;

  static const double _maxFinalWalkingKm = 2.5;
  static const double _directLinkBikeFinalWalkKm = 3.0;

  static const double _walkingSpeedKmH = 4.8;
  static const double _walkingDistanceFactor = 1.15;

  static const double _estimatedCyclingSpeedKmH = 15.0;
  static const double _cyclingDistanceFactor = 1.12;

  static const int _busStopCandidateLimit = 4;
  static const int _nextBusCandidateLimit = 6;
  static const int _busTransferStopCandidateLimit = 3;

  static const double _maxBusWaitMinutes = 90.0;

  static const int _linkBikePickupLimit = 3;
  static const int _linkBikeDropOffLimit = 2;

  static const int _directLinkBikePickupLimit = 4;
  static const int _directLinkBikeDropOffLimit = 4;

  static const double _minimumUsefulCyclingKm = 0.3;
  static const double _maximumUsefulCyclingKm = 25.0;

  static const int _boardingBufferSeconds = 60;

  static const double _minimumTransferImprovementMinutes = 12.0;
  static const double _minimumMixedModeImprovementMinutes = 8.0;

  static const double _ferryFare = 2.0;
  static const double _ferryTravelMinutes = 15.0;
  static const double _ferryWaitMinutes = 15.0;

  static const double _islandFerryLatitude = 5.4144453;
  static const double _islandFerryLongitude = 100.3420128;

  static const double _mainlandFerryLatitude = 5.3948602;
  static const double _mainlandFerryLongitude = 100.3653495;

  static const String _islandFerryName = 'Raja Tun Uda Ferry Terminal';

  static const String _mainlandFerryName = 'Sultan Abdul Halim Ferry Terminal';

  final SupabaseClient _client;

  late final TransportGtfsService gtfsService;
  late final TransportFareService fareService;
  late final TransportRoutingService routingService;

  List<_LinkBikeStation>? _linkBikeStations;

  final Map<String, List<TransportGtfsStopTime>> _tripStopTimesCache = {};
  final Map<String, double> _tripDistanceCache = {};
  final Map<String, int> _routeOptionCountCache = {};

  TransportJourneyService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client {
    gtfsService = TransportGtfsService();

    fareService = TransportFareService(client: _client);

    routingService = TransportRoutingService();
  }

  Future<List<TransportJourneyModel>> findJourneys({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
  }) async {
    final Future<List<_LinkBikeStation>> linkBikeStationsFuture =
    _loadLinkBikeStations();

    await Future.wait<void>([
      gtfsService.ensureLoaded(),
      fareService.load(),
    ]);

    final List<_LinkBikeStation> linkBikeStations =
    await linkBikeStationsFuture;

    final List<TransportJourneyModel> completedJourneys = [];

    final Future<TransportJourneyModel?> directLinkBikeFuture =
    _findDirectLinkBikeJourney(
      stations: linkBikeStations,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
      departureTime: departureTime,
    );

    final Future<TransportJourneyModel?> walkingFuture =
    _findDirectWalkingJourney(
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
      departureTime: departureTime,
    );

    final _JourneyState originState = _JourneyState(
      nodeKey: 'origin',
      latitude: originLatitude,
      longitude: originLongitude,
      currentTime: departureTime,
      segments: const [],
      usedLinkBike: false,
      usedFerry: false,
      usedBusRouteIds: const <String>{},
      visitedNodeKeys: const <String>{'origin'},
      isOrigin: true,
      searchScore: 0,
    );

    final List<_JourneyState> frontier = [originState];

    final Map<String, double> bestArrivalByState = {};

    int processedStates = 0;

    while (frontier.isNotEmpty && processedStates < _maxSearchStates) {
      frontier.sort((_JourneyState first, _JourneyState second) {
        return first.searchScore.compareTo(second.searchScore);
      });

      final _JourneyState state = frontier.removeAt(0);

      processedStates++;

      if (state.segments.length > _maxSegments) {
        continue;
      }

      final double elapsedMinutes =
          state.currentTime.difference(departureTime).inSeconds / 60.0;

      if (elapsedMinutes > _maxJourneyMinutes) {
        continue;
      }

      _tryCompleteNonBusJourney(
        state: state,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        originalDepartureTime: departureTime,
        output: completedJourneys,
      );

      _expandBus(
        state: state,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        originalDepartureTime: departureTime,
        output: completedJourneys,
        frontier: frontier,
        bestArrivalByState: bestArrivalByState,
      );

      _expandLinkBike(
        state: state,
        stations: linkBikeStations,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        originalDepartureTime: departureTime,
        frontier: frontier,
        bestArrivalByState: bestArrivalByState,
      );

      _expandFerry(
        state: state,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        originalDepartureTime: departureTime,
        frontier: frontier,
        bestArrivalByState: bestArrivalByState,
      );

      if (frontier.length > 120) {
        frontier.sort((_JourneyState first, _JourneyState second) {
          return first.searchScore.compareTo(second.searchScore);
        });

        frontier.removeRange(120, frontier.length);
      }
    }

    try {
      final TransportJourneyModel? directLinkBike = await directLinkBikeFuture;

      if (directLinkBike != null) {
        completedJourneys.add(directLinkBike);
      }
    } catch (_) {}

    try {
      final TransportJourneyModel? walking = await walkingFuture;

      if (walking != null) {
        completedJourneys.add(walking);
      }
    } catch (_) {}

    return _buildUserFacingResults(
      journeys: completedJourneys,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );
  }

  void _expandBus({
    required _JourneyState state,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime originalDepartureTime,
    required List<TransportJourneyModel> output,
    required List<_JourneyState> frontier,
    required Map<String, double> bestArrivalByState,
  }) {
    final double connectorLimit = state.isOrigin
        ? _originBusConnectorKm
        : _transferConnectorKm;

    final List<TransportGtfsNearbyStop> nearbyStops = gtfsService
        .findNearbyStops(
      latitude: state.latitude,
      longitude: state.longitude,
      radiusKm: connectorLimit,
      limit: _busStopCandidateLimit,
    );

    for (final TransportGtfsNearbyStop nearby in nearbyStops) {
      final double walkingDistance = nearby.distanceKm * _walkingDistanceFactor;

      if (walkingDistance > connectorLimit) {
        continue;
      }

      final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

      final DateTime readyAtStop = state.currentTime.add(
        Duration(seconds: (walkingMinutes * 60).round()),
      );

      final DateTime earliestBoarding = readyAtStop.add(
        const Duration(seconds: _boardingBufferSeconds),
      );

      final List<TransportGtfsScheduledTrip> nextTrips = gtfsService
          .findNextTripsAtStop(
        stopId: nearby.stop.stopId,
        earliestTime: earliestBoarding,
        excludeRouteIds: state.usedBusRouteIds,
        limit: _nextBusCandidateLimit,
        maxWaitMinutes: _maxBusWaitMinutes,
      );

      for (final TransportGtfsScheduledTrip scheduled in nextTrips) {
        if (!_tripMakesUsefulProgress(
          scheduled: scheduled,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        )) {
          continue;
        }

        final _BusDestinationCandidate? directCandidate =
        _findBestDestinationStopForTrip(
          scheduled: scheduled,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        );

        if (directCandidate != null) {
          final TransportJourneyModel? completed = _createCompletedBusJourney(
            state: state,
            boardingStop: nearby.stop,
            scheduled: scheduled,
            readyAtStop: readyAtStop,
            accessWalkingDistanceKm: walkingDistance,
            accessWalkingMinutes: walkingMinutes,
            destinationCandidate: directCandidate,
            originalDepartureTime: originalDepartureTime,
          );

          if (completed != null) {
            output.add(completed);
          }
        }

        final List<_BusTransferCandidate> transferCandidates =
        _selectTransferStops(
          scheduled: scheduled,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        );

        for (final _BusTransferCandidate transfer in transferCandidates) {
          final String nextNodeKey = 'bus:${transfer.stop.stopId}';

          if (state.visitedNodeKeys.contains(nextNodeKey)) {
            continue;
          }

          final double busDistance = _tripDistanceKm(
            tripId: scheduled.trip.tripId,
            boardingSequence: scheduled.boardingStopTime.stopSequence,
            alightingSequence: transfer.stopTime.stopSequence,
          );

          if (busDistance <= 0) {
            continue;
          }

          final double busMinutes =
              transfer.arrivalTime
                  .difference(scheduled.departureTime)
                  .inSeconds /
                  60.0;

          if (busMinutes <= 0 || busMinutes > 240) {
            continue;
          }

          final double waitMinutes =
              scheduled.departureTime.difference(readyAtStop).inSeconds / 60.0;

          if (waitMinutes < 0 || waitMinutes > _maxBusWaitMinutes) {
            continue;
          }

          final double? fare = fareService.fareForDistance(
            distanceKm: busDistance,
            isFree: _isFreeRoute(scheduled.route),
          );

          final List<TransportJourneySegmentModel> newSegments =
          List<TransportJourneySegmentModel>.from(state.segments);

          _appendAccessWalkingSegment(
            segments: newSegments,
            state: state,
            stop: nearby.stop,
            distanceKm: walkingDistance,
            minutes: walkingMinutes,
            arrivalTime: readyAtStop,
          );

          newSegments.add(
            TransportJourneySegmentModel(
              type: TransportJourneySegmentType.publicTransport,
              title: 'Bus ${scheduled.route.displayName}',
              subtitle:
              '${nearby.stop.stopName} → '
                  '${transfer.stop.stopName}',
              routeDirectionId: scheduled.trip.tripId,
              serviceNumber: scheduled.route.displayName,
              boardingStopId: nearby.stop.stopId,
              boardingStopName: nearby.stop.stopName,
              alightingStopId: transfer.stop.stopId,
              alightingStopName: transfer.stop.stopName,
              distanceKm: busDistance,
              travelMinutes: busMinutes,
              waitMinutes: waitMinutes,
              cost: fare,
              startTime: readyAtStop,
              departureTime: scheduled.departureTime,
              arrivalTime: transfer.arrivalTime,
            ),
          );

          if (newSegments.length > _maxSegments) {
            continue;
          }

          final _JourneyState nextState = _JourneyState(
            nodeKey: nextNodeKey,
            latitude: transfer.stop.latitude,
            longitude: transfer.stop.longitude,
            currentTime: transfer.arrivalTime,
            segments: newSegments,
            usedLinkBike: state.usedLinkBike,
            usedFerry: state.usedFerry,
            usedBusRouteIds: {...state.usedBusRouteIds, scheduled.trip.routeId},
            visitedNodeKeys: {...state.visitedNodeKeys, nextNodeKey},
            isOrigin: false,
            searchScore: _stateScore(
              currentTime: transfer.arrivalTime,
              departureTime: originalDepartureTime,
              latitude: transfer.stop.latitude,
              longitude: transfer.stop.longitude,
              destinationLatitude: destinationLatitude,
              destinationLongitude: destinationLongitude,
              segmentCount: newSegments.length,
              transferCount: _transferCountForSegments(newSegments),
            ),
          );

          _pushState(nextState, frontier, bestArrivalByState);
        }
      }
    }
  }

  bool _tripMakesUsefulProgress({
    required TransportGtfsScheduledTrip scheduled,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    final TransportGtfsStop? boardingStop = gtfsService.getStopById(
      scheduled.boardingStopTime.stopId,
    );

    if (boardingStop == null) {
      return false;
    }

    final double boardingDistance = _distanceKm(
      boardingStop.latitude,
      boardingStop.longitude,
      destinationLatitude,
      destinationLongitude,
    );

    double bestDownstreamDistance = double.infinity;

    final List<TransportGtfsStopTime> stopTimes =
    _stopTimesForTrip(scheduled.trip.tripId);

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopSequence <= scheduled.boardingStopTime.stopSequence) {
        continue;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(stopTime.stopId);

      if (stop == null) {
        continue;
      }

      final double distance = _distanceKm(
        stop.latitude,
        stop.longitude,
        destinationLatitude,
        destinationLongitude,
      );

      if (distance < bestDownstreamDistance) {
        bestDownstreamDistance = distance;
      }
    }

    if (!bestDownstreamDistance.isFinite) {
      return false;
    }

    return bestDownstreamDistance < boardingDistance - 0.15;
  }

  _BusDestinationCandidate? _findBestDestinationStopForTrip({
    required TransportGtfsScheduledTrip scheduled,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    final List<TransportGtfsStopTime> stopTimes =
    _stopTimesForTrip(scheduled.trip.tripId);

    _BusDestinationCandidate? best;

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopSequence <= scheduled.boardingStopTime.stopSequence) {
        continue;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(stopTime.stopId);

      if (stop == null) {
        continue;
      }

      final DateTime? busArrival = gtfsService.dateTimeForStopTime(
        stopTime: stopTime,
        serviceDate: scheduled.serviceDate,
      );

      if (busArrival == null || !busArrival.isAfter(scheduled.departureTime)) {
        continue;
      }

      final double finalWalkingDistance =
          _distanceKm(
            stop.latitude,
            stop.longitude,
            destinationLatitude,
            destinationLongitude,
          ) *
              _walkingDistanceFactor;

      if (finalWalkingDistance > _maxFinalWalkingKm) {
        continue;
      }

      final double finalWalkingMinutes =
          finalWalkingDistance / _walkingSpeedKmH * 60.0;

      final DateTime destinationArrival = busArrival.add(
        Duration(seconds: (finalWalkingMinutes * 60).round()),
      );

      final double elapsedMinutes =
          destinationArrival.difference(scheduled.departureTime).inSeconds /
              60.0;

      final double score = elapsedMinutes + finalWalkingDistance * 3.0;

      final _BusDestinationCandidate candidate = _BusDestinationCandidate(
        stop: stop,
        stopTime: stopTime,
        busArrivalTime: busArrival,
        destinationArrivalTime: destinationArrival,
        finalWalkingDistanceKm: finalWalkingDistance,
        finalWalkingMinutes: finalWalkingMinutes,
        score: score,
      );

      if (best == null || candidate.score < best.score) {
        best = candidate;
      }
    }

    return best;
  }

  TransportJourneyModel? _createCompletedBusJourney({
    required _JourneyState state,
    required TransportGtfsStop boardingStop,
    required TransportGtfsScheduledTrip scheduled,
    required DateTime readyAtStop,
    required double accessWalkingDistanceKm,
    required double accessWalkingMinutes,
    required _BusDestinationCandidate destinationCandidate,
    required DateTime originalDepartureTime,
  }) {
    final double busDistance = _tripDistanceKm(
      tripId: scheduled.trip.tripId,
      boardingSequence: scheduled.boardingStopTime.stopSequence,
      alightingSequence: destinationCandidate.stopTime.stopSequence,
    );

    if (busDistance <= 0) {
      return null;
    }

    final double busMinutes =
        destinationCandidate.busArrivalTime
            .difference(scheduled.departureTime)
            .inSeconds /
            60.0;

    if (busMinutes <= 0 || busMinutes > 240) {
      return null;
    }

    final double waitMinutes =
        scheduled.departureTime.difference(readyAtStop).inSeconds / 60.0;

    if (waitMinutes < 0 || waitMinutes > _maxBusWaitMinutes) {
      return null;
    }

    final double? fare = fareService.fareForDistance(
      distanceKm: busDistance,
      isFree: _isFreeRoute(scheduled.route),
    );

    final List<TransportJourneySegmentModel> segments =
    List<TransportJourneySegmentModel>.from(state.segments);

    _appendAccessWalkingSegment(
      segments: segments,
      state: state,
      stop: boardingStop,
      distanceKm: accessWalkingDistanceKm,
      minutes: accessWalkingMinutes,
      arrivalTime: readyAtStop,
    );

    segments.add(
      TransportJourneySegmentModel(
        type: TransportJourneySegmentType.publicTransport,
        title: 'Bus ${scheduled.route.displayName}',
        subtitle:
        '${boardingStop.stopName} → '
            '${destinationCandidate.stop.stopName}',
        routeDirectionId: scheduled.trip.tripId,
        serviceNumber: scheduled.route.displayName,
        boardingStopId: boardingStop.stopId,
        boardingStopName: boardingStop.stopName,
        alightingStopId: destinationCandidate.stop.stopId,
        alightingStopName: destinationCandidate.stop.stopName,
        distanceKm: busDistance,
        travelMinutes: busMinutes,
        waitMinutes: waitMinutes,
        cost: fare,
        startTime: readyAtStop,
        departureTime: scheduled.departureTime,
        arrivalTime: destinationCandidate.busArrivalTime,
      ),
    );

    if (destinationCandidate.finalWalkingDistanceKm > 0.01) {
      segments.add(
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to destination',
          subtitle: 'From ${destinationCandidate.stop.stopName}',
          distanceKm: destinationCandidate.finalWalkingDistanceKm,
          travelMinutes: destinationCandidate.finalWalkingMinutes,
          cost: 0,
          startTime: destinationCandidate.busArrivalTime,
          departureTime: destinationCandidate.busArrivalTime,
          arrivalTime: destinationCandidate.destinationArrivalTime,
          boardingStopId: destinationCandidate.stop.stopId,
          boardingStopName: destinationCandidate.stop.stopName,
        ),
      );
    }

    return _createJourney(
      id:
      'bus_'
          '${_transportPatternForSegments(segments)}_'
          '${scheduled.departureTime.millisecondsSinceEpoch}',
      departureTime: originalDepartureTime,
      arrivalTime: destinationCandidate.destinationArrivalTime,
      segments: segments,
    );
  }

  List<_BusTransferCandidate> _selectTransferStops({
    required TransportGtfsScheduledTrip scheduled,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    final TransportGtfsStop? boardingStop = gtfsService.getStopById(
      scheduled.boardingStopTime.stopId,
    );

    if (boardingStop == null) {
      return [];
    }

    final double boardingDistance = _distanceKm(
      boardingStop.latitude,
      boardingStop.longitude,
      destinationLatitude,
      destinationLongitude,
    );

    final List<_BusTransferCandidate> candidates = [];

    final List<TransportGtfsStopTime> stopTimes =
    _stopTimesForTrip(scheduled.trip.tripId);

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopSequence <=
          scheduled.boardingStopTime.stopSequence + 1) {
        continue;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(stopTime.stopId);

      if (stop == null) {
        continue;
      }

      final DateTime? arrival = gtfsService.dateTimeForStopTime(
        stopTime: stopTime,
        serviceDate: scheduled.serviceDate,
      );

      if (arrival == null || !arrival.isAfter(scheduled.departureTime)) {
        continue;
      }

      final double destinationDistance = _distanceKm(
        stop.latitude,
        stop.longitude,
        destinationLatitude,
        destinationLongitude,
      );

      if (destinationDistance >= boardingDistance - 0.5) {
        continue;
      }

      final double finalWalkingDistance =
          destinationDistance * _walkingDistanceFactor;

      if (finalWalkingDistance <= _maxFinalWalkingKm) {
        continue;
      }

      final int routeOptions = _routeOptionCountAtStop(stop.stopId);

      final double rideMinutes =
          arrival.difference(scheduled.departureTime).inSeconds / 60.0;

      final double score =
          destinationDistance +
              rideMinutes * 0.015 -
              math.min(routeOptions, 6) * 0.12;

      candidates.add(
        _BusTransferCandidate(
          stop: stop,
          stopTime: stopTime,
          arrivalTime: arrival,
          score: score,
        ),
      );
    }

    candidates.sort((
        _BusTransferCandidate first,
        _BusTransferCandidate second,
        ) {
      return first.score.compareTo(second.score);
    });

    final List<_BusTransferCandidate> selected = [];

    for (final _BusTransferCandidate candidate in candidates) {
      final bool tooCloseToExisting = selected.any((
          _BusTransferCandidate existing,
          ) {
        return _distanceKm(
          existing.stop.latitude,
          existing.stop.longitude,
          candidate.stop.latitude,
          candidate.stop.longitude,
        ) <
            0.35;
      });

      if (tooCloseToExisting) {
        continue;
      }

      selected.add(candidate);

      if (selected.length >= _busTransferStopCandidateLimit) {
        break;
      }
    }

    return selected;
  }

  int _routeOptionCountAtStop(String stopId) {
    final int? cached = _routeOptionCountCache[stopId];

    if (cached != null) {
      return cached;
    }

    final Set<String> routeIds = {};

    final List<TransportGtfsStopTime> stopTimes = gtfsService
        .getStopTimesForStop(stopId);

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      final TransportGtfsTrip? trip = gtfsService.getTripById(stopTime.tripId);

      if (trip == null) {
        continue;
      }

      routeIds.add(trip.routeId);

      if (routeIds.length >= 8) {
        break;
      }
    }

    final int result = routeIds.length;

    _routeOptionCountCache[stopId] = result;

    return result;
  }

  void _appendAccessWalkingSegment({
    required List<TransportJourneySegmentModel> segments,
    required _JourneyState state,
    required TransportGtfsStop stop,
    required double distanceKm,
    required double minutes,
    required DateTime arrivalTime,
  }) {
    if (distanceKm <= 0.01) {
      return;
    }

    segments.add(
      TransportJourneySegmentModel(
        type: state.isOrigin
            ? TransportJourneySegmentType.walking
            : TransportJourneySegmentType.transfer,
        title: 'Walk to ${stop.stopName}',
        subtitle: state.isOrigin
            ? 'Walk to the boarding stop'
            : 'Walk to the next boarding stop',
        distanceKm: distanceKm,
        travelMinutes: minutes,
        cost: 0,
        startTime: state.currentTime,
        departureTime: state.currentTime,
        arrivalTime: arrivalTime,
        alightingStopId: stop.stopId,
        alightingStopName: stop.stopName,
      ),
    );
  }

  void _tryCompleteNonBusJourney({
    required _JourneyState state,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime originalDepartureTime,
    required List<TransportJourneyModel> output,
  }) {
    if (state.isOrigin || state.segments.isEmpty) {
      return;
    }

    final TransportJourneySegmentModel? lastTransport = _lastTransportSegment(
      state.segments,
    );

    if (lastTransport == null) {
      return;
    }

    if (lastTransport.type == TransportJourneySegmentType.publicTransport &&
        lastTransport.serviceNumber != 'Ferry') {
      return;
    }

    final double walkingDistance =
        _distanceKm(
          state.latitude,
          state.longitude,
          destinationLatitude,
          destinationLongitude,
        ) *
            _walkingDistanceFactor;

    if (walkingDistance > _maxFinalWalkingKm) {
      return;
    }

    final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

    final DateTime arrival = state.currentTime.add(
      Duration(seconds: (walkingMinutes * 60).round()),
    );

    final List<TransportJourneySegmentModel> segments =
    List<TransportJourneySegmentModel>.from(state.segments);

    if (walkingDistance > 0.01) {
      segments.add(
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to destination',
          subtitle: 'Continue to destination',
          distanceKm: walkingDistance,
          travelMinutes: walkingMinutes,
          cost: 0,
          startTime: state.currentTime,
          departureTime: state.currentTime,
          arrivalTime: arrival,
        ),
      );
    }

    output.add(
      _createJourney(
        id:
        'complete_'
            '${_transportPatternForSegments(segments)}_'
            '${arrival.millisecondsSinceEpoch}',
        departureTime: originalDepartureTime,
        arrivalTime: arrival,
        segments: segments,
      ),
    );
  }

  TransportJourneySegmentModel? _lastTransportSegment(
      List<TransportJourneySegmentModel> segments,
      ) {
    for (int index = segments.length - 1; index >= 0; index--) {
      final TransportJourneySegmentModel segment = segments[index];

      if (segment.type == TransportJourneySegmentType.publicTransport ||
          segment.type == TransportJourneySegmentType.cycling) {
        return segment;
      }
    }

    return null;
  }

  void _expandLinkBike({
    required _JourneyState state,
    required List<_LinkBikeStation> stations,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime originalDepartureTime,
    required List<_JourneyState> frontier,
    required Map<String, double> bestArrivalByState,
  }) {
    if (state.usedLinkBike || stations.length < 2) {
      return;
    }

    final double connectorLimit = state.isOrigin
        ? _originLinkBikeConnectorKm
        : _transferConnectorKm;

    final List<_StationDistance> pickups = [];

    for (final _LinkBikeStation station in stations) {
      final double distance = _distanceKm(
        state.latitude,
        state.longitude,
        station.latitude,
        station.longitude,
      );

      if (distance > connectorLimit) {
        continue;
      }

      pickups.add(_StationDistance(station: station, distanceKm: distance));
    }

    pickups.sort((_StationDistance first, _StationDistance second) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    for (final _StationDistance pickup in pickups.take(_linkBikePickupLimit)) {
      final double walkingDistance = pickup.distanceKm * _walkingDistanceFactor;

      final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

      final DateTime bikeStartTime = state.currentTime.add(
        Duration(seconds: (walkingMinutes * 60).round()),
      );

      final List<_LinkBikeStation> dropOffStations =
      _bestLinkBikeDropOffStations(
        stations: stations,
        pickupStation: pickup.station,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      for (final _LinkBikeStation dropOff in dropOffStations) {
        if (_sameLinkBikeStation(pickup.station, dropOff)) {
          continue;
        }

        final String nextNodeKey = 'linkbike:${_linkBikeStationKey(dropOff)}';

        if (state.visitedNodeKeys.contains(nextNodeKey)) {
          continue;
        }

        final double straightCycling = _distanceKm(
          pickup.station.latitude,
          pickup.station.longitude,
          dropOff.latitude,
          dropOff.longitude,
        );

        if (straightCycling < _minimumUsefulCyclingKm ||
            straightCycling > _maximumUsefulCyclingKm) {
          continue;
        }

        final double cyclingDistance = straightCycling * _cyclingDistanceFactor;

        final double cyclingMinutes =
            cyclingDistance / _estimatedCyclingSpeedKmH * 60.0;

        if (cyclingMinutes <= 0 || cyclingMinutes > 120) {
          continue;
        }

        final DateTime bikeArrivalTime = bikeStartTime.add(
          Duration(seconds: (cyclingMinutes * 60).round()),
        );

        final LinkBikeFareEstimate? linkBikeFare = fareService
            .calculateLinkBikeFare(
          cyclingMinutes: cyclingMinutes,
          includeAccessPass: true,
          passDays: 1,
        );

        final List<TransportJourneySegmentModel> newSegments =
        List<TransportJourneySegmentModel>.from(state.segments);

        if (walkingDistance > 0.01) {
          newSegments.add(
            TransportJourneySegmentModel(
              type: state.isOrigin
                  ? TransportJourneySegmentType.walking
                  : TransportJourneySegmentType.transfer,
              title: 'Walk to ${pickup.station.name}',
              subtitle: 'Walk to LinkBike station',
              distanceKm: walkingDistance,
              travelMinutes: walkingMinutes,
              cost: 0,
              startTime: state.currentTime,
              departureTime: state.currentTime,
              arrivalTime: bikeStartTime,
              alightingStopName: pickup.station.name,
            ),
          );
        }

        newSegments.add(
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.cycling,
            title: 'LinkBike',
            subtitle:
            '${pickup.station.name} → '
                '${dropOff.name}',
            routeDirectionId:
            'linkbike_'
                '${_linkBikeStationKey(pickup.station)}_'
                '${_linkBikeStationKey(dropOff)}',
            serviceNumber: 'LinkBike',
            boardingStopName: pickup.station.name,
            alightingStopName: dropOff.name,
            distanceKm: cyclingDistance,
            travelMinutes: cyclingMinutes,
            cost: linkBikeFare?.totalCost,
            startTime: bikeStartTime,
            departureTime: bikeStartTime,
            arrivalTime: bikeArrivalTime,
          ),
        );

        if (newSegments.length > _maxSegments) {
          continue;
        }

        final _JourneyState nextState = _JourneyState(
          nodeKey: nextNodeKey,
          latitude: dropOff.latitude,
          longitude: dropOff.longitude,
          currentTime: bikeArrivalTime,
          segments: newSegments,
          usedLinkBike: true,
          usedFerry: state.usedFerry,
          usedBusRouteIds: state.usedBusRouteIds,
          visitedNodeKeys: {...state.visitedNodeKeys, nextNodeKey},
          isOrigin: false,
          searchScore: _stateScore(
            currentTime: bikeArrivalTime,
            departureTime: originalDepartureTime,
            latitude: dropOff.latitude,
            longitude: dropOff.longitude,
            destinationLatitude: destinationLatitude,
            destinationLongitude: destinationLongitude,
            segmentCount: newSegments.length,
            transferCount: _transferCountForSegments(newSegments),
          ),
        );

        _pushState(nextState, frontier, bestArrivalByState);
      }
    }
  }

  Future<TransportJourneyModel?> _findDirectLinkBikeJourney({
    required List<_LinkBikeStation> stations,
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
  }) async {
    if (stations.length < 2) {
      return null;
    }

    final List<_StationDistance> originStations = [];
    final List<_StationDistance> destinationStations = [];

    for (final _LinkBikeStation station in stations) {
      final double originDistance = _distanceKm(
        originLatitude,
        originLongitude,
        station.latitude,
        station.longitude,
      );

      if (originDistance <= _originLinkBikeConnectorKm) {
        originStations.add(
          _StationDistance(station: station, distanceKm: originDistance),
        );
      }

      final double destinationDistance = _distanceKm(
        station.latitude,
        station.longitude,
        destinationLatitude,
        destinationLongitude,
      );

      if (destinationDistance <= _directLinkBikeFinalWalkKm) {
        destinationStations.add(
          _StationDistance(station: station, distanceKm: destinationDistance),
        );
      }
    }

    originStations.sort((_StationDistance first, _StationDistance second) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    destinationStations.sort((_StationDistance first, _StationDistance second) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    if (originStations.isEmpty || destinationStations.isEmpty) {
      return null;
    }

    _DirectLinkBikeCandidate? bestCandidate;

    for (final _StationDistance pickup in originStations.take(
      _directLinkBikePickupLimit,
    )) {
      for (final _StationDistance dropOff in destinationStations.take(
        _directLinkBikeDropOffLimit,
      )) {
        if (_sameLinkBikeStation(pickup.station, dropOff.station)) {
          continue;
        }

        final double cyclingStraight = _distanceKm(
          pickup.station.latitude,
          pickup.station.longitude,
          dropOff.station.latitude,
          dropOff.station.longitude,
        );

        if (cyclingStraight < _minimumUsefulCyclingKm ||
            cyclingStraight > _maximumUsefulCyclingKm) {
          continue;
        }

        final double score =
            pickup.distanceKm * 1.5 +
                cyclingStraight +
                dropOff.distanceKm * 1.5;

        final _DirectLinkBikeCandidate candidate = _DirectLinkBikeCandidate(
          pickup: pickup.station,
          dropOff: dropOff.station,
          originWalkingStraightKm: pickup.distanceKm,
          destinationWalkingStraightKm: dropOff.distanceKm,
          cyclingStraightKm: cyclingStraight,
          score: score,
        );

        if (bestCandidate == null || candidate.score < bestCandidate.score) {
          bestCandidate = candidate;
        }
      }
    }

    if (bestCandidate == null) {
      return null;
    }

    double originWalkDistance =
        bestCandidate.originWalkingStraightKm * _walkingDistanceFactor;

    double originWalkMinutes = originWalkDistance / _walkingSpeedKmH * 60.0;

    double cyclingDistance =
        bestCandidate.cyclingStraightKm * _cyclingDistanceFactor;

    double cyclingMinutes = cyclingDistance / _estimatedCyclingSpeedKmH * 60.0;

    double destinationWalkDistance =
        bestCandidate.destinationWalkingStraightKm * _walkingDistanceFactor;

    double destinationWalkMinutes =
        destinationWalkDistance / _walkingSpeedKmH * 60.0;

    try {
      final List<RoadRouteModel> routes = await Future.wait<RoadRouteModel>([
        routingService.getWalkingRoute(
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: bestCandidate.pickup.latitude,
          destinationLongitude: bestCandidate.pickup.longitude,
        ),
        routingService.getCyclingRoute(
          originLatitude: bestCandidate.pickup.latitude,
          originLongitude: bestCandidate.pickup.longitude,
          destinationLatitude: bestCandidate.dropOff.latitude,
          destinationLongitude: bestCandidate.dropOff.longitude,
        ),
        routingService.getWalkingRoute(
          originLatitude: bestCandidate.dropOff.latitude,
          originLongitude: bestCandidate.dropOff.longitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        ),
      ]);

      originWalkDistance = routes[0].distanceKm;

      originWalkMinutes = routes[0].durationMinutes;

      cyclingDistance = routes[1].distanceKm;

      cyclingMinutes = routes[1].durationMinutes;

      destinationWalkDistance = routes[2].distanceKm;

      destinationWalkMinutes = routes[2].durationMinutes;
    } catch (_) {}

    final DateTime pickupArrival = departureTime.add(
      Duration(seconds: (originWalkMinutes * 60).round()),
    );

    final DateTime cyclingArrival = pickupArrival.add(
      Duration(seconds: (cyclingMinutes * 60).round()),
    );

    final DateTime destinationArrival = cyclingArrival.add(
      Duration(seconds: (destinationWalkMinutes * 60).round()),
    );

    final LinkBikeFareEstimate? fare = fareService.calculateLinkBikeFare(
      cyclingMinutes: cyclingMinutes,
      includeAccessPass: true,
      passDays: 1,
    );

    final List<TransportJourneySegmentModel> segments = [];

    if (originWalkDistance > 0.01) {
      segments.add(
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to ${bestCandidate.pickup.name}',
          subtitle: 'Walk to LinkBike station',
          distanceKm: originWalkDistance,
          travelMinutes: originWalkMinutes,
          cost: 0,
          startTime: departureTime,
          departureTime: departureTime,
          arrivalTime: pickupArrival,
          alightingStopName: bestCandidate.pickup.name,
        ),
      );
    }

    segments.add(
      TransportJourneySegmentModel(
        type: TransportJourneySegmentType.cycling,
        title: 'LinkBike',
        subtitle:
        '${bestCandidate.pickup.name} → '
            '${bestCandidate.dropOff.name}',
        routeDirectionId:
        'linkbike_'
            '${_linkBikeStationKey(bestCandidate.pickup)}_'
            '${_linkBikeStationKey(bestCandidate.dropOff)}',
        serviceNumber: 'LinkBike',
        boardingStopName: bestCandidate.pickup.name,
        alightingStopName: bestCandidate.dropOff.name,
        distanceKm: cyclingDistance,
        travelMinutes: cyclingMinutes,
        cost: fare?.totalCost,
        startTime: pickupArrival,
        departureTime: pickupArrival,
        arrivalTime: cyclingArrival,
      ),
    );

    if (destinationWalkDistance > 0.01) {
      segments.add(
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to destination',
          subtitle: 'From ${bestCandidate.dropOff.name}',
          distanceKm: destinationWalkDistance,
          travelMinutes: destinationWalkMinutes,
          cost: 0,
          startTime: cyclingArrival,
          departureTime: cyclingArrival,
          arrivalTime: destinationArrival,
          boardingStopName: bestCandidate.dropOff.name,
        ),
      );
    }

    return _createJourney(
      id:
      'direct_linkbike_'
          '${_linkBikeStationKey(bestCandidate.pickup)}_'
          '${_linkBikeStationKey(bestCandidate.dropOff)}',
      departureTime: departureTime,
      arrivalTime: destinationArrival,
      segments: segments,
    );
  }

  List<_LinkBikeStation> _bestLinkBikeDropOffStations({
    required List<_LinkBikeStation> stations,
    required _LinkBikeStation pickupStation,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    final List<_LinkBikeDropOffScore> candidates = [];

    for (final _LinkBikeStation station in stations) {
      if (_sameLinkBikeStation(station, pickupStation)) {
        continue;
      }

      final double cyclingDistance = _distanceKm(
        pickupStation.latitude,
        pickupStation.longitude,
        station.latitude,
        station.longitude,
      );

      if (cyclingDistance < _minimumUsefulCyclingKm ||
          cyclingDistance > _maximumUsefulCyclingKm) {
        continue;
      }

      final double destinationDistance = _distanceKm(
        station.latitude,
        station.longitude,
        destinationLatitude,
        destinationLongitude,
      );

      final double score = destinationDistance + cyclingDistance * 0.05;

      candidates.add(_LinkBikeDropOffScore(station: station, score: score));
    }

    candidates.sort((
        _LinkBikeDropOffScore first,
        _LinkBikeDropOffScore second,
        ) {
      return first.score.compareTo(second.score);
    });

    return candidates
        .take(_linkBikeDropOffLimit)
        .map((_LinkBikeDropOffScore item) => item.station)
        .toList();
  }

  void _expandFerry({
    required _JourneyState state,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime originalDepartureTime,
    required List<_JourneyState> frontier,
    required Map<String, double> bestArrivalByState,
  }) {
    if (state.usedFerry) {
      return;
    }

    final bool stateIsland = _isIslandSide(
      latitude: state.latitude,
      longitude: state.longitude,
    );

    final bool destinationIsland = _isIslandSide(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    if (stateIsland == destinationIsland) {
      return;
    }

    final _FerryTerminal boardingTerminal = stateIsland
        ? const _FerryTerminal(
      key: 'ferry_island',
      name: _islandFerryName,
      latitude: _islandFerryLatitude,
      longitude: _islandFerryLongitude,
      oppositeKey: 'ferry_mainland',
    )
        : const _FerryTerminal(
      key: 'ferry_mainland',
      name: _mainlandFerryName,
      latitude: _mainlandFerryLatitude,
      longitude: _mainlandFerryLongitude,
      oppositeKey: 'ferry_island',
    );

    final _FerryTerminal alightingTerminal = stateIsland
        ? const _FerryTerminal(
      key: 'ferry_mainland',
      name: _mainlandFerryName,
      latitude: _mainlandFerryLatitude,
      longitude: _mainlandFerryLongitude,
      oppositeKey: 'ferry_island',
    )
        : const _FerryTerminal(
      key: 'ferry_island',
      name: _islandFerryName,
      latitude: _islandFerryLatitude,
      longitude: _islandFerryLongitude,
      oppositeKey: 'ferry_mainland',
    );

    final double connectorLimit = state.isOrigin
        ? _originBusConnectorKm
        : _transferConnectorKm;

    final double straightWalking = _distanceKm(
      state.latitude,
      state.longitude,
      boardingTerminal.latitude,
      boardingTerminal.longitude,
    );

    if (straightWalking > connectorLimit) {
      return;
    }

    final double walkingDistance = straightWalking * _walkingDistanceFactor;

    final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

    final DateTime readyTime = state.currentTime.add(
      Duration(seconds: (walkingMinutes * 60).round()),
    );

    final DateTime ferryDeparture = readyTime.add(
      Duration(seconds: (_ferryWaitMinutes * 60).round()),
    );

    final DateTime ferryArrival = ferryDeparture.add(
      Duration(seconds: (_ferryTravelMinutes * 60).round()),
    );

    final List<TransportJourneySegmentModel> newSegments =
    List<TransportJourneySegmentModel>.from(state.segments);

    if (walkingDistance > 0.01) {
      newSegments.add(
        TransportJourneySegmentModel(
          type: state.isOrigin
              ? TransportJourneySegmentType.walking
              : TransportJourneySegmentType.transfer,
          title: 'Walk to ${boardingTerminal.name}',
          subtitle: 'Walk to the ferry terminal',
          distanceKm: walkingDistance,
          travelMinutes: walkingMinutes,
          cost: 0,
          startTime: state.currentTime,
          departureTime: state.currentTime,
          arrivalTime: readyTime,
        ),
      );
    }

    newSegments.add(
      TransportJourneySegmentModel(
        type: TransportJourneySegmentType.publicTransport,
        title: 'Penang Ferry',
        subtitle:
        '${boardingTerminal.name} → '
            '${alightingTerminal.name}',
        routeDirectionId:
        '${boardingTerminal.key}_'
            '${alightingTerminal.key}',
        serviceNumber: 'Ferry',
        boardingStopName: boardingTerminal.name,
        alightingStopName: alightingTerminal.name,
        distanceKm: _distanceKm(
          boardingTerminal.latitude,
          boardingTerminal.longitude,
          alightingTerminal.latitude,
          alightingTerminal.longitude,
        ),
        travelMinutes: _ferryTravelMinutes,
        waitMinutes: _ferryWaitMinutes,
        cost: _ferryFare,
        startTime: readyTime,
        departureTime: ferryDeparture,
        arrivalTime: ferryArrival,
      ),
    );

    if (newSegments.length > _maxSegments) {
      return;
    }

    final String nextNodeKey = alightingTerminal.key;

    final _JourneyState nextState = _JourneyState(
      nodeKey: nextNodeKey,
      latitude: alightingTerminal.latitude,
      longitude: alightingTerminal.longitude,
      currentTime: ferryArrival,
      segments: newSegments,
      usedLinkBike: state.usedLinkBike,
      usedFerry: true,
      usedBusRouteIds: state.usedBusRouteIds,
      visitedNodeKeys: {...state.visitedNodeKeys, nextNodeKey},
      isOrigin: false,
      searchScore: _stateScore(
        currentTime: ferryArrival,
        departureTime: originalDepartureTime,
        latitude: alightingTerminal.latitude,
        longitude: alightingTerminal.longitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        segmentCount: newSegments.length,
        transferCount: _transferCountForSegments(newSegments),
      ),
    );

    _pushState(nextState, frontier, bestArrivalByState);
  }

  bool _isIslandSide({required double latitude, required double longitude}) {
    final double islandDistance = _distanceKm(
      latitude,
      longitude,
      _islandFerryLatitude,
      _islandFerryLongitude,
    );

    final double mainlandDistance = _distanceKm(
      latitude,
      longitude,
      _mainlandFerryLatitude,
      _mainlandFerryLongitude,
    );

    return islandDistance <= mainlandDistance;
  }

  void _pushState(
      _JourneyState state,
      List<_JourneyState> frontier,
      Map<String, double> bestArrivalByState,
      ) {
    if (state.segments.length > _maxSegments) {
      return;
    }

    final List<String> routeIds = state.usedBusRouteIds.toList()..sort();

    final String stateKey =
        '${state.nodeKey}|'
        'bike:${state.usedLinkBike}|'
        'ferry:${state.usedFerry}|'
        'routes:${routeIds.join(",")}';

    final double timeValue = state.currentTime.millisecondsSinceEpoch
        .toDouble();

    final double? previous = bestArrivalByState[stateKey];

    if (previous != null && previous <= timeValue) {
      return;
    }

    bestArrivalByState[stateKey] = timeValue;

    frontier.add(state);
  }

  Future<TransportJourneyModel?> _findDirectWalkingJourney({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
  }) async {
    try {
      final RoadRouteModel route = await routingService.getWalkingRoute(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      final DateTime arrival = departureTime.add(
        Duration(seconds: (route.durationMinutes * 60).round()),
      );

      return _createJourney(
        id:
        'walking_'
            '${route.distanceKm.toStringAsFixed(3)}',
        departureTime: departureTime,
        arrivalTime: arrival,
        segments: [
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.walking,
            title: 'Walking',
            subtitle: 'Walk directly to destination',
            distanceKm: route.distanceKm,
            travelMinutes: route.durationMinutes,
            cost: 0,
            startTime: departureTime,
            departureTime: departureTime,
            arrivalTime: arrival,
          ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  List<TransportJourneyModel> _buildUserFacingResults({
    required List<TransportJourneyModel> journeys,
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    if (journeys.isEmpty) {
      return [];
    }

    final double directDistance = _distanceKm(
      originLatitude,
      originLongitude,
      destinationLatitude,
      destinationLongitude,
    );

    final List<TransportJourneyModel> reasonable = journeys.where((
        TransportJourneyModel journey,
        ) {
      if (journey.totalDurationMinutes <= 0 ||
          journey.totalDurationMinutes > _maxJourneyMinutes) {
        return false;
      }

      if (_containsFerry(journey)) {
        return true;
      }

      final double maxReasonableDistance = math.max(
        directDistance * 2.0,
        directDistance + 6.0,
      );

      return journey.totalDistanceKm <= maxReasonableDistance;
    }).toList();

    final Map<String, TransportJourneyModel> bestByPattern = {};

    for (final TransportJourneyModel journey in reasonable) {
      final String pattern = _journeyPatternKey(journey);

      final TransportJourneyModel? existing = bestByPattern[pattern];

      if (existing == null ||
          _shouldReplacePatternJourney(
            candidate: journey,
            existing: existing,
          )) {
        bestByPattern[pattern] = journey;
      }
    }

    final List<TransportJourneyModel> deduplicated = bestByPattern.values
        .toList();

    final List<TransportJourneyModel> walking =
    deduplicated.where(_isWalkingOnly).toList()..sort(_compareJourney);

    final List<TransportJourneyModel> cycling =
    deduplicated.where(_isCyclingOnly).toList()..sort(_compareJourney);

    final List<TransportJourneyModel> publicTransport =
    deduplicated.where(_isPublicOnly).toList()..sort(_compareJourney);

    final List<TransportJourneyModel> mixed =
    deduplicated.where(_isMixed).toList()..sort(_compareJourney);

    final List<TransportJourneyModel> filteredPublic =
    _filterPublicTransportResults(publicTransport);

    final TransportJourneyModel? bestPure = _bestPureJourney(
      publicTransport: filteredPublic,
      cycling: cycling,
    );

    final List<TransportJourneyModel> usefulMixed = mixed.where((
        TransportJourneyModel journey,
        ) {
      return _isUsefulMixedJourney(journey: journey, bestPure: bestPure);
    }).toList()..sort(_compareJourney);

    final List<TransportJourneyModel> selected = [];

    if (cycling.isNotEmpty) {
      selected.add(cycling.first);
    }

    selected.addAll(filteredPublic.take(4));

    selected.addAll(usefulMixed.take(2));

    if (walking.isNotEmpty) {
      selected.add(walking.first);
    }

    final Map<String, TransportJourneyModel> finalUnique = {};

    for (final TransportJourneyModel journey in selected) {
      final String key = _journeyPatternKey(journey);

      final TransportJourneyModel? existing = finalUnique[key];

      if (existing == null ||
          _shouldReplacePatternJourney(
            candidate: journey,
            existing: existing,
          )) {
        finalUnique[key] = journey;
      }
    }

    final List<TransportJourneyModel> result = finalUnique.values.toList()
      ..sort(_compareJourney);

    if (result.length > _maxJourneyResults) {
      return result.take(_maxJourneyResults).toList();
    }

    return result;
  }

  List<TransportJourneyModel> _filterPublicTransportResults(
      List<TransportJourneyModel> input,
      ) {
    if (input.isEmpty) {
      return [];
    }

    final List<TransportJourneyModel> direct =
    input
        .where(
          (TransportJourneyModel journey) => journey.transferCount == 0,
    )
        .toList()
      ..sort(_compareJourney);

    final List<TransportJourneyModel> transfers =
    input
        .where((TransportJourneyModel journey) => journey.transferCount > 0)
        .toList()
      ..sort(_compareJourney);

    final List<TransportJourneyModel> result = [...direct];

    for (final TransportJourneyModel transfer in transfers) {
      final String? firstBus = _firstBusService(transfer);

      TransportJourneyModel? sameFirstBusDirect;

      if (firstBus != null) {
        for (final TransportJourneyModel candidate in direct) {
          if (_firstBusService(candidate) == firstBus) {
            sameFirstBusDirect = candidate;
            break;
          }
        }
      }

      if (sameFirstBusDirect != null) {
        final double improvement =
            sameFirstBusDirect.totalDurationMinutes -
                transfer.totalDurationMinutes;

        if (improvement < _minimumTransferImprovementMinutes) {
          continue;
        }
      } else if (direct.isNotEmpty) {
        final TransportJourneyModel bestDirect = direct.first;

        final double improvement =
            bestDirect.totalDurationMinutes - transfer.totalDurationMinutes;

        final bool muchCheaper =
            _knownCost(transfer) + 1.5 < _knownCost(bestDirect) &&
                transfer.totalDurationMinutes <=
                    bestDirect.totalDurationMinutes + 5;

        if (improvement < 8 && !muchCheaper) {
          continue;
        }
      }

      bool dominated = false;

      for (final TransportJourneyModel existing in result) {
        if (_dominates(existing, transfer)) {
          dominated = true;
          break;
        }
      }

      if (!dominated) {
        result.add(transfer);
      }
    }

    result.sort(_compareJourney);

    return result;
  }

  bool _isUsefulMixedJourney({
    required TransportJourneyModel journey,
    required TransportJourneyModel? bestPure,
  }) {
    if (bestPure == null) {
      return true;
    }

    final double timeImprovement =
        bestPure.totalDurationMinutes - journey.totalDurationMinutes;

    if (timeImprovement >= _minimumMixedModeImprovementMinutes) {
      return true;
    }

    final double journeyCost = _knownCost(journey);

    final double pureCost = _knownCost(bestPure);

    if (journeyCost + 1.5 < pureCost &&
        journey.totalDurationMinutes <= bestPure.totalDurationMinutes + 5 &&
        journey.transferCount <= 1) {
      return true;
    }

    return false;
  }

  TransportJourneyModel? _bestPureJourney({
    required List<TransportJourneyModel> publicTransport,
    required List<TransportJourneyModel> cycling,
  }) {
    final List<TransportJourneyModel> candidates = [
      ...publicTransport,
      ...cycling,
    ];

    if (candidates.isEmpty) {
      return null;
    }

    candidates.sort(_compareJourney);

    return candidates.first;
  }

  bool _dominates(TransportJourneyModel better, TransportJourneyModel worse) {
    final bool noSlower =
        better.totalDurationMinutes <= worse.totalDurationMinutes + 2;

    final bool noMoreExpensive = _knownCost(better) <= _knownCost(worse) + 0.50;

    final bool noMoreWalking =
        better.walkingDistanceKm <= worse.walkingDistanceKm + 0.30;

    final bool noMoreTransfers = better.transferCount <= worse.transferCount;

    if (!noSlower || !noMoreExpensive || !noMoreWalking || !noMoreTransfers) {
      return false;
    }

    final bool clearlyFaster =
        better.totalDurationMinutes <= worse.totalDurationMinutes - 3;

    final bool clearlyCheaper = _knownCost(better) <= _knownCost(worse) - 0.50;

    final bool clearlyLessWalking =
        better.walkingDistanceKm <= worse.walkingDistanceKm - 0.30;

    final bool fewerTransfers = better.transferCount < worse.transferCount;

    return clearlyFaster ||
        clearlyCheaper ||
        clearlyLessWalking ||
        fewerTransfers;
  }

  bool _shouldReplacePatternJourney({
    required TransportJourneyModel candidate,
    required TransportJourneyModel existing,
  }) {
    final String? candidateFirstBus = _firstBusService(candidate);
    final String? existingFirstBus = _firstBusService(existing);

    if (candidateFirstBus != null &&
        existingFirstBus != null &&
        candidateFirstBus == existingFirstBus) {
      final double durationDifference =
      (candidate.totalDurationMinutes - existing.totalDurationMinutes).abs();

      if (durationDifference <= 5.0) {
        final double candidateOriginWalk =
        _originAccessWalkingDistanceKm(candidate);

        final double existingOriginWalk =
        _originAccessWalkingDistanceKm(existing);

        if ((candidateOriginWalk - existingOriginWalk).abs() >= 0.05) {
          return candidateOriginWalk < existingOriginWalk;
        }
      }
    }

    return _basicJourneyScore(candidate) < _basicJourneyScore(existing);
  }

  double _originAccessWalkingDistanceKm(
      TransportJourneyModel journey,
      ) {
    double distance = 0;

    for (final TransportJourneySegmentModel segment in journey.segments) {
      if (segment.type == TransportJourneySegmentType.publicTransport ||
          segment.type == TransportJourneySegmentType.cycling) {
        break;
      }

      if (segment.type == TransportJourneySegmentType.walking ||
          segment.type == TransportJourneySegmentType.transfer) {
        distance += segment.distanceKm;
      }
    }

    return distance;
  }

  int _compareJourney(
      TransportJourneyModel first,
      TransportJourneyModel second,
      ) {
    return _basicJourneyScore(first).compareTo(_basicJourneyScore(second));
  }

  String _journeyPatternKey(TransportJourneyModel journey) {
    if (_isWalkingOnly(journey)) {
      return 'walking';
    }

    return _transportPatternForSegments(journey.segments);
  }

  String _transportPatternForSegments(
      List<TransportJourneySegmentModel> segments,
      ) {
    final List<String> tokens = [];

    for (final TransportJourneySegmentModel segment in segments) {
      String? token;

      if (segment.type == TransportJourneySegmentType.cycling) {
        token = 'LINKBIKE';
      }

      if (segment.type == TransportJourneySegmentType.publicTransport) {
        if (segment.serviceNumber == 'Ferry') {
          token = 'FERRY';
        } else {
          final String service = segment.serviceNumber?.trim() ?? '';

          token = service.isEmpty ? 'BUS' : 'BUS:$service';
        }
      }

      if (token == null) {
        continue;
      }

      if (tokens.isEmpty || tokens.last != token) {
        tokens.add(token);
      }
    }

    if (tokens.isEmpty) {
      return 'walking';
    }

    return tokens.join('>');
  }

  String? _firstBusService(TransportJourneyModel journey) {
    for (final TransportJourneySegmentModel segment in journey.segments) {
      if (segment.type == TransportJourneySegmentType.publicTransport &&
          segment.serviceNumber != 'Ferry') {
        final String service = segment.serviceNumber?.trim() ?? '';

        if (service.isNotEmpty) {
          return service;
        }
      }
    }

    return null;
  }

  bool _isWalkingOnly(TransportJourneyModel journey) {
    return !_containsPublicTransport(journey) && !_containsCycling(journey);
  }

  bool _isCyclingOnly(TransportJourneyModel journey) {
    return _containsCycling(journey) && !_containsPublicTransport(journey);
  }

  bool _isPublicOnly(TransportJourneyModel journey) {
    return _containsPublicTransport(journey) && !_containsCycling(journey);
  }

  bool _isMixed(TransportJourneyModel journey) {
    return _containsPublicTransport(journey) && _containsCycling(journey);
  }

  bool _containsPublicTransport(TransportJourneyModel journey) {
    return journey.segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.type == TransportJourneySegmentType.publicTransport,
    );
  }

  bool _containsCycling(TransportJourneyModel journey) {
    return journey.segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.type == TransportJourneySegmentType.cycling,
    );
  }

  bool _containsFerry(TransportJourneyModel journey) {
    return journey.segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.serviceNumber == 'Ferry',
    );
  }

  double _knownCost(TransportJourneyModel journey) {
    return journey.estimatedCost ?? 999.0;
  }

  Future<List<_LinkBikeStation>> _loadLinkBikeStations() async {
    if (_linkBikeStations != null && _linkBikeStations!.isNotEmpty) {
      return _linkBikeStations!;
    }

    try {
      final dynamic response = await _client.from('linkbike_station').select();

      if (response is! List) {
        return [];
      }

      final List<_LinkBikeStation> result = [];

      for (final dynamic rawRow in response) {
        if (rawRow is! Map) {
          continue;
        }

        final Map<dynamic, dynamic> row = rawRow;

        final bool isActive = _toBool(row['is_active'], defaultValue: true);

        if (!isActive) {
          continue;
        }

        final String accessType =
            row['access_type']?.toString().trim().toLowerCase() ?? '';

        if (accessType == 'private') {
          continue;
        }

        final double? latitude = _nullableDouble(row['latitude']);

        final double? longitude = _nullableDouble(row['longitude']);

        if (latitude == null ||
            longitude == null ||
            latitude == 0 ||
            longitude == 0) {
          continue;
        }

        final String stationName =
        (row['station_name'] ?? row['name'] ?? 'LinkBike Station')
            .toString()
            .trim();

        result.add(
          _LinkBikeStation(
            id:
            (row['linkbike_station_id'] ??
                row['station_id'] ??
                row['id'] ??
                '')
                .toString()
                .trim(),
            stationNo: _toInt(
              row['station_no'] ??
                  row['station_number'] ??
                  row['linkbike_station_id'] ??
                  row['station_id'] ??
                  row['id'],
            ),
            name: stationName.isEmpty ? 'LinkBike Station' : stationName,
            latitude: latitude,
            longitude: longitude,
            totalDocks: _toInt(row['total_docks']),
          ),
        );
      }

      if (result.isNotEmpty) {
        _linkBikeStations = result;
      }

      return result;
    } catch (_) {
      return [];
    }
  }

  bool _sameLinkBikeStation(_LinkBikeStation first, _LinkBikeStation second) {
    final String firstId = first.id.trim();

    final String secondId = second.id.trim();

    if (firstId.isNotEmpty && secondId.isNotEmpty) {
      return firstId == secondId;
    }

    if (first.stationNo != 0 && second.stationNo != 0) {
      return first.stationNo == second.stationNo;
    }

    return _distanceKm(
      first.latitude,
      first.longitude,
      second.latitude,
      second.longitude,
    ) <
        0.02;
  }

  String _linkBikeStationKey(_LinkBikeStation station) {
    final String id = station.id.trim();

    if (id.isNotEmpty) {
      return id;
    }

    if (station.stationNo != 0) {
      return station.stationNo.toString();
    }

    return '${station.latitude.toStringAsFixed(6)}_'
        '${station.longitude.toStringAsFixed(6)}';
  }

  TransportJourneyModel _createJourney({
    required String id,
    required DateTime departureTime,
    required DateTime arrivalTime,
    required List<TransportJourneySegmentModel> segments,
  }) {
    double totalDistance = 0;
    double walkingDistance = 0;
    double busDistance = 0;
    double cyclingDistance = 0;
    double totalWaiting = 0;
    double totalCost = 0;

    bool unknownCost = false;

    int transportLegCount = 0;

    for (final TransportJourneySegmentModel segment in segments) {
      totalDistance += segment.distanceKm;
      totalWaiting += segment.waitMinutes;

      if (segment.type == TransportJourneySegmentType.walking ||
          segment.type == TransportJourneySegmentType.transfer) {
        walkingDistance += segment.distanceKm;
      }

      if (segment.type == TransportJourneySegmentType.cycling) {
        cyclingDistance += segment.distanceKm;

        transportLegCount++;

        if (segment.cost == null) {
          unknownCost = true;
        } else {
          totalCost += segment.cost!;
        }
      }

      if (segment.type == TransportJourneySegmentType.publicTransport) {
        transportLegCount++;

        if (segment.title.toLowerCase().startsWith('bus ')) {
          busDistance += segment.distanceKm;
        }

        if (segment.cost == null) {
          unknownCost = true;
        } else {
          totalCost += segment.cost!;
        }
      }
    }

    final int transferCount = math.max(0, transportLegCount - 1);

    return TransportJourneyModel(
      id: id,
      title: _journeyTitle(segments),
      routeSummary: _routeSummary(segments),
      departureTime: departureTime,
      arrivalTime: arrivalTime,
      totalDurationMinutes:
      arrivalTime.difference(departureTime).inSeconds / 60.0,
      totalWaitingMinutes: totalWaiting,
      totalDistanceKm: totalDistance,
      busDistanceKm: busDistance,
      walkingDistanceKm: walkingDistance,
      cyclingDistanceKm: cyclingDistance,
      estimatedCost: unknownCost ? null : totalCost,
      transferCount: transferCount,
      segments: segments,
    );
  }

  int _transferCountForSegments(List<TransportJourneySegmentModel> segments) {
    int transportLegCount = 0;

    for (final TransportJourneySegmentModel segment in segments) {
      if (segment.type == TransportJourneySegmentType.publicTransport ||
          segment.type == TransportJourneySegmentType.cycling) {
        transportLegCount++;
      }
    }

    return math.max(0, transportLegCount - 1);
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

  String _journeyTitle(List<TransportJourneySegmentModel> segments) {
    final bool hasBus = segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.type == TransportJourneySegmentType.publicTransport &&
          segment.serviceNumber != 'Ferry',
    );

    final bool hasFerry = segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.serviceNumber == 'Ferry',
    );

    final bool hasLinkBike = segments.any(
          (TransportJourneySegmentModel segment) =>
      segment.type == TransportJourneySegmentType.cycling,
    );

    if ((hasBus || hasFerry) && hasLinkBike) {
      return 'Multi-Modal';
    }

    if (hasBus || hasFerry) {
      return 'Public Transport';
    }

    if (hasLinkBike) {
      return 'LinkBike';
    }

    return 'Walking';
  }

  String _routeSummary(List<TransportJourneySegmentModel> segments) {
    final List<String> values = [];

    for (final TransportJourneySegmentModel segment in segments) {
      String text;

      if (segment.type == TransportJourneySegmentType.walking) {
        text = 'Walk';
      } else if (segment.type == TransportJourneySegmentType.transfer) {
        text = 'Walk';
      } else if (segment.type == TransportJourneySegmentType.cycling) {
        text = 'LinkBike';
      } else if (segment.serviceNumber == 'Ferry') {
        text = 'Ferry';
      } else {
        final String service = segment.serviceNumber?.trim() ?? '';

        text = service.isEmpty ? 'Bus' : 'Bus $service';
      }

      if (values.isEmpty || values.last != text) {
        values.add(text);
      }
    }

    return values.join(' › ');
  }

  double _tripDistanceKm({
    required String tripId,
    required int boardingSequence,
    required int alightingSequence,
  }) {
    final String cacheKey =
        '$tripId|$boardingSequence|$alightingSequence';

    final double? cached = _tripDistanceCache[cacheKey];

    if (cached != null) {
      return cached;
    }

    final List<TransportGtfsStopTime> stopTimes =
    _stopTimesForTrip(tripId);

    TransportGtfsStop? previousStop;

    double total = 0;

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopSequence < boardingSequence) {
        continue;
      }

      if (stopTime.stopSequence > alightingSequence) {
        break;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(stopTime.stopId);

      if (stop == null) {
        continue;
      }

      if (previousStop != null) {
        total += _distanceKm(
          previousStop.latitude,
          previousStop.longitude,
          stop.latitude,
          stop.longitude,
        );
      }

      previousStop = stop;
    }

    _tripDistanceCache[cacheKey] = total;

    return total;
  }

  List<TransportGtfsStopTime> _stopTimesForTrip(String tripId) {
    final List<TransportGtfsStopTime>? cached =
    _tripStopTimesCache[tripId];

    if (cached != null) {
      return cached;
    }

    final List<TransportGtfsStopTime> stopTimes =
    gtfsService.getStopTimesForTrip(tripId);

    _tripStopTimesCache[tripId] = stopTimes;

    return stopTimes;
  }

  bool _isFreeRoute(TransportGtfsRoute route) {
    final String value = route.displayName.trim().toUpperCase();

    return value == 'CAT' || value.startsWith('CAT ') || value.startsWith('CT');
  }

  double _basicJourneyScore(TransportJourneyModel journey) {
    double modePenalty = 0;

    if (_isMixed(journey)) {
      modePenalty = 8;
    }

    final double costPenalty = journey.estimatedCost == null
        ? 8
        : journey.estimatedCost! * 0.4;

    return journey.totalDurationMinutes +
        journey.walkingDistanceKm * 3.0 +
        _transferPenalty(journey.transferCount) +
        journey.totalWaitingMinutes * 0.35 +
        costPenalty +
        modePenalty;
  }

  double _stateScore({
    required DateTime currentTime,
    required DateTime departureTime,
    required double latitude,
    required double longitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required int segmentCount,
    required int transferCount,
  }) {
    final double elapsed =
        currentTime.difference(departureTime).inSeconds / 60.0;

    final double remaining = _distanceKm(
      latitude,
      longitude,
      destinationLatitude,
      destinationLongitude,
    );

    final double estimatedRemainingMinutes = remaining / 22.0 * 60.0;

    return elapsed +
        estimatedRemainingMinutes +
        segmentCount * 0.6 +
        _transferPenalty(transferCount);
  }

  static double _distanceKm(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    const double earthRadiusKm = 6371.0;

    final double dLat = _radians(latitude2 - latitude1);

    final double dLon = _radians(longitude2 - longitude1);

    final double lat1 = _radians(latitude1);

    final double lat2 = _radians(latitude2);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
            math.cos(lat1) *
                math.cos(lat2) *
                math.sin(dLon / 2) *
                math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusKm * c;
  }

  static double _radians(double value) {
    return value * math.pi / 180.0;
  }

  static double? _nullableDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _toBool(dynamic value, {required bool defaultValue}) {
    if (value == null) {
      return defaultValue;
    }

    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    final String text = value.toString().trim().toLowerCase();

    if (text == 'true' || text == '1' || text == 'yes') {
      return true;
    }

    if (text == 'false' || text == '0' || text == 'no') {
      return false;
    }

    return defaultValue;
  }
}

class _JourneyState {
  final String nodeKey;

  final double latitude;
  final double longitude;

  final DateTime currentTime;

  final List<TransportJourneySegmentModel> segments;

  final bool usedLinkBike;
  final bool usedFerry;

  final Set<String> usedBusRouteIds;

  final Set<String> visitedNodeKeys;

  final bool isOrigin;

  final double searchScore;

  const _JourneyState({
    required this.nodeKey,
    required this.latitude,
    required this.longitude,
    required this.currentTime,
    required this.segments,
    required this.usedLinkBike,
    required this.usedFerry,
    required this.usedBusRouteIds,
    required this.visitedNodeKeys,
    required this.isOrigin,
    required this.searchScore,
  });
}

class _BusDestinationCandidate {
  final TransportGtfsStop stop;

  final TransportGtfsStopTime stopTime;

  final DateTime busArrivalTime;

  final DateTime destinationArrivalTime;

  final double finalWalkingDistanceKm;

  final double finalWalkingMinutes;

  final double score;

  const _BusDestinationCandidate({
    required this.stop,
    required this.stopTime,
    required this.busArrivalTime,
    required this.destinationArrivalTime,
    required this.finalWalkingDistanceKm,
    required this.finalWalkingMinutes,
    required this.score,
  });
}

class _BusTransferCandidate {
  final TransportGtfsStop stop;

  final TransportGtfsStopTime stopTime;

  final DateTime arrivalTime;

  final double score;

  const _BusTransferCandidate({
    required this.stop,
    required this.stopTime,
    required this.arrivalTime,
    required this.score,
  });
}

class _LinkBikeStation {
  final String id;

  final int stationNo;

  final String name;

  final double latitude;
  final double longitude;

  final int totalDocks;

  const _LinkBikeStation({
    required this.id,
    required this.stationNo,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.totalDocks,
  });
}

class _StationDistance {
  final _LinkBikeStation station;

  final double distanceKm;

  const _StationDistance({required this.station, required this.distanceKm});
}

class _LinkBikeDropOffScore {
  final _LinkBikeStation station;

  final double score;

  const _LinkBikeDropOffScore({required this.station, required this.score});
}

class _FerryTerminal {
  final String key;

  final String name;

  final double latitude;
  final double longitude;

  final String oppositeKey;

  const _FerryTerminal({
    required this.key,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.oppositeKey,
  });
}

class _DirectLinkBikeCandidate {
  final _LinkBikeStation pickup;

  final _LinkBikeStation dropOff;

  final double originWalkingStraightKm;

  final double destinationWalkingStraightKm;

  final double cyclingStraightKm;

  final double score;

  const _DirectLinkBikeCandidate({
    required this.pickup,
    required this.dropOff,
    required this.originWalkingStraightKm,
    required this.destinationWalkingStraightKm,
    required this.cyclingStraightKm,
    required this.score,
  });
}