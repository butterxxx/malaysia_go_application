import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_gtfs_model.dart';
import '../models/transport_recommendation_model.dart';
import 'transport_fare_service.dart';
import 'transport_gtfs_service.dart';
import 'transport_routing_service.dart';

class TransportRecommendationService {
  static const bool _verboseDebugLogs = false;
  static const int _maxRecommendationResults = 30;

  static const double _originStopRadiusKm = 2.5;
  static const int _originNearbyStopLimit = 12;

  static const double _maxOriginWalkingKm = 2.0;

  static const double _preferredDestinationWalkingKm = 1.0;
  static const double _maxDestinationWalkingKm = 5.0;

  static const double _maxTransferWalkingKm = 0.8;
  static const int _transferNearbyStopLimit = 6;

  static const double _maxTerminalWalkingKm = 0.8;
  static const double _maxFerryWalkingKm = 1.5;

  static const double _walkingSpeedKmH = 4.8;
  static const double _walkingDistanceFactor = 1.15;

  static const double _averageBusSpeedKmH = 22.0;

  static const double _estimatedBusWaitMinutes = 10.0;
  static const double _estimatedTransferWaitMinutes = 10.0;

  static const int _maxBoardingPatterns = 24;
  static const int _maxSecondBoardingPatterns = 20;
  static const int _maxTransferStopsPerTrip = 40;

  static const double _ferryFare = 2.0;
  static const double _ferryTravelMinutes = 15.0;
  static const double _ferryEstimatedWaitMinutes = 15.0;

  static const double _islandFerryLatitude = 5.4144453;
  static const double _islandFerryLongitude = 100.3420128;

  static const double _mainlandFerryLatitude = 5.3948602;
  static const double _mainlandFerryLongitude = 100.3653495;

  static const String _islandFerryName = 'Raja Tun Uda Ferry Terminal';

  static const String _mainlandFerryName = 'Sultan Abdul Halim Ferry Terminal';

  final SupabaseClient _client;

  late final TransportRoutingService routingService;
  late final TransportFareService fareService;
  late final TransportGtfsService gtfsService;

  TransportRecommendationService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client {
    routingService = TransportRoutingService();

    fareService = TransportFareService(client: _client);

    gtfsService = TransportGtfsService();
  }

  Future<List<TransportRecommendationModel>> getRecommendations({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    DateTime? departureTime,
  }) async {
    final List<TransportRecommendationModel> result = [];

    // AI itinerary planning may be for a future date/time.
    // Keep existing behaviour for the standalone Transportation module,
    // but let callers provide the actual planned departure time.
    final DateTime effectiveDepartureTime = departureTime ?? _penangNow();

    if (kDebugMode && _verboseDebugLogs) {
      print('==============================');
      print('TRANSPORT RECOMMENDATION START');
      print(
        'Origin: '
            '$originLatitude, $originLongitude',
      );
      print(
        'Destination: '
            '$destinationLatitude, '
            '$destinationLongitude',
      );
    }

    try {
      await gtfsService.ensureLoaded();
      await fareService.load();

      final List<_TransportPlan> busPlans = await _findBusPlans(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: effectiveDepartureTime,
        maxResults: 20,
      );

      result.addAll(busPlans.map(_toRecommendation));

      if (kDebugMode && _verboseDebugLogs) {
        print(
          'Bus plans: '
              '${busPlans.length}',
        );
      }
    } catch (error, stackTrace) {
      if (kDebugMode && _verboseDebugLogs) {
        print('BUS ERROR: $error');
        print(stackTrace);
      }
    }

    try {
      final List<_TransportPlan> ferryPlans = await _findFerryPlans(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: effectiveDepartureTime,
      );

      result.addAll(ferryPlans.map(_toRecommendation));

      if (kDebugMode && _verboseDebugLogs) {
        print(
          'Ferry plans: '
              '${ferryPlans.length}',
        );
      }
    } catch (error, stackTrace) {
      if (kDebugMode && _verboseDebugLogs) {
        print('FERRY ERROR: $error');
        print(stackTrace);
      }
    }

    try {
      final RoadRouteModel walkingRoute = await routingService.getWalkingRoute(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      result.add(
        _walkingRecommendation(
          walkingRoute,
          effectiveDepartureTime,
        ),
      );

      if (kDebugMode && _verboseDebugLogs) {
        print(
          'Walking: '
              '${walkingRoute.distanceKm} km, '
              '${walkingRoute.durationMinutes} min',
        );
      }
    } catch (error, stackTrace) {
      if (kDebugMode && _verboseDebugLogs) {
        print('WALKING ERROR: $error');
        print(stackTrace);
      }
    }

    final Map<String, TransportRecommendationModel> unique = {};

    for (final TransportRecommendationModel item in result) {
      final TransportRecommendationModel? current = unique[item.id];

      if (current == null || item.rankingScore < current.rankingScore) {
        unique[item.id] = item;
      }
    }

    final List<TransportRecommendationModel> finalResult =
    unique.values.toList()..sort((
        TransportRecommendationModel first,
        TransportRecommendationModel second,
        ) {
      return first.rankingScore.compareTo(second.rankingScore);
    });

    if (kDebugMode && _verboseDebugLogs) {
      for (final TransportRecommendationModel item in finalResult) {
        print(
          '${item.routeSummary} | '
              '${item.formattedDuration} | '
              '${item.formattedDistance} | '
              'score '
              '${item.rankingScore.toStringAsFixed(1)}',
        );
      }

      print(
        'Total recommendation candidates: '
            '${finalResult.length}',
      );

      print('==============================');
    }

    if (finalResult.length > _maxRecommendationResults) {
      return finalResult.take(_maxRecommendationResults).toList();
    }

    return finalResult;
  }

  Future<List<_TransportPlan>> _findBusPlans({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
    int maxResults = 20,
    double maxOriginWalkingKm = _maxOriginWalkingKm,
    double preferredDestinationWalkingKm = _preferredDestinationWalkingKm,
    double maxDestinationWalkingKm = _maxDestinationWalkingKm,
  }) async {
    await gtfsService.ensureLoaded();

    final List<TransportGtfsNearbyStop> nearbyOriginStops = gtfsService
        .findNearbyStops(
      latitude: originLatitude,
      longitude: originLongitude,
      radiusKm: _originStopRadiusKm,
      limit: _originNearbyStopLimit,
    );

    if (nearbyOriginStops.isEmpty) {
      return [];
    }

    final List<_WalkingAccess> originAccess = [];

    for (final TransportGtfsNearbyStop nearby in nearbyOriginStops) {
      final double walkingDistance = nearby.distanceKm * _walkingDistanceFactor;

      if (walkingDistance > maxOriginWalkingKm) {
        continue;
      }

      final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

      originAccess.add(
        _WalkingAccess(
          stop: nearby.stop,
          distanceKm: walkingDistance,
          durationMinutes: walkingMinutes,
        ),
      );
    }

    if (originAccess.isEmpty) {
      return [];
    }

    final Map<String, _TransportPlan> plans = {};

    _findDirectBusPlans(
      originAccess: originAccess,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
      departureTime: departureTime,
      preferredDestinationWalkingKm: preferredDestinationWalkingKm,
      maxDestinationWalkingKm: maxDestinationWalkingKm,
      output: plans,
    );

    _findOneTransferBusPlans(
      originAccess: originAccess,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
      departureTime: departureTime,
      preferredDestinationWalkingKm: preferredDestinationWalkingKm,
      maxDestinationWalkingKm: maxDestinationWalkingKm,
      output: plans,
    );

    final List<_TransportPlan> result = plans.values.toList()
      ..sort((_TransportPlan first, _TransportPlan second) {
        return first.rankingScore.compareTo(second.rankingScore);
      });

    if (result.length > maxResults) {
      return result.take(maxResults).toList();
    }

    return result;
  }

  void _findDirectBusPlans({
    required List<_WalkingAccess> originAccess,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
    required double preferredDestinationWalkingKm,
    required double maxDestinationWalkingKm,
    required Map<String, _TransportPlan> output,
  }) {
    for (final _WalkingAccess origin in originAccess) {
      final List<_BoardingPattern> boardings = _representativeBoardingsForStop(
        origin.stop.stopId,
        maxPatterns: _maxBoardingPatterns,
      );

      for (final _BoardingPattern boardingPattern in boardings) {
        final TransportGtfsTrip trip = boardingPattern.trip;

        final TransportGtfsRoute route = boardingPattern.route;

        final TransportGtfsStopTime boarding = boardingPattern.stopTime;

        final _DestinationStopCandidate? bestDestination =
        _findBestDestinationForTrip(
          trip: trip,
          boarding: boarding,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
          preferredDestinationWalkingKm: preferredDestinationWalkingKm,
          maxDestinationWalkingKm: maxDestinationWalkingKm,
        );

        if (bestDestination == null) {
          continue;
        }

        final double? fare = fareService.fareForDistance(
          distanceKm: bestDestination.busDistanceKm,
          isFree: _isFreeRoute(route),
        );

        final double totalMinutes =
            origin.durationMinutes +
                _estimatedBusWaitMinutes +
                bestDestination.busMinutes +
                bestDestination.walkingMinutes;

        final DateTime arrivalTime = departureTime.add(
          Duration(seconds: (totalMinutes * 60).round()),
        );

        final List<TransportJourneySegmentModel> segments = [
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.walking,
            title: 'Walk to ${origin.stop.stopName}',
            subtitle: 'Walk to the boarding stop',
            distanceKm: origin.distanceKm,
            travelMinutes: origin.durationMinutes,
            cost: 0,
            alightingStopId: origin.stop.stopId,
            alightingStopName: origin.stop.stopName,
          ),
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.publicTransport,
            title: 'Bus ${route.displayName}',
            subtitle:
            '${origin.stop.stopName} → '
                '${bestDestination.stop.stopName}',
            routeDirectionId: trip.tripId,
            serviceNumber: route.displayName,
            boardingStopId: origin.stop.stopId,
            boardingStopName: origin.stop.stopName,
            alightingStopId: bestDestination.stop.stopId,
            alightingStopName: bestDestination.stop.stopName,
            distanceKm: bestDestination.busDistanceKm,
            travelMinutes: bestDestination.busMinutes,
            waitMinutes: _estimatedBusWaitMinutes,
            cost: fare,
          ),
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.walking,
            title: 'Walk to destination',
            subtitle:
            'From '
                '${bestDestination.stop.stopName}',
            distanceKm: bestDestination.walkingDistanceKm,
            travelMinutes: bestDestination.walkingMinutes,
            cost: 0,
            boardingStopId: bestDestination.stop.stopId,
            boardingStopName: bestDestination.stop.stopName,
          ),
        ];

        final _TransportPlan plan = _createPlan(
          id:
          'direct_'
              '${route.routeId}_'
              '${trip.directionId}_'
              '${origin.stop.stopId}_'
              '${bestDestination.stop.stopId}',
          title: 'Public Transport',
          routeSummary:
          'Walk › '
              'Bus ${route.displayName} › '
              'Walk',
          departureTime: departureTime,
          arrivalTime: arrivalTime,
          segments: segments,
        );

        final String key =
            'direct_'
            '${route.routeId}_'
            '${trip.directionId}';

        _storeBestPlan(output, key, plan);

        if (kDebugMode && _verboseDebugLogs) {
          print(
            'DIRECT: '
                '${route.displayName} | '
                '${origin.stop.stopName} → '
                '${bestDestination.stop.stopName} | '
                'final walk '
                '${bestDestination.walkingDistanceKm.toStringAsFixed(2)} km',
          );
        }
      }
    }
  }

  void _findOneTransferBusPlans({
    required List<_WalkingAccess> originAccess,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
    required double preferredDestinationWalkingKm,
    required double maxDestinationWalkingKm,
    required Map<String, _TransportPlan> output,
  }) {
    for (final _WalkingAccess origin in originAccess) {
      final List<_BoardingPattern> firstBoardings =
      _representativeBoardingsForStop(
        origin.stop.stopId,
        maxPatterns: _maxBoardingPatterns,
      );

      for (final _BoardingPattern firstPattern in firstBoardings) {
        final TransportGtfsTrip firstTrip = firstPattern.trip;

        final TransportGtfsRoute firstRoute = firstPattern.route;

        final TransportGtfsStopTime firstBoarding = firstPattern.stopTime;

        final List<TransportGtfsStopTime> firstTripTimes = gtfsService
            .getStopTimesForTrip(firstTrip.tripId);

        final List<TransportGtfsStopTime> transferCandidates =
        _selectTransferCandidates(
          firstTripTimes: firstTripTimes,
          boardingSequence: firstBoarding.stopSequence,
        );

        for (final TransportGtfsStopTime transferArrival
        in transferCandidates) {
          final TransportGtfsStop? transferFromStop = gtfsService.getStopById(
            transferArrival.stopId,
          );

          if (transferFromStop == null) {
            continue;
          }

          final List<_TransferAccess> transferAccesses = _findTransferAccesses(
            transferFromStop,
          );

          for (final _TransferAccess transferAccess in transferAccesses) {
            final List<_BoardingPattern> secondBoardings =
            _representativeBoardingsForStop(
              transferAccess.stop.stopId,
              maxPatterns: _maxSecondBoardingPatterns,
              excludeRouteId: firstRoute.routeId,
            );

            for (final _BoardingPattern secondPattern in secondBoardings) {
              final TransportGtfsTrip secondTrip = secondPattern.trip;

              final TransportGtfsRoute secondRoute = secondPattern.route;

              final TransportGtfsStopTime secondBoarding =
                  secondPattern.stopTime;

              if (secondTrip.routeId == firstTrip.routeId) {
                continue;
              }

              final _DestinationStopCandidate? bestDestination =
              _findBestDestinationForTrip(
                trip: secondTrip,
                boarding: secondBoarding,
                destinationLatitude: destinationLatitude,
                destinationLongitude: destinationLongitude,
                preferredDestinationWalkingKm:
                preferredDestinationWalkingKm,
                maxDestinationWalkingKm: maxDestinationWalkingKm,
              );

              if (bestDestination == null) {
                continue;
              }

              final double firstDistanceKm = _tripDistanceKm(
                tripId: firstTrip.tripId,
                boardingSequence: firstBoarding.stopSequence,
                alightingSequence: transferArrival.stopSequence,
              );

              if (firstDistanceKm <= 0) {
                continue;
              }

              final double firstBusMinutes = _estimatedBusMinutes(
                tripId: firstTrip.tripId,
                boarding: firstBoarding,
                alighting: transferArrival,
                distanceKm: firstDistanceKm,
              );

              final double? firstFare = fareService.fareForDistance(
                distanceKm: firstDistanceKm,
                isFree: _isFreeRoute(firstRoute),
              );

              final double? secondFare = fareService.fareForDistance(
                distanceKm: bestDestination.busDistanceKm,
                isFree: _isFreeRoute(secondRoute),
              );

              final double transferMinutes = transferAccess.durationMinutes;

              final double totalMinutes =
                  origin.durationMinutes +
                      _estimatedBusWaitMinutes +
                      firstBusMinutes +
                      transferMinutes +
                      _estimatedTransferWaitMinutes +
                      bestDestination.busMinutes +
                      bestDestination.walkingMinutes;

              final DateTime arrivalTime = departureTime.add(
                Duration(seconds: (totalMinutes * 60).round()),
              );

              final bool sameStop =
                  transferAccess.stop.stopId == transferFromStop.stopId;

              final List<TransportJourneySegmentModel> segments = [
                TransportJourneySegmentModel(
                  type: TransportJourneySegmentType.walking,
                  title:
                  'Walk to '
                      '${origin.stop.stopName}',
                  subtitle: 'Walk to the boarding stop',
                  distanceKm: origin.distanceKm,
                  travelMinutes: origin.durationMinutes,
                  cost: 0,
                  alightingStopId: origin.stop.stopId,
                  alightingStopName: origin.stop.stopName,
                ),
                TransportJourneySegmentModel(
                  type: TransportJourneySegmentType.publicTransport,
                  title:
                  'Bus '
                      '${firstRoute.displayName}',
                  subtitle:
                  '${origin.stop.stopName} → '
                      '${transferFromStop.stopName}',
                  routeDirectionId: firstTrip.tripId,
                  serviceNumber: firstRoute.displayName,
                  boardingStopId: origin.stop.stopId,
                  boardingStopName: origin.stop.stopName,
                  alightingStopId: transferFromStop.stopId,
                  alightingStopName: transferFromStop.stopName,
                  distanceKm: firstDistanceKm,
                  travelMinutes: firstBusMinutes,
                  waitMinutes: _estimatedBusWaitMinutes,
                  cost: firstFare,
                ),
                TransportJourneySegmentModel(
                  type: TransportJourneySegmentType.transfer,
                  title: sameStop
                      ? 'Transfer at '
                      '${transferFromStop.stopName}'
                      : 'Walk to '
                      '${transferAccess.stop.stopName}',
                  subtitle: sameStop
                      ? 'Change to Bus '
                      '${secondRoute.displayName}'
                      : 'Transfer to Bus '
                      '${secondRoute.displayName}',
                  distanceKm: transferAccess.distanceKm,
                  travelMinutes: transferAccess.durationMinutes,
                  waitMinutes: _estimatedTransferWaitMinutes,
                  cost: 0,
                  boardingStopId: transferFromStop.stopId,
                  boardingStopName: transferFromStop.stopName,
                  alightingStopId: transferAccess.stop.stopId,
                  alightingStopName: transferAccess.stop.stopName,
                ),
                TransportJourneySegmentModel(
                  type: TransportJourneySegmentType.publicTransport,
                  title:
                  'Bus '
                      '${secondRoute.displayName}',
                  subtitle:
                  '${transferAccess.stop.stopName} → '
                      '${bestDestination.stop.stopName}',
                  routeDirectionId: secondTrip.tripId,
                  serviceNumber: secondRoute.displayName,
                  boardingStopId: transferAccess.stop.stopId,
                  boardingStopName: transferAccess.stop.stopName,
                  alightingStopId: bestDestination.stop.stopId,
                  alightingStopName: bestDestination.stop.stopName,
                  distanceKm: bestDestination.busDistanceKm,
                  travelMinutes: bestDestination.busMinutes,
                  waitMinutes: 0,
                  cost: secondFare,
                ),
                TransportJourneySegmentModel(
                  type: TransportJourneySegmentType.walking,
                  title: 'Walk to destination',
                  subtitle:
                  'From '
                      '${bestDestination.stop.stopName}',
                  distanceKm: bestDestination.walkingDistanceKm,
                  travelMinutes: bestDestination.walkingMinutes,
                  cost: 0,
                  boardingStopId: bestDestination.stop.stopId,
                  boardingStopName: bestDestination.stop.stopName,
                ),
              ];

              final String transferText = sameStop
                  ? 'Transfer'
                  : 'Walk Transfer';

              final _TransportPlan plan = _createPlan(
                id:
                'transfer_'
                    '${firstRoute.routeId}_'
                    '${firstTrip.directionId}_'
                    '${secondRoute.routeId}_'
                    '${secondTrip.directionId}_'
                    '${origin.stop.stopId}_'
                    '${transferFromStop.stopId}_'
                    '${transferAccess.stop.stopId}_'
                    '${bestDestination.stop.stopId}',
                title: 'Public Transport',
                routeSummary:
                'Walk › '
                    'Bus ${firstRoute.displayName} › '
                    '$transferText › '
                    'Bus ${secondRoute.displayName} › '
                    'Walk',
                departureTime: departureTime,
                arrivalTime: arrivalTime,
                segments: segments,
              );

              final String key =
                  'transfer_'
                  '${firstRoute.routeId}_'
                  '${firstTrip.directionId}_'
                  '${secondRoute.routeId}_'
                  '${secondTrip.directionId}';

              _storeBestPlan(output, key, plan);

              if (kDebugMode && _verboseDebugLogs) {
                print(
                  'TRANSFER: '
                      '${firstRoute.displayName} → '
                      '${secondRoute.displayName} | '
                      '${transferFromStop.stopName}'
                      '${sameStop ? '' : ' → ${transferAccess.stop.stopName}'}'
                      ' | final walk '
                      '${bestDestination.walkingDistanceKm.toStringAsFixed(2)} km',
                );
              }
            }
          }
        }
      }
    }
  }

  List<_BoardingPattern> _representativeBoardingsForStop(
      String stopId, {
        required int maxPatterns,
        String? excludeRouteId,
      }) {
    final List<TransportGtfsStopTime> stopTimes = gtfsService
        .getStopTimesForStop(stopId);

    final Map<String, _BoardingPattern> patterns = {};

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      final TransportGtfsTrip? trip = gtfsService.getTripById(stopTime.tripId);

      if (trip == null) {
        continue;
      }

      if (excludeRouteId != null && trip.routeId == excludeRouteId) {
        continue;
      }

      final TransportGtfsRoute? route = gtfsService.getRouteById(trip.routeId);

      if (route == null) {
        continue;
      }

      final String key =
          '${trip.routeId}|'
          '${trip.directionId}|'
          '${trip.shapeId ?? ''}|'
          '${trip.tripHeadsign ?? ''}';

      if (patterns.containsKey(key)) {
        continue;
      }

      patterns[key] = _BoardingPattern(
        stopTime: stopTime,
        trip: trip,
        route: route,
      );

      if (patterns.length >= maxPatterns) {
        break;
      }
    }

    return patterns.values.toList();
  }

  List<TransportGtfsStopTime> _selectTransferCandidates({
    required List<TransportGtfsStopTime> firstTripTimes,
    required int boardingSequence,
  }) {
    final List<TransportGtfsStopTime> downstream = firstTripTimes
        .where(
          (TransportGtfsStopTime stopTime) =>
      stopTime.stopSequence > boardingSequence,
    )
        .toList();

    if (downstream.length <= _maxTransferStopsPerTrip) {
      return downstream;
    }

    final List<TransportGtfsStopTime> result = [];

    final double step =
        (downstream.length - 1) / (_maxTransferStopsPerTrip - 1);

    int lastIndex = -1;

    for (int i = 0; i < _maxTransferStopsPerTrip; i++) {
      int index = (i * step).round();

      if (index >= downstream.length) {
        index = downstream.length - 1;
      }

      if (index == lastIndex) {
        continue;
      }

      lastIndex = index;

      result.add(downstream[index]);
    }

    return result;
  }

  List<_TransferAccess> _findTransferAccesses(TransportGtfsStop fromStop) {
    final List<_TransferAccess> result = [
      _TransferAccess(stop: fromStop, distanceKm: 0, durationMinutes: 0),
    ];

    final List<TransportGtfsNearbyStop> nearby = gtfsService.findNearbyStops(
      latitude: fromStop.latitude,
      longitude: fromStop.longitude,
      radiusKm: _maxTransferWalkingKm,
      limit: _transferNearbyStopLimit + 1,
    );

    for (final TransportGtfsNearbyStop item in nearby) {
      if (item.stop.stopId == fromStop.stopId) {
        continue;
      }

      final double walkingDistance = item.distanceKm * _walkingDistanceFactor;

      if (walkingDistance > _maxTransferWalkingKm) {
        continue;
      }

      result.add(
        _TransferAccess(
          stop: item.stop,
          distanceKm: walkingDistance,
          durationMinutes: walkingDistance / _walkingSpeedKmH * 60.0,
        ),
      );
    }

    result.sort(
          (_TransferAccess first, _TransferAccess second) =>
          first.distanceKm.compareTo(second.distanceKm),
    );

    return result;
  }

  _DestinationStopCandidate? _findBestDestinationForTrip({
    required TransportGtfsTrip trip,
    required TransportGtfsStopTime boarding,
    required double destinationLatitude,
    required double destinationLongitude,
    required double preferredDestinationWalkingKm,
    required double maxDestinationWalkingKm,
  }) {
    final List<TransportGtfsStopTime> tripTimes = gtfsService
        .getStopTimesForTrip(trip.tripId);

    _DestinationStopCandidate? preferred;
    _DestinationStopCandidate? fallback;

    for (final TransportGtfsStopTime alighting in tripTimes) {
      if (alighting.stopSequence <= boarding.stopSequence) {
        continue;
      }

      final TransportGtfsStop? stop = gtfsService.getStopById(alighting.stopId);

      if (stop == null) {
        continue;
      }

      final double walkingDistance =
          _distanceKm(
            stop.latitude,
            stop.longitude,
            destinationLatitude,
            destinationLongitude,
          ) *
              _walkingDistanceFactor;

      if (walkingDistance > maxDestinationWalkingKm) {
        continue;
      }

      final double walkingMinutes = walkingDistance / _walkingSpeedKmH * 60.0;

      final double busDistanceKm = _tripDistanceKm(
        tripId: trip.tripId,
        boardingSequence: boarding.stopSequence,
        alightingSequence: alighting.stopSequence,
      );

      if (busDistanceKm <= 0) {
        continue;
      }

      final double busMinutes = _estimatedBusMinutes(
        tripId: trip.tripId,
        boarding: boarding,
        alighting: alighting,
        distanceKm: busDistanceKm,
      );

      final double score =
          busMinutes + walkingMinutes + _finalWalkingPenalty(walkingDistance);

      final _DestinationStopCandidate candidate = _DestinationStopCandidate(
        stop: stop,
        stopTime: alighting,
        walkingDistanceKm: walkingDistance,
        walkingMinutes: walkingMinutes,
        busDistanceKm: busDistanceKm,
        busMinutes: busMinutes,
        score: score,
      );

      if (walkingDistance <= preferredDestinationWalkingKm) {
        if (preferred == null || candidate.score < preferred.score) {
          preferred = candidate;
        }
      } else {
        if (fallback == null || candidate.score < fallback.score) {
          fallback = candidate;
        }
      }
    }

    return preferred ?? fallback;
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

  Future<List<_TransportPlan>> _findFerryPlans({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
  }) async {
    final bool originIsland = _isIslandSide(
      latitude: originLatitude,
      longitude: originLongitude,
    );

    final bool destinationIsland = _isIslandSide(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    if (originIsland == destinationIsland) {
      return [];
    }

    final double boardingLatitude = originIsland
        ? _islandFerryLatitude
        : _mainlandFerryLatitude;

    final double boardingLongitude = originIsland
        ? _islandFerryLongitude
        : _mainlandFerryLongitude;

    final String boardingName = originIsland
        ? _islandFerryName
        : _mainlandFerryName;

    final double alightingLatitude = originIsland
        ? _mainlandFerryLatitude
        : _islandFerryLatitude;

    final double alightingLongitude = originIsland
        ? _mainlandFerryLongitude
        : _islandFerryLongitude;

    final String alightingName = originIsland
        ? _mainlandFerryName
        : _islandFerryName;

    final List<_TransportPlan> result = [];

    final _SimpleWalkingRoute originWalk = _estimateWalkingRoute(
      originLatitude,
      originLongitude,
      boardingLatitude,
      boardingLongitude,
    );

    final _SimpleWalkingRoute destinationWalk = _estimateWalkingRoute(
      alightingLatitude,
      alightingLongitude,
      destinationLatitude,
      destinationLongitude,
    );

    if (originWalk.distanceKm <= _maxFerryWalkingKm &&
        destinationWalk.distanceKm <= _maxFerryWalkingKm) {
      final List<TransportJourneySegmentModel> segments = [
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to $boardingName',
          subtitle: 'Walk to the ferry terminal',
          distanceKm: originWalk.distanceKm,
          travelMinutes: originWalk.durationMinutes,
          cost: 0,
        ),
        _ferrySegment(
          fromIsland: originIsland,
          boardingName: boardingName,
          alightingName: alightingName,
        ),
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walk to destination',
          subtitle: 'From $alightingName',
          distanceKm: destinationWalk.distanceKm,
          travelMinutes: destinationWalk.durationMinutes,
          cost: 0,
        ),
      ];

      final double totalMinutes = _segmentsMinutes(segments);

      result.add(
        _createPlan(
          id: 'walk_ferry_walk',
          title: 'Public Transport',
          routeSummary: 'Walk › Ferry › Walk',
          departureTime: departureTime,
          arrivalTime: departureTime.add(
            Duration(seconds: (totalMinutes * 60).round()),
          ),
          segments: segments,
        ),
      );
    }

    if (originWalk.distanceKm <= _maxFerryWalkingKm) {
      final DateTime afterFerry = departureTime.add(
        Duration(
          seconds:
          ((originWalk.durationMinutes +
              _ferryEstimatedWaitMinutes +
              _ferryTravelMinutes) *
              60)
              .round(),
        ),
      );

      final List<_TransportPlan> afterFerryBus = await _findBusPlans(
        originLatitude: alightingLatitude,
        originLongitude: alightingLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: afterFerry,
        maxResults: 10,
        maxOriginWalkingKm: _maxTerminalWalkingKm,
      );

      for (final _TransportPlan afterBus in afterFerryBus) {
        final List<TransportJourneySegmentModel> segments = [
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.walking,
            title: 'Walk to $boardingName',
            subtitle: 'Walk to the ferry terminal',
            distanceKm: originWalk.distanceKm,
            travelMinutes: originWalk.durationMinutes,
            cost: 0,
          ),
          _ferrySegment(
            fromIsland: originIsland,
            boardingName: boardingName,
            alightingName: alightingName,
          ),
          ...afterBus.segments,
        ];

        final double totalMinutes = _segmentsMinutes(segments);

        result.add(
          _createPlan(
            id:
            'ferry_bus_'
                '${afterBus.id}',
            title: 'Public Transport',
            routeSummary:
            'Walk › Ferry › '
                '${afterBus.routeSummary}',
            departureTime: departureTime,
            arrivalTime: departureTime.add(
              Duration(seconds: (totalMinutes * 60).round()),
            ),
            segments: segments,
          ),
        );
      }
    }

    final List<_TransportPlan> beforeFerryBus = await _findBusPlans(
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: boardingLatitude,
      destinationLongitude: boardingLongitude,
      departureTime: departureTime,
      maxResults: 8,
      preferredDestinationWalkingKm: _maxTerminalWalkingKm,
      maxDestinationWalkingKm: _maxTerminalWalkingKm,
    );

    for (final _TransportPlan beforeBus in beforeFerryBus) {
      final List<TransportJourneySegmentModel> beforeSegments =
      _renameFinalWalkForFerry(beforeBus.segments, boardingName);

      if (destinationWalk.distanceKm <= _maxFerryWalkingKm) {
        final List<TransportJourneySegmentModel> segments = [
          ...beforeSegments,
          _ferrySegment(
            fromIsland: originIsland,
            boardingName: boardingName,
            alightingName: alightingName,
          ),
          TransportJourneySegmentModel(
            type: TransportJourneySegmentType.walking,
            title: 'Walk to destination',
            subtitle: 'From $alightingName',
            distanceKm: destinationWalk.distanceKm,
            travelMinutes: destinationWalk.durationMinutes,
            cost: 0,
          ),
        ];

        final double totalMinutes = _segmentsMinutes(segments);

        result.add(
          _createPlan(
            id:
            'bus_ferry_walk_'
                '${beforeBus.id}',
            title: 'Public Transport',
            routeSummary:
            '${beforeBus.routeSummary} '
                '› Ferry › Walk',
            departureTime: departureTime,
            arrivalTime: departureTime.add(
              Duration(seconds: (totalMinutes * 60).round()),
            ),
            segments: segments,
          ),
        );
      }

      final double minutesBeforeFerry = _segmentsMinutes(beforeSegments);

      final DateTime afterFerry = departureTime.add(
        Duration(
          seconds:
          ((minutesBeforeFerry +
              _ferryEstimatedWaitMinutes +
              _ferryTravelMinutes) *
              60)
              .round(),
        ),
      );

      final List<_TransportPlan> afterBusPlans = await _findBusPlans(
        originLatitude: alightingLatitude,
        originLongitude: alightingLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: afterFerry,
        maxResults: 8,
        maxOriginWalkingKm: _maxTerminalWalkingKm,
      );

      for (final _TransportPlan afterBus in afterBusPlans) {
        final List<TransportJourneySegmentModel> segments = [
          ...beforeSegments,
          _ferrySegment(
            fromIsland: originIsland,
            boardingName: boardingName,
            alightingName: alightingName,
          ),
          ...afterBus.segments,
        ];

        final double totalMinutes = _segmentsMinutes(segments);

        result.add(
          _createPlan(
            id:
            'bus_ferry_bus_'
                '${beforeBus.id}_'
                '${afterBus.id}',
            title: 'Public Transport',
            routeSummary:
            '${beforeBus.routeSummary} '
                '› Ferry › '
                '${afterBus.routeSummary}',
            departureTime: departureTime,
            arrivalTime: departureTime.add(
              Duration(seconds: (totalMinutes * 60).round()),
            ),
            segments: segments,
          ),
        );
      }
    }

    final Map<String, _TransportPlan> unique = {};

    for (final _TransportPlan plan in result) {
      _storeBestPlan(unique, plan.id, plan);
    }

    final List<_TransportPlan> finalResult = unique.values.toList()
      ..sort((_TransportPlan first, _TransportPlan second) {
        return first.rankingScore.compareTo(second.rankingScore);
      });

    if (finalResult.length > 12) {
      return finalResult.take(12).toList();
    }

    return finalResult;
  }

  List<TransportJourneySegmentModel> _renameFinalWalkForFerry(
      List<TransportJourneySegmentModel> segments,
      String ferryName,
      ) {
    final List<TransportJourneySegmentModel> result =
    List<TransportJourneySegmentModel>.from(segments);

    if (result.isEmpty) {
      return result;
    }

    final TransportJourneySegmentModel last = result.last;

    if (last.type != TransportJourneySegmentType.walking) {
      return result;
    }

    result[result.length - 1] = TransportJourneySegmentModel(
      type: TransportJourneySegmentType.walking,
      title: 'Walk to $ferryName',
      subtitle: 'Walk to the ferry terminal',
      routeDirectionId: last.routeDirectionId,
      serviceNumber: last.serviceNumber,
      boardingStopId: last.boardingStopId,
      boardingStopName: last.boardingStopName,
      alightingStopId: last.alightingStopId,
      alightingStopName: last.alightingStopName,
      distanceKm: last.distanceKm,
      travelMinutes: last.travelMinutes,
      waitMinutes: last.waitMinutes,
      cost: last.cost,
    );

    return result;
  }

  double _estimatedBusMinutes({
    required String tripId,
    required TransportGtfsStopTime boarding,
    required TransportGtfsStopTime alighting,
    required double distanceKm,
  }) {
    final int? startSeconds =
        boarding.departureSeconds ?? boarding.arrivalSeconds;

    final int? endSeconds =
        alighting.arrivalSeconds ?? alighting.departureSeconds;

    if (startSeconds != null &&
        endSeconds != null &&
        endSeconds > startSeconds) {
      final double scheduledMinutes = (endSeconds - startSeconds) / 60.0;

      if (scheduledMinutes > 0 && scheduledMinutes < 300) {
        return scheduledMinutes;
      }
    }

    return distanceKm / _averageBusSpeedKmH * 60.0;
  }

  double _tripDistanceKm({
    required String tripId,
    required int boardingSequence,
    required int alightingSequence,
  }) {
    final List<TransportGtfsStopTime> stopTimes = gtfsService
        .getStopTimesForTrip(tripId);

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

    return total;
  }

  TransportJourneySegmentModel _ferrySegment({
    required bool fromIsland,
    required String boardingName,
    required String alightingName,
  }) {
    final double distanceKm = _distanceKm(
      fromIsland ? _islandFerryLatitude : _mainlandFerryLatitude,
      fromIsland ? _islandFerryLongitude : _mainlandFerryLongitude,
      fromIsland ? _mainlandFerryLatitude : _islandFerryLatitude,
      fromIsland ? _mainlandFerryLongitude : _islandFerryLongitude,
    );

    return TransportJourneySegmentModel(
      type: TransportJourneySegmentType.publicTransport,
      title: 'Penang Ferry',
      subtitle:
      '$boardingName → '
          '$alightingName',
      routeDirectionId: fromIsland
          ? 'ferry_island_mainland'
          : 'ferry_mainland_island',
      serviceNumber: 'Ferry',
      boardingStopName: boardingName,
      alightingStopName: alightingName,
      distanceKm: distanceKm,
      travelMinutes: _ferryTravelMinutes,
      waitMinutes: _ferryEstimatedWaitMinutes,
      cost: _ferryFare,
    );
  }

  _SimpleWalkingRoute _estimateWalkingRoute(
      double originLatitude,
      double originLongitude,
      double destinationLatitude,
      double destinationLongitude,
      ) {
    final double distanceKm =
        _distanceKm(
          originLatitude,
          originLongitude,
          destinationLatitude,
          destinationLongitude,
        ) *
            _walkingDistanceFactor;

    final double durationMinutes = distanceKm / _walkingSpeedKmH * 60.0;

    return _SimpleWalkingRoute(
      distanceKm: distanceKm,
      durationMinutes: durationMinutes,
    );
  }

  double _segmentsMinutes(List<TransportJourneySegmentModel> segments) {
    double total = 0;

    for (final TransportJourneySegmentModel segment in segments) {
      total += segment.totalMinutes;
    }

    return total;
  }

  _TransportPlan _createPlan({
    required String id,
    required String title,
    required String routeSummary,
    required DateTime departureTime,
    required DateTime arrivalTime,
    required List<TransportJourneySegmentModel> segments,
  }) {
    double totalDistanceKm = 0;

    double busDistanceKm = 0;

    double walkingDistanceKm = 0;

    double totalCost = 0;

    bool unknownCost = false;

    int publicTransportCount = 0;

    for (final TransportJourneySegmentModel segment in segments) {
      totalDistanceKm += segment.distanceKm;

      if (segment.type == TransportJourneySegmentType.walking ||
          segment.type == TransportJourneySegmentType.transfer) {
        walkingDistanceKm += segment.distanceKm;
      }

      if (segment.type == TransportJourneySegmentType.publicTransport) {
        publicTransportCount++;

        if (segment.title.toLowerCase().startsWith('bus ')) {
          busDistanceKm += segment.distanceKm;
        }

        if (segment.cost == null) {
          unknownCost = true;
        } else {
          totalCost += segment.cost!;
        }
      }
    }

    final int transferCount = math.max(0, publicTransportCount - 1);

    final double totalDurationMinutes =
        arrivalTime.difference(departureTime).inSeconds / 60.0;

    double finalWalkingDistanceKm = 0;

    if (segments.isNotEmpty) {
      final TransportJourneySegmentModel last = segments.last;

      if (last.type == TransportJourneySegmentType.walking) {
        finalWalkingDistanceKm = last.distanceKm;
      }
    }

    final double rankingScore =
        totalDurationMinutes +
            walkingDistanceKm * 2.0 +
            _finalWalkingPenalty(finalWalkingDistanceKm) +
            transferCount * 6.0 +
            totalCost * 0.3;

    return _TransportPlan(
      id: id,
      title: title,
      routeSummary: routeSummary,
      departureTime: departureTime,
      arrivalTime: arrivalTime,
      totalDurationMinutes: totalDurationMinutes,
      totalDistanceKm: totalDistanceKm,
      busDistanceKm: busDistanceKm,
      walkingDistanceKm: walkingDistanceKm,
      estimatedCost: unknownCost ? null : totalCost,
      transferCount: transferCount,
      rankingScore: rankingScore,
      segments: segments,
    );
  }

  void _storeBestPlan(
      Map<String, _TransportPlan> output,
      String key,
      _TransportPlan plan,
      ) {
    final _TransportPlan? current = output[key];

    if (current == null || plan.rankingScore < current.rankingScore) {
      output[key] = plan;
    }
  }

  bool _isFreeRoute(TransportGtfsRoute route) {
    final String value = route.displayName.trim().toUpperCase();

    return value == 'CAT' || value.startsWith('CAT ') || value.startsWith('CT');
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

  TransportRecommendationModel _walkingRecommendation(
      RoadRouteModel route,
      DateTime departureTime,
      ) {
    return TransportRecommendationModel(
      id:
      'walking_'
          '${route.distanceKm.toStringAsFixed(3)}',
      mode: TransportRecommendationMode.walking,
      title: 'Walking',
      routeSummary: 'Walk directly to destination',
      totalDurationMinutes: route.durationMinutes,
      totalDistanceKm: route.distanceKm,
      busDistanceKm: 0,
      walkingDistanceKm: route.distanceKm,
      estimatedCost: 0,
      transferCount: 0,
      estimatedArrival: departureTime.add(
        Duration(seconds: (route.durationMinutes * 60).round()),
      ),
      rankingScore: route.durationMinutes + route.distanceKm * 2,
      segments: [
        TransportJourneySegmentModel(
          type: TransportJourneySegmentType.walking,
          title: 'Walking',
          subtitle: 'Walk directly to destination',
          distanceKm: route.distanceKm,
          travelMinutes: route.durationMinutes,
          cost: 0,
        ),
      ],
    );
  }

  TransportRecommendationModel _toRecommendation(_TransportPlan plan) {
    return TransportRecommendationModel(
      id: plan.id,
      mode: TransportRecommendationMode.publicTransport,
      title: plan.title,
      routeSummary: plan.routeSummary,
      totalDurationMinutes: plan.totalDurationMinutes,
      totalDistanceKm: plan.totalDistanceKm,
      busDistanceKm: plan.busDistanceKm,
      walkingDistanceKm: plan.walkingDistanceKm,
      estimatedCost: plan.estimatedCost,
      transferCount: plan.transferCount,
      estimatedArrival: plan.arrivalTime,
      rankingScore: plan.rankingScore,
      segments: plan.segments,
    );
  }

  double _distanceKm(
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

  double _radians(double value) {
    return value * math.pi / 180.0;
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
        'instruction':
        '${segment.title}: '
            '${segment.subtitle}',
      });
    }

    if (segmentRows.isNotEmpty) {
      await _client
          .from('saved_transport_recommendation_segment')
          .insert(segmentRows);
    }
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

class _BoardingPattern {
  final TransportGtfsStopTime stopTime;
  final TransportGtfsTrip trip;
  final TransportGtfsRoute route;

  const _BoardingPattern({
    required this.stopTime,
    required this.trip,
    required this.route,
  });
}

class _WalkingAccess {
  final TransportGtfsStop stop;
  final double distanceKm;
  final double durationMinutes;

  const _WalkingAccess({
    required this.stop,
    required this.distanceKm,
    required this.durationMinutes,
  });
}

class _TransferAccess {
  final TransportGtfsStop stop;
  final double distanceKm;
  final double durationMinutes;

  const _TransferAccess({
    required this.stop,
    required this.distanceKm,
    required this.durationMinutes,
  });
}

class _DestinationStopCandidate {
  final TransportGtfsStop stop;
  final TransportGtfsStopTime stopTime;

  final double walkingDistanceKm;
  final double walkingMinutes;

  final double busDistanceKm;
  final double busMinutes;

  final double score;

  const _DestinationStopCandidate({
    required this.stop,
    required this.stopTime,
    required this.walkingDistanceKm,
    required this.walkingMinutes,
    required this.busDistanceKm,
    required this.busMinutes,
    required this.score,
  });
}

class _SimpleWalkingRoute {
  final double distanceKm;
  final double durationMinutes;

  const _SimpleWalkingRoute({
    required this.distanceKm,
    required this.durationMinutes,
  });
}

class _TransportPlan {
  final String id;
  final String title;
  final String routeSummary;

  final DateTime departureTime;
  final DateTime arrivalTime;

  final double totalDurationMinutes;
  final double totalDistanceKm;

  final double busDistanceKm;
  final double walkingDistanceKm;

  final double? estimatedCost;

  final int transferCount;
  final double rankingScore;

  final List<TransportJourneySegmentModel> segments;

  const _TransportPlan({
    required this.id,
    required this.title,
    required this.routeSummary,
    required this.departureTime,
    required this.arrivalTime,
    required this.totalDurationMinutes,
    required this.totalDistanceKm,
    required this.busDistanceKm,
    required this.walkingDistanceKm,
    required this.estimatedCost,
    required this.transferCount,
    required this.rankingScore,
    required this.segments,
  });
}

class _FerryTiming {
  final DateTime departureTime;
  final DateTime arrivalTime;
  final double waitMinutes;

  const _FerryTiming({
    required this.departureTime,
    required this.arrivalTime,
    required this.waitMinutes,
  });
}