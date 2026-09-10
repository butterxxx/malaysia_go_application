import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_gtfs_model.dart';
import '../models/transport_recommendation_model.dart';
import 'transport_fare_service.dart';
import 'transport_gtfs_service.dart';
import 'transport_routing_service.dart';

class TransportRecommendationService {
  static const int _maxRecommendationResults = 30;

  static const double _nearbyStopRadiusKm = 2.2;
  static const int _nearbyStopLimit = 10;
  static const int _walkingAccessLimit = 5;
  static const double _maxAccessWalkingKm = 2.5;

  static const int _maxInitialBoardings = 35;
  static const int _maxTransferStopsPerTrip = 20;
  static const int _maxSecondBoardingsPerStop = 15;

  static const int _minimumTransferMinutes = 2;
  static const int _maximumTransferWaitMinutes = 60;
  static const int _maximumInitialWaitMinutes = 180;

  static const double _ferryFare = 2.0;
  static const double _ferryTravelMinutes = 15.0;
  static const double _ferryEstimatedWaitMinutes = 15.0;

  static const double _islandFerryLatitude = 5.4144453;
  static const double _islandFerryLongitude = 100.3420128;

  static const double _mainlandFerryLatitude = 5.3948602;
  static const double _mainlandFerryLongitude = 100.3653495;

  static const String _islandFerryName =
      'Raja Tun Uda Ferry Terminal';

  static const String _mainlandFerryName =
      'Sultan Abdul Halim Ferry Terminal';

  final SupabaseClient _client;

  late final TransportRoutingService routingService;
  late final TransportFareService fareService;
  late final TransportGtfsService gtfsService;

  final Map<String, RoadRouteModel> _walkingRouteCache = {};

  TransportRecommendationService({
    SupabaseClient? client,
  }) : _client = client ?? Supabase.instance.client {
    routingService = TransportRoutingService();

    fareService = TransportFareService(
      client: _client,
    );

    gtfsService = TransportGtfsService();
  }

  Future<List<TransportRecommendationModel>>
  getRecommendations({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final List<TransportRecommendationModel> result = [];

    final DateTime departureTime = _penangNow();

    print('==============================');
    print('TRANSPORT RECOMMENDATION START');
    print('Origin: $originLatitude, $originLongitude');
    print(
      'Destination: $destinationLatitude, $destinationLongitude',
    );
    print('Time: $departureTime');

    try {
      await gtfsService.ensureLoaded();
      await fareService.load();

      print(
        'GTFS loaded: '
            '${gtfsService.stopCount} stops, '
            '${gtfsService.routeCount} routes, '
            '${gtfsService.tripCount} trips',
      );

      final List<_TransportPlan> busPlans =
      await _findBusPlans(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: departureTime,
        maxResults: 20,
      );

      print('Bus plans: ${busPlans.length}');

      result.addAll(
        busPlans.map(
          _toRecommendation,
        ),
      );
    } catch (e, stackTrace) {
      print('BUS ERROR: $e');
      print(stackTrace);
    }

    try {
      final List<_TransportPlan> ferryPlans =
      await _findFerryPlans(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        departureTime: departureTime,
      );

      print('Ferry plans: ${ferryPlans.length}');

      result.addAll(
        ferryPlans.map(
          _toRecommendation,
        ),
      );
    } catch (e, stackTrace) {
      print('FERRY ERROR: $e');
      print(stackTrace);
    }

    try {
      final RoadRouteModel walk =
      await routingService.getWalkingRoute(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      print(
        'Walking: ${walk.distanceKm} km, '
            '${walk.durationMinutes} min',
      );

      result.add(
        _walkingRecommendation(
          walk,
          departureTime,
        ),
      );
    } catch (e, stackTrace) {
      print('WALKING ERROR: $e');
      print(stackTrace);
    }

    print(
      'Total recommendation candidates: ${result.length}',
    );
    print('==============================');

    final Map<String, TransportRecommendationModel> unique = {};

    for (final TransportRecommendationModel recommendation
    in result) {
      final TransportRecommendationModel? current =
      unique[recommendation.id];

      if (current == null ||
          recommendation.rankingScore <
              current.rankingScore) {
        unique[recommendation.id] = recommendation;
      }
    }

    final List<TransportRecommendationModel> finalResult =
    unique.values.toList()
      ..sort(
            (a, b) =>
            a.rankingScore.compareTo(
              b.rankingScore,
            ),
      );

    if (finalResult.length >
        _maxRecommendationResults) {
      return finalResult
          .take(
        _maxRecommendationResults,
      )
          .toList();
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
  }) async {
    await gtfsService.ensureLoaded();

    final List<_WalkingAccess> originAccess =
    await _findWalkingAccess(
      latitude: originLatitude,
      longitude: originLongitude,
      fromLocation: true,
    );

    final List<_WalkingAccess> destinationAccess =
    await _findWalkingAccess(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
      fromLocation: false,
    );

    if (originAccess.isEmpty ||
        destinationAccess.isEmpty) {
      return [];
    }

    final Map<String, _TransportPlan> plans = {};

    _findDirectBusPlans(
      originAccess: originAccess,
      destinationAccess: destinationAccess,
      departureTime: departureTime,
      output: plans,
    );

    _findOneTransferBusPlans(
      originAccess: originAccess,
      destinationAccess: destinationAccess,
      departureTime: departureTime,
      output: plans,
    );

    final List<_TransportPlan> result =
    plans.values.toList()
      ..sort(
            (a, b) =>
            a.rankingScore.compareTo(
              b.rankingScore,
            ),
      );

    if (result.length > maxResults) {
      return result
          .take(
        maxResults,
      )
          .toList();
    }

    return result;
  }

  Future<List<_WalkingAccess>> _findWalkingAccess({
    required double latitude,
    required double longitude,
    required bool fromLocation,
  }) async {
    final List<TransportGtfsNearbyStop> nearby =
    gtfsService.findNearbyStops(
      latitude: latitude,
      longitude: longitude,
      radiusKm: _nearbyStopRadiusKm,
      limit: _nearbyStopLimit,
    );

    final List<_WalkingAccess> result = [];

    for (final TransportGtfsNearbyStop item in nearby) {
      try {
        final RoadRouteModel walkingRoute;

        if (fromLocation) {
          walkingRoute =
          await _getCachedWalkingRoute(
            originLatitude: latitude,
            originLongitude: longitude,
            destinationLatitude:
            item.stop.latitude,
            destinationLongitude:
            item.stop.longitude,
          );
        } else {
          walkingRoute =
          await _getCachedWalkingRoute(
            originLatitude:
            item.stop.latitude,
            originLongitude:
            item.stop.longitude,
            destinationLatitude:
            latitude,
            destinationLongitude:
            longitude,
          );
        }

        if (walkingRoute.distanceKm >
            _maxAccessWalkingKm) {
          continue;
        }

        result.add(
          _WalkingAccess(
            stop: item.stop,
            route: walkingRoute,
          ),
        );
      } catch (_) {}
    }

    result.sort(
          (a, b) =>
          a.route.durationMinutes.compareTo(
            b.route.durationMinutes,
          ),
    );

    if (result.length >
        _walkingAccessLimit) {
      return result
          .take(
        _walkingAccessLimit,
      )
          .toList();
    }

    return result;
  }

  void _findDirectBusPlans({
    required List<_WalkingAccess> originAccess,
    required List<_WalkingAccess> destinationAccess,
    required DateTime departureTime,
    required Map<String, _TransportPlan> output,
  }) {
    final DateTime serviceDate =
    DateTime(
      departureTime.year,
      departureTime.month,
      departureTime.day,
    );

    for (final _WalkingAccess origin in originAccess) {
      final DateTime readyAtStop =
      departureTime.add(
        Duration(
          seconds:
          (origin.route.durationMinutes * 60)
              .round(),
        ),
      );

      final int readySeconds =
      _secondsSinceMidnight(
        readyAtStop,
      );

      for (final _WalkingAccess destination
      in destinationAccess) {
        final List<TransportGtfsTrip> trips =
        gtfsService.findDirectTrips(
          originStopId: origin.stop.stopId,
          destinationStopId:
          destination.stop.stopId,
          date: serviceDate,
        );

        for (final TransportGtfsTrip trip in trips) {
          final TransportGtfsStopTime? boardingTime =
          gtfsService.findStopTimeInTrip(
            tripId: trip.tripId,
            stopId: origin.stop.stopId,
          );

          if (boardingTime == null ||
              boardingTime.pickupType == 1) {
            continue;
          }

          final TransportGtfsStopTime? alightingTime =
          gtfsService.findStopTimeInTrip(
            tripId: trip.tripId,
            stopId:
            destination.stop.stopId,
            afterSequence:
            boardingTime.stopSequence,
          );

          if (alightingTime == null ||
              alightingTime.dropOffType == 1) {
            continue;
          }

          final int? departureSeconds =
              boardingTime.departureSeconds ??
                  boardingTime.arrivalSeconds;

          final int? arrivalSeconds =
              alightingTime.arrivalSeconds ??
                  alightingTime.departureSeconds;

          if (departureSeconds == null ||
              arrivalSeconds == null ||
              arrivalSeconds <=
                  departureSeconds) {
            continue;
          }

          if (departureSeconds <
              readySeconds) {
            continue;
          }

          final double initialWaitMinutes =
              (departureSeconds -
                  readySeconds) /
                  60.0;

          if (initialWaitMinutes >
              _maximumInitialWaitMinutes) {
            continue;
          }

          final TransportGtfsRoute? route =
          gtfsService.getRouteById(
            trip.routeId,
          );

          if (route == null) {
            continue;
          }

          final double busDistanceKm =
          _tripDistanceKm(
            tripId: trip.tripId,
            boardingSequence:
            boardingTime.stopSequence,
            alightingSequence:
            alightingTime.stopSequence,
          );

          if (busDistanceKm <= 0) {
            continue;
          }

          final double? fare =
          fareService.fareForDistance(
            distanceKm: busDistanceKm,
            isFree: _isFreeRoute(
              route,
            ),
          );

          final double busMinutes =
              (arrivalSeconds -
                  departureSeconds) /
                  60.0;

          final DateTime busArrival =
          _dateTimeFromGtfsSeconds(
            serviceDate,
            arrivalSeconds,
          );

          final DateTime journeyEnd =
          busArrival.add(
            Duration(
              seconds:
              (destination.route
                  .durationMinutes *
                  60)
                  .round(),
            ),
          );

          final List<
              TransportJourneySegmentModel>
          segments = [
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .walking,
              title:
              'Walk to ${origin.stop.stopName}',
              subtitle:
              'Walk to the boarding stop',
              distanceKm:
              origin.route.distanceKm,
              travelMinutes:
              origin.route.durationMinutes,
              cost: 0,
              alightingStopId:
              origin.stop.stopId,
              alightingStopName:
              origin.stop.stopName,
            ),
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .publicTransport,
              title:
              'Bus ${route.displayName}',
              subtitle:
              '${origin.stop.stopName} → ${destination.stop.stopName}',
              routeDirectionId:
              trip.tripId,
              serviceNumber:
              route.displayName,
              boardingStopId:
              origin.stop.stopId,
              boardingStopName:
              origin.stop.stopName,
              alightingStopId:
              destination.stop.stopId,
              alightingStopName:
              destination.stop.stopName,
              distanceKm:
              busDistanceKm,
              travelMinutes:
              busMinutes,
              waitMinutes:
              initialWaitMinutes,
              cost: fare,
            ),
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .walking,
              title:
              'Walk to destination',
              subtitle:
              'From ${destination.stop.stopName}',
              distanceKm:
              destination.route.distanceKm,
              travelMinutes:
              destination.route.durationMinutes,
              cost: 0,
              boardingStopId:
              destination.stop.stopId,
              boardingStopName:
              destination.stop.stopName,
            ),
          ];

          final _TransportPlan plan =
          _createPlan(
            id:
            'bus_direct_${route.routeId}_${origin.stop.stopId}_${destination.stop.stopId}',
            title: 'Public Transport',
            routeSummary:
            'Walk › Bus ${route.displayName} › Walk',
            departureTime:
            departureTime,
            arrivalTime:
            journeyEnd,
            segments:
            segments,
          );

          _storeBestPlan(
            output,
            plan,
          );
        }
      }
    }
  }

  void _findOneTransferBusPlans({
    required List<_WalkingAccess> originAccess,
    required List<_WalkingAccess> destinationAccess,
    required DateTime departureTime,
    required Map<String, _TransportPlan> output,
  }) {
    final DateTime serviceDate =
    DateTime(
      departureTime.year,
      departureTime.month,
      departureTime.day,
    );

    for (final _WalkingAccess origin in originAccess) {
      final DateTime readyAtStop =
      departureTime.add(
        Duration(
          seconds:
          (origin.route.durationMinutes * 60)
              .round(),
        ),
      );

      final int readySeconds =
      _secondsSinceMidnight(
        readyAtStop,
      );

      final List<TransportGtfsStopTime>
      boardingEvents =
      gtfsService
          .getStopTimesForStop(
        origin.stop.stopId,
      )
          .where(
            (event) {
          final int? seconds =
              event.departureSeconds ??
                  event.arrivalSeconds;

          if (seconds == null ||
              seconds <
                  readySeconds) {
            return false;
          }

          if (seconds >
              readySeconds +
                  _maximumInitialWaitMinutes *
                      60) {
            return false;
          }

          final TransportGtfsTrip? trip =
          gtfsService.getTripById(
            event.tripId,
          );

          if (trip == null) {
            return false;
          }

          return gtfsService
              .isServiceRunningOnDate(
            trip.serviceId,
            serviceDate,
          );
        },
      )
          .take(
        _maxInitialBoardings,
      )
          .toList();

      for (final TransportGtfsStopTime firstBoarding
      in boardingEvents) {
        if (firstBoarding.pickupType == 1) {
          continue;
        }

        final TransportGtfsTrip? firstTrip =
        gtfsService.getTripById(
          firstBoarding.tripId,
        );

        if (firstTrip == null) {
          continue;
        }

        final TransportGtfsRoute? firstRoute =
        gtfsService.getRouteById(
          firstTrip.routeId,
        );

        if (firstRoute == null) {
          continue;
        }

        final int? firstDepartureSeconds =
            firstBoarding.departureSeconds ??
                firstBoarding.arrivalSeconds;

        if (firstDepartureSeconds == null) {
          continue;
        }

        final List<TransportGtfsStopTime>
        firstTripTimes =
        gtfsService.getStopTimesForTrip(
          firstTrip.tripId,
        );

        final List<TransportGtfsStopTime>
        transferCandidates =
        firstTripTimes
            .where(
              (time) =>
          time.stopSequence >
              firstBoarding
                  .stopSequence &&
              time.arrivalSeconds != null &&
              time.dropOffType != 1,
        )
            .take(
          _maxTransferStopsPerTrip,
        )
            .toList();

        for (final TransportGtfsStopTime transferArrival
        in transferCandidates) {
          final TransportGtfsStop? transferStop =
          gtfsService.getStopById(
            transferArrival.stopId,
          );

          if (transferStop == null) {
            continue;
          }

          final int? firstArrivalSeconds =
              transferArrival.arrivalSeconds ??
                  transferArrival
                      .departureSeconds;

          if (firstArrivalSeconds == null ||
              firstArrivalSeconds <=
                  firstDepartureSeconds) {
            continue;
          }

          final int secondReadySeconds =
              firstArrivalSeconds +
                  _minimumTransferMinutes *
                      60;

          final List<TransportGtfsStopTime>
          secondBoardings =
          gtfsService
              .getStopTimesForStop(
            transferStop.stopId,
          )
              .where(
                (event) {
              final int? seconds =
                  event.departureSeconds ??
                      event.arrivalSeconds;

              if (seconds == null ||
                  seconds <
                      secondReadySeconds) {
                return false;
              }

              if (seconds >
                  firstArrivalSeconds +
                      _maximumTransferWaitMinutes *
                          60) {
                return false;
              }

              if (event.pickupType == 1) {
                return false;
              }

              final TransportGtfsTrip?
              secondTrip =
              gtfsService.getTripById(
                event.tripId,
              );

              if (secondTrip == null ||
                  secondTrip.routeId ==
                      firstTrip.routeId) {
                return false;
              }

              return gtfsService
                  .isServiceRunningOnDate(
                secondTrip.serviceId,
                serviceDate,
              );
            },
          )
              .take(
            _maxSecondBoardingsPerStop,
          )
              .toList();

          for (final TransportGtfsStopTime
          secondBoarding in secondBoardings) {
            final TransportGtfsTrip? secondTrip =
            gtfsService.getTripById(
              secondBoarding.tripId,
            );

            if (secondTrip == null) {
              continue;
            }

            final TransportGtfsRoute? secondRoute =
            gtfsService.getRouteById(
              secondTrip.routeId,
            );

            if (secondRoute == null) {
              continue;
            }

            final int? secondDepartureSeconds =
                secondBoarding.departureSeconds ??
                    secondBoarding
                        .arrivalSeconds;

            if (secondDepartureSeconds == null) {
              continue;
            }

            for (final _WalkingAccess destination
            in destinationAccess) {
              final TransportGtfsStopTime?
              secondAlighting =
              gtfsService.findStopTimeInTrip(
                tripId: secondTrip.tripId,
                stopId:
                destination.stop.stopId,
                afterSequence:
                secondBoarding
                    .stopSequence,
              );

              if (secondAlighting == null ||
                  secondAlighting.dropOffType ==
                      1) {
                continue;
              }

              final int? secondArrivalSeconds =
                  secondAlighting
                      .arrivalSeconds ??
                      secondAlighting
                          .departureSeconds;

              if (secondArrivalSeconds == null ||
                  secondArrivalSeconds <=
                      secondDepartureSeconds) {
                continue;
              }

              final double firstDistanceKm =
              _tripDistanceKm(
                tripId: firstTrip.tripId,
                boardingSequence:
                firstBoarding.stopSequence,
                alightingSequence:
                transferArrival
                    .stopSequence,
              );

              final double secondDistanceKm =
              _tripDistanceKm(
                tripId: secondTrip.tripId,
                boardingSequence:
                secondBoarding
                    .stopSequence,
                alightingSequence:
                secondAlighting
                    .stopSequence,
              );

              if (firstDistanceKm <= 0 ||
                  secondDistanceKm <= 0) {
                continue;
              }

              final double? firstFare =
              fareService.fareForDistance(
                distanceKm:
                firstDistanceKm,
                isFree:
                _isFreeRoute(
                  firstRoute,
                ),
              );

              final double? secondFare =
              fareService.fareForDistance(
                distanceKm:
                secondDistanceKm,
                isFree:
                _isFreeRoute(
                  secondRoute,
                ),
              );

              final double firstBusMinutes =
                  (firstArrivalSeconds -
                      firstDepartureSeconds) /
                      60.0;

              final double firstWaitMinutes =
                  (firstDepartureSeconds -
                      readySeconds) /
                      60.0;

              final double secondWaitMinutes =
                  (secondDepartureSeconds -
                      firstArrivalSeconds) /
                      60.0;

              final double secondBusMinutes =
                  (secondArrivalSeconds -
                      secondDepartureSeconds) /
                      60.0;

              final DateTime secondArrival =
              _dateTimeFromGtfsSeconds(
                serviceDate,
                secondArrivalSeconds,
              );

              final DateTime journeyEnd =
              secondArrival.add(
                Duration(
                  seconds:
                  (destination.route
                      .durationMinutes *
                      60)
                      .round(),
                ),
              );

              final List<
                  TransportJourneySegmentModel>
              segments = [
                TransportJourneySegmentModel(
                  type:
                  TransportJourneySegmentType
                      .walking,
                  title:
                  'Walk to ${origin.stop.stopName}',
                  subtitle:
                  'Walk to the boarding stop',
                  distanceKm:
                  origin.route.distanceKm,
                  travelMinutes:
                  origin.route
                      .durationMinutes,
                  cost: 0,
                  alightingStopId:
                  origin.stop.stopId,
                  alightingStopName:
                  origin.stop.stopName,
                ),
                TransportJourneySegmentModel(
                  type:
                  TransportJourneySegmentType
                      .publicTransport,
                  title:
                  'Bus ${firstRoute.displayName}',
                  subtitle:
                  '${origin.stop.stopName} → ${transferStop.stopName}',
                  routeDirectionId:
                  firstTrip.tripId,
                  serviceNumber:
                  firstRoute.displayName,
                  boardingStopId:
                  origin.stop.stopId,
                  boardingStopName:
                  origin.stop.stopName,
                  alightingStopId:
                  transferStop.stopId,
                  alightingStopName:
                  transferStop.stopName,
                  distanceKm:
                  firstDistanceKm,
                  travelMinutes:
                  firstBusMinutes,
                  waitMinutes:
                  firstWaitMinutes,
                  cost:
                  firstFare,
                ),
                TransportJourneySegmentModel(
                  type:
                  TransportJourneySegmentType
                      .transfer,
                  title:
                  'Transfer at ${transferStop.stopName}',
                  subtitle:
                  'Change to Bus ${secondRoute.displayName}',
                  distanceKm: 0,
                  travelMinutes:
                  _minimumTransferMinutes
                      .toDouble(),
                  cost: 0,
                  boardingStopId:
                  transferStop.stopId,
                  boardingStopName:
                  transferStop.stopName,
                  alightingStopId:
                  transferStop.stopId,
                  alightingStopName:
                  transferStop.stopName,
                ),
                TransportJourneySegmentModel(
                  type:
                  TransportJourneySegmentType
                      .publicTransport,
                  title:
                  'Bus ${secondRoute.displayName}',
                  subtitle:
                  '${transferStop.stopName} → ${destination.stop.stopName}',
                  routeDirectionId:
                  secondTrip.tripId,
                  serviceNumber:
                  secondRoute.displayName,
                  boardingStopId:
                  transferStop.stopId,
                  boardingStopName:
                  transferStop.stopName,
                  alightingStopId:
                  destination.stop.stopId,
                  alightingStopName:
                  destination.stop.stopName,
                  distanceKm:
                  secondDistanceKm,
                  travelMinutes:
                  secondBusMinutes,
                  waitMinutes:
                  math.max(
                    0,
                    secondWaitMinutes -
                        _minimumTransferMinutes,
                  ),
                  cost:
                  secondFare,
                ),
                TransportJourneySegmentModel(
                  type:
                  TransportJourneySegmentType
                      .walking,
                  title:
                  'Walk to destination',
                  subtitle:
                  'From ${destination.stop.stopName}',
                  distanceKm:
                  destination.route
                      .distanceKm,
                  travelMinutes:
                  destination.route
                      .durationMinutes,
                  cost: 0,
                  boardingStopId:
                  destination.stop.stopId,
                  boardingStopName:
                  destination.stop.stopName,
                ),
              ];

              final _TransportPlan plan =
              _createPlan(
                id:
                'bus_transfer_${firstRoute.routeId}_${secondRoute.routeId}_${origin.stop.stopId}_${transferStop.stopId}_${destination.stop.stopId}',
                title:
                'Public Transport',
                routeSummary:
                'Walk › Bus ${firstRoute.displayName} › Transfer › Bus ${secondRoute.displayName} › Walk',
                departureTime:
                departureTime,
                arrivalTime:
                journeyEnd,
                segments:
                segments,
              );

              _storeBestPlan(
                output,
                plan,
              );
            }
          }
        }
      }
    }
  }

  Future<List<_TransportPlan>> _findFerryPlans({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required DateTime departureTime,
  }) async {
    final bool originIsland =
    _isIslandSide(
      latitude: originLatitude,
      longitude: originLongitude,
    );

    final bool destinationIsland =
    _isIslandSide(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    if (originIsland ==
        destinationIsland) {
      return [];
    }

    final double boardingLatitude =
    originIsland
        ? _islandFerryLatitude
        : _mainlandFerryLatitude;

    final double boardingLongitude =
    originIsland
        ? _islandFerryLongitude
        : _mainlandFerryLongitude;

    final String boardingName =
    originIsland
        ? _islandFerryName
        : _mainlandFerryName;

    final double alightingLatitude =
    originIsland
        ? _mainlandFerryLatitude
        : _islandFerryLatitude;

    final double alightingLongitude =
    originIsland
        ? _mainlandFerryLongitude
        : _islandFerryLongitude;

    final String alightingName =
    originIsland
        ? _mainlandFerryName
        : _islandFerryName;

    final List<_TransportPlan> result = [];

    try {
      final RoadRouteModel originWalk =
      await _getCachedWalkingRoute(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude:
        boardingLatitude,
        destinationLongitude:
        boardingLongitude,
      );

      final DateTime readyForFerry =
      departureTime.add(
        Duration(
          seconds:
          (originWalk.durationMinutes * 60)
              .round(),
        ),
      );

      final _FerryTiming? ferry =
      _getFerryTiming(
        fromIsland: originIsland,
        readyTime: readyForFerry,
      );

      if (ferry != null) {
        final RoadRouteModel destinationWalk =
        await _getCachedWalkingRoute(
          originLatitude:
          alightingLatitude,
          originLongitude:
          alightingLongitude,
          destinationLatitude:
          destinationLatitude,
          destinationLongitude:
          destinationLongitude,
        );

        final DateTime arrival =
        ferry.arrivalTime.add(
          Duration(
            seconds:
            (destinationWalk
                .durationMinutes *
                60)
                .round(),
          ),
        );

        final double ferryDistance =
        _distanceKm(
          boardingLatitude,
          boardingLongitude,
          alightingLatitude,
          alightingLongitude,
        );

        final List<
            TransportJourneySegmentModel>
        segments = [
          TransportJourneySegmentModel(
            type:
            TransportJourneySegmentType
                .walking,
            title:
            'Walk to $boardingName',
            subtitle:
            'Walk to the ferry terminal',
            distanceKm:
            originWalk.distanceKm,
            travelMinutes:
            originWalk.durationMinutes,
            cost: 0,
            alightingStopName:
            boardingName,
          ),
          TransportJourneySegmentModel(
            type:
            TransportJourneySegmentType
                .publicTransport,
            title:
            'Penang Ferry',
            subtitle:
            '$boardingName → $alightingName',
            routeDirectionId:
            originIsland
                ? 'ferry_island_mainland'
                : 'ferry_mainland_island',
            serviceNumber:
            'Ferry',
            boardingStopName:
            boardingName,
            alightingStopName:
            alightingName,
            distanceKm:
            ferryDistance,
            travelMinutes:
            _ferryTravelMinutes,
            waitMinutes:
            ferry.waitMinutes,
            cost:
            _ferryFare,
          ),
          TransportJourneySegmentModel(
            type:
            TransportJourneySegmentType
                .walking,
            title:
            'Walk to destination',
            subtitle:
            'From $alightingName',
            distanceKm:
            destinationWalk.distanceKm,
            travelMinutes:
            destinationWalk
                .durationMinutes,
            cost: 0,
            boardingStopName:
            alightingName,
          ),
        ];

        result.add(
          _createPlan(
            id:
            'ferry_direct_${originIsland ? 'island_mainland' : 'mainland_island'}',
            title:
            'Public Transport',
            routeSummary:
            'Walk › Ferry › Walk',
            departureTime:
            departureTime,
            arrivalTime:
            arrival,
            segments:
            segments,
          ),
        );
      }
    } catch (_) {}

    try {
      final List<_TransportPlan> busToFerry =
      await _findBusPlans(
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
        destinationLatitude:
        boardingLatitude,
        destinationLongitude:
        boardingLongitude,
        departureTime:
        departureTime,
        maxResults:
        5,
      );

      for (final _TransportPlan firstPart
      in busToFerry) {
        final _FerryTiming? ferry =
        _getFerryTiming(
          fromIsland:
          originIsland,
          readyTime:
          firstPart.arrivalTime,
        );

        if (ferry == null) {
          continue;
        }

        final RoadRouteModel destinationWalk =
        await _getCachedWalkingRoute(
          originLatitude:
          alightingLatitude,
          originLongitude:
          alightingLongitude,
          destinationLatitude:
          destinationLatitude,
          destinationLongitude:
          destinationLongitude,
        );

        final DateTime finalArrival =
        ferry.arrivalTime.add(
          Duration(
            seconds:
            (destinationWalk
                .durationMinutes *
                60)
                .round(),
          ),
        );

        final List<
            TransportJourneySegmentModel>
        segments = [
          ...firstPart.segments,
          TransportJourneySegmentModel(
            type:
            TransportJourneySegmentType
                .transfer,
            title:
            'Transfer to Penang Ferry',
            subtitle:
            boardingName,
            distanceKm:
            0,
            travelMinutes:
            0,
            cost: 0,
          ),
          _ferrySegment(
            fromIsland:
            originIsland,
            boardingName:
            boardingName,
            alightingName:
            alightingName,
            waitMinutes:
            ferry.waitMinutes,
          ),
          TransportJourneySegmentModel(
            type:
            TransportJourneySegmentType
                .walking,
            title:
            'Walk to destination',
            subtitle:
            'From $alightingName',
            distanceKm:
            destinationWalk.distanceKm,
            travelMinutes:
            destinationWalk
                .durationMinutes,
            cost: 0,
          ),
        ];

        result.add(
          _createPlan(
            id:
            'bus_ferry_${firstPart.id}',
            title:
            'Public Transport',
            routeSummary:
            '${firstPart.routeSummary.replaceAll(' › Walk', '')} › Ferry › Walk',
            departureTime:
            departureTime,
            arrivalTime:
            finalArrival,
            segments:
            segments,
          ),
        );
      }
    } catch (_) {}

    try {
      final RoadRouteModel originWalk =
      await _getCachedWalkingRoute(
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
        destinationLatitude:
        boardingLatitude,
        destinationLongitude:
        boardingLongitude,
      );

      final DateTime readyForFerry =
      departureTime.add(
        Duration(
          seconds:
          (originWalk.durationMinutes * 60)
              .round(),
        ),
      );

      final _FerryTiming? ferry =
      _getFerryTiming(
        fromIsland:
        originIsland,
        readyTime:
        readyForFerry,
      );

      if (ferry != null) {
        final List<_TransportPlan>
        ferryToBus =
        await _findBusPlans(
          originLatitude:
          alightingLatitude,
          originLongitude:
          alightingLongitude,
          destinationLatitude:
          destinationLatitude,
          destinationLongitude:
          destinationLongitude,
          departureTime:
          ferry.arrivalTime,
          maxResults:
          5,
        );

        for (final _TransportPlan secondPart
        in ferryToBus) {
          final List<
              TransportJourneySegmentModel>
          segments = [
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .walking,
              title:
              'Walk to $boardingName',
              subtitle:
              'Walk to the ferry terminal',
              distanceKm:
              originWalk.distanceKm,
              travelMinutes:
              originWalk.durationMinutes,
              cost: 0,
            ),
            _ferrySegment(
              fromIsland:
              originIsland,
              boardingName:
              boardingName,
              alightingName:
              alightingName,
              waitMinutes:
              ferry.waitMinutes,
            ),
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .transfer,
              title:
              'Transfer to bus',
              subtitle:
              alightingName,
              distanceKm:
              0,
              travelMinutes:
              0,
              cost: 0,
            ),
            ...secondPart.segments,
          ];

          result.add(
            _createPlan(
              id:
              'ferry_bus_${secondPart.id}',
              title:
              'Public Transport',
              routeSummary:
              'Walk › Ferry › ${secondPart.routeSummary}',
              departureTime:
              departureTime,
              arrivalTime:
              secondPart.arrivalTime,
              segments:
              segments,
            ),
          );
        }
      }
    } catch (_) {}

    try {
      final List<_TransportPlan> busToFerry =
      await _findBusPlans(
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
        destinationLatitude:
        boardingLatitude,
        destinationLongitude:
        boardingLongitude,
        departureTime:
        departureTime,
        maxResults:
        3,
      );

      for (final _TransportPlan firstPart
      in busToFerry) {
        final _FerryTiming? ferry =
        _getFerryTiming(
          fromIsland:
          originIsland,
          readyTime:
          firstPart.arrivalTime,
        );

        if (ferry == null) {
          continue;
        }

        final List<_TransportPlan>
        afterFerry =
        await _findBusPlans(
          originLatitude:
          alightingLatitude,
          originLongitude:
          alightingLongitude,
          destinationLatitude:
          destinationLatitude,
          destinationLongitude:
          destinationLongitude,
          departureTime:
          ferry.arrivalTime,
          maxResults:
          3,
        );

        for (final _TransportPlan secondPart
        in afterFerry) {
          final List<
              TransportJourneySegmentModel>
          segments = [
            ...firstPart.segments,
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .transfer,
              title:
              'Transfer to Penang Ferry',
              subtitle:
              boardingName,
              distanceKm:
              0,
              travelMinutes:
              0,
              cost: 0,
            ),
            _ferrySegment(
              fromIsland:
              originIsland,
              boardingName:
              boardingName,
              alightingName:
              alightingName,
              waitMinutes:
              ferry.waitMinutes,
            ),
            TransportJourneySegmentModel(
              type:
              TransportJourneySegmentType
                  .transfer,
              title:
              'Transfer to bus',
              subtitle:
              alightingName,
              distanceKm:
              0,
              travelMinutes:
              0,
              cost: 0,
            ),
            ...secondPart.segments,
          ];

          result.add(
            _createPlan(
              id:
              'bus_ferry_bus_${firstPart.id}_${secondPart.id}',
              title:
              'Public Transport',
              routeSummary:
              '${firstPart.routeSummary.replaceAll(' › Walk', '')} › Ferry › ${secondPart.routeSummary}',
              departureTime:
              departureTime,
              arrivalTime:
              secondPart.arrivalTime,
              segments:
              segments,
            ),
          );
        }
      }
    } catch (_) {}

    final Map<String, _TransportPlan> unique = {};

    for (final _TransportPlan plan in result) {
      final _TransportPlan? current =
      unique[plan.id];

      if (current == null ||
          plan.rankingScore <
              current.rankingScore) {
        unique[plan.id] = plan;
      }
    }

    final List<_TransportPlan> finalResult =
    unique.values.toList()
      ..sort(
            (a, b) =>
            a.rankingScore.compareTo(
              b.rankingScore,
            ),
      );

    if (finalResult.length > 10) {
      return finalResult
          .take(
        10,
      )
          .toList();
    }

    return finalResult;
  }

  TransportJourneySegmentModel _ferrySegment({
    required bool fromIsland,
    required String boardingName,
    required String alightingName,
    required double waitMinutes,
  }) {
    final double distance =
    _distanceKm(
      fromIsland
          ? _islandFerryLatitude
          : _mainlandFerryLatitude,
      fromIsland
          ? _islandFerryLongitude
          : _mainlandFerryLongitude,
      fromIsland
          ? _mainlandFerryLatitude
          : _islandFerryLatitude,
      fromIsland
          ? _mainlandFerryLongitude
          : _islandFerryLongitude,
    );

    return TransportJourneySegmentModel(
      type:
      TransportJourneySegmentType
          .publicTransport,
      title:
      'Penang Ferry',
      subtitle:
      '$boardingName → $alightingName',
      routeDirectionId:
      fromIsland
          ? 'ferry_island_mainland'
          : 'ferry_mainland_island',
      serviceNumber:
      'Ferry',
      boardingStopName:
      boardingName,
      alightingStopName:
      alightingName,
      distanceKm:
      distance,
      travelMinutes:
      _ferryTravelMinutes,
      waitMinutes:
      waitMinutes,
      cost:
      _ferryFare,
    );
  }

  _FerryTiming? _getFerryTiming({
    required bool fromIsland,
    required DateTime readyTime,
  }) {
    final DateTime firstDeparture =
    DateTime(
      readyTime.year,
      readyTime.month,
      readyTime.day,
      fromIsland ? 7 : 6,
      fromIsland ? 0 : 30,
    );

    final DateTime lastDeparture =
    DateTime(
      readyTime.year,
      readyTime.month,
      readyTime.day,
      fromIsland ? 23 : 23,
      fromIsland ? 30 : 0,
    );

    if (readyTime.isAfter(
      lastDeparture,
    )) {
      return null;
    }

    late final DateTime estimatedDeparture;

    if (readyTime.isBefore(
      firstDeparture,
    )) {
      estimatedDeparture =
          firstDeparture;
    } else {
      final DateTime estimated =
      readyTime.add(
        Duration(
          seconds:
          (_ferryEstimatedWaitMinutes * 60)
              .round(),
        ),
      );

      estimatedDeparture =
      estimated.isAfter(
        lastDeparture,
      )
          ? lastDeparture
          : estimated;
    }

    final double waitMinutes =
        estimatedDeparture
            .difference(
          readyTime,
        )
            .inSeconds /
            60.0;

    final DateTime arrival =
    estimatedDeparture.add(
      Duration(
        seconds:
        (_ferryTravelMinutes * 60)
            .round(),
      ),
    );

    return _FerryTiming(
      departureTime:
      estimatedDeparture,
      arrivalTime:
      arrival,
      waitMinutes:
      math.max(
        0,
        waitMinutes,
      ),
    );
  }

  _TransportPlan _createPlan({
    required String id,
    required String title,
    required String routeSummary,
    required DateTime departureTime,
    required DateTime arrivalTime,
    required List<TransportJourneySegmentModel>
    segments,
  }) {
    double totalDistance = 0;
    double busDistance = 0;
    double walkingDistance = 0;

    double totalFare = 0;
    bool unknownFare = false;

    int publicTransportSegments = 0;

    for (final TransportJourneySegmentModel segment
    in segments) {
      totalDistance +=
          segment.distanceKm;

      if (segment.type ==
          TransportJourneySegmentType
              .walking) {
        walkingDistance +=
            segment.distanceKm;
      }

      if (segment.type ==
          TransportJourneySegmentType
              .publicTransport) {
        publicTransportSegments++;

        if (segment.title
            .toLowerCase()
            .startsWith(
          'bus ',
        )) {
          busDistance +=
              segment.distanceKm;
        }

        if (segment.cost == null) {
          unknownFare = true;
        } else {
          totalFare +=
          segment.cost!;
        }
      }
    }

    final int transferCount =
    math.max(
      0,
      publicTransportSegments - 1,
    );

    final double durationMinutes =
        arrivalTime
            .difference(
          departureTime,
        )
            .inSeconds /
            60.0;

    final double rankingScore =
        durationMinutes +
            transferCount * 5 +
            walkingDistance * 4 +
            totalFare * 0.5;

    return _TransportPlan(
      id: id,
      title: title,
      routeSummary: routeSummary,
      departureTime:
      departureTime,
      arrivalTime:
      arrivalTime,
      totalDurationMinutes:
      durationMinutes,
      totalDistanceKm:
      totalDistance,
      busDistanceKm:
      busDistance,
      walkingDistanceKm:
      walkingDistance,
      estimatedCost:
      unknownFare
          ? null
          : totalFare,
      transferCount:
      transferCount,
      rankingScore:
      rankingScore,
      segments:
      segments,
    );
  }

  TransportRecommendationModel _toRecommendation(
      _TransportPlan plan,
      ) {
    return TransportRecommendationModel(
      id:
      plan.id,
      mode:
      TransportRecommendationMode
          .publicTransport,
      title:
      plan.title,
      routeSummary:
      plan.routeSummary,
      totalDurationMinutes:
      plan.totalDurationMinutes,
      totalDistanceKm:
      plan.totalDistanceKm,
      busDistanceKm:
      plan.busDistanceKm,
      walkingDistanceKm:
      plan.walkingDistanceKm,
      estimatedCost:
      plan.estimatedCost,
      transferCount:
      plan.transferCount,
      estimatedArrival:
      plan.arrivalTime,
      rankingScore:
      plan.rankingScore,
      segments:
      plan.segments,
    );
  }

  TransportRecommendationModel _walkingRecommendation(
      RoadRouteModel route,
      DateTime departureTime,
      ) {
    final DateTime arrival =
    departureTime.add(
      Duration(
        seconds:
        (route.durationMinutes * 60)
            .round(),
      ),
    );

    return TransportRecommendationModel(
      id:
      'walking_${route.distanceKm.toStringAsFixed(3)}',
      mode:
      TransportRecommendationMode
          .walking,
      title:
      'Walking',
      routeSummary:
      'Walk directly to destination',
      totalDurationMinutes:
      route.durationMinutes,
      totalDistanceKm:
      route.distanceKm,
      busDistanceKm:
      0,
      walkingDistanceKm:
      route.distanceKm,
      estimatedCost:
      0,
      transferCount:
      0,
      estimatedArrival:
      arrival,
      rankingScore:
      route.durationMinutes,
      segments: [
        TransportJourneySegmentModel(
          type:
          TransportJourneySegmentType
              .walking,
          title:
          'Walking',
          subtitle:
          'Walk directly to destination',
          distanceKm:
          route.distanceKm,
          travelMinutes:
          route.durationMinutes,
          cost:
          0,
        ),
      ],
    );
  }

  double _tripDistanceKm({
    required String tripId,
    required int boardingSequence,
    required int alightingSequence,
  }) {
    final List<TransportGtfsStopTime> times =
    gtfsService.getStopTimesForTrip(
      tripId,
    );

    TransportGtfsStop? previousStop;
    double distance = 0;

    for (final TransportGtfsStopTime time in times) {
      if (time.stopSequence <
          boardingSequence) {
        continue;
      }

      if (time.stopSequence >
          alightingSequence) {
        break;
      }

      final TransportGtfsStop? stop =
      gtfsService.getStopById(
        time.stopId,
      );

      if (stop == null) {
        continue;
      }

      if (previousStop != null) {
        distance +=
            _distanceKm(
              previousStop.latitude,
              previousStop.longitude,
              stop.latitude,
              stop.longitude,
            );
      }

      previousStop = stop;
    }

    return distance;
  }

  bool _isFreeRoute(
      TransportGtfsRoute route,
      ) {
    final String name =
    route.displayName
        .trim()
        .toUpperCase();

    return name == 'CAT' ||
        name.startsWith(
          'CAT ',
        );
  }

  void _storeBestPlan(
      Map<String, _TransportPlan> output,
      _TransportPlan plan,
      ) {
    final _TransportPlan? current =
    output[plan.id];

    if (current == null ||
        plan.rankingScore <
            current.rankingScore) {
      output[plan.id] = plan;
    }
  }

  Future<RoadRouteModel>
  _getCachedWalkingRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final String key =
        '${originLatitude.toStringAsFixed(5)},'
        '${originLongitude.toStringAsFixed(5)}>'
        '${destinationLatitude.toStringAsFixed(5)},'
        '${destinationLongitude.toStringAsFixed(5)}';

    final RoadRouteModel? cached =
    _walkingRouteCache[key];

    if (cached != null) {
      return cached;
    }

    final RoadRouteModel route =
    await routingService.getWalkingRoute(
      originLatitude:
      originLatitude,
      originLongitude:
      originLongitude,
      destinationLatitude:
      destinationLatitude,
      destinationLongitude:
      destinationLongitude,
    );

    _walkingRouteCache[key] = route;

    return route;
  }

  bool _isIslandSide({
    required double latitude,
    required double longitude,
  }) {
    final double islandDistance =
    _distanceKm(
      latitude,
      longitude,
      _islandFerryLatitude,
      _islandFerryLongitude,
    );

    final double mainlandDistance =
    _distanceKm(
      latitude,
      longitude,
      _mainlandFerryLatitude,
      _mainlandFerryLongitude,
    );

    return islandDistance <=
        mainlandDistance;
  }

  int _secondsSinceMidnight(
      DateTime time,
      ) {
    return time.hour * 3600 +
        time.minute * 60 +
        time.second;
  }

  DateTime _dateTimeFromGtfsSeconds(
      DateTime serviceDate,
      int seconds,
      ) {
    return DateTime(
      serviceDate.year,
      serviceDate.month,
      serviceDate.day,
    ).add(
      Duration(
        seconds: seconds,
      ),
    );
  }

  double _distanceKm(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    const double earthRadiusKm =
    6371.0;

    final double latitudeDifference =
    _radians(
      latitude2 - latitude1,
    );

    final double longitudeDifference =
    _radians(
      longitude2 - longitude1,
    );

    final double firstLatitude =
    _radians(
      latitude1,
    );

    final double secondLatitude =
    _radians(
      latitude2,
    );

    final double a =
        math.sin(
          latitudeDifference / 2,
        ) *
            math.sin(
              latitudeDifference / 2,
            ) +
            math.cos(
              firstLatitude,
            ) *
                math.cos(
                  secondLatitude,
                ) *
                math.sin(
                  longitudeDifference / 2,
                ) *
                math.sin(
                  longitudeDifference / 2,
                );

    final double c =
        2 *
            math.atan2(
              math.sqrt(
                a,
              ),
              math.sqrt(
                1 - a,
              ),
            );

    return earthRadiusKm * c;
  }

  double _radians(
      double value,
      ) {
    return value *
        math.pi /
        180.0;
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
    final String? userId =
        _client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception(
        'Please sign in before saving a route.',
      );
    }

    final dynamic response =
    await _client
        .from(
      'saved_transport_recommendation',
    )
        .insert({
      'user_id':
      userId,
      'origin_name':
      originName,
      'origin_latitude':
      originLatitude,
      'origin_longitude':
      originLongitude,
      'destination_name':
      destinationName,
      'destination_latitude':
      destinationLatitude,
      'destination_longitude':
      destinationLongitude,
      'transport_mode':
      recommendation.databaseMode,
      'total_route_distance_km':
      recommendation.totalDistanceKm,
      'estimated_duration_minutes':
      recommendation
          .totalDurationMinutes
          .round(),
      'estimated_cost':
      recommendation.estimatedCost,
      'transfer_count':
      recommendation.transferCount,
      'route_summary':
      recommendation.routeSummary,
      'route_payload':
      recommendation.toPayload(),
    })
        .select(
      'saved_recommendation_id',
    )
        .single();

    final String savedId =
    response[
    'saved_recommendation_id']
        .toString();

    final List<Map<String, dynamic>>
    segmentRows = [];

    for (int index = 0;
    index <
        recommendation.segments.length;
    index++) {
      final TransportJourneySegmentModel segment =
      recommendation.segments[index];

      segmentRows.add({
        'saved_recommendation_id':
        savedId,
        'segment_sequence':
        index + 1,
        'segment_type':
        _segmentType(
          segment.type,
        ),
        'route_direction_id':
        segment.routeDirectionId,
        'service_number':
        segment.serviceNumber,
        'boarding_stop_id':
        segment.boardingStopId,
        'alighting_stop_id':
        segment.alightingStopId,
        'route_distance_km':
        segment.distanceKm,
        'estimated_duration_minutes':
        segment.totalMinutes.round(),
        'estimated_cost':
        segment.cost,
        'instruction':
        '${segment.title}: ${segment.subtitle}',
      });
    }

    if (segmentRows.isNotEmpty) {
      await _client
          .from(
        'saved_transport_recommendation_segment',
      )
          .insert(
        segmentRows,
      );
    }
  }

  String _segmentType(
      TransportJourneySegmentType type,
      ) {
    switch (type) {
      case TransportJourneySegmentType
          .walking:
        return 'walking';

      case TransportJourneySegmentType
          .publicTransport:
        return 'public_transport';

      case TransportJourneySegmentType
          .transfer:
        return 'transfer';

      case TransportJourneySegmentType
          .cycling:
        return 'cycling';
    }
  }

  DateTime _penangNow() {
    final DateTime value =
    DateTime.now()
        .toUtc()
        .add(
      const Duration(
        hours: 8,
      ),
    );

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

class _WalkingAccess {
  final TransportGtfsStop stop;
  final RoadRouteModel route;

  const _WalkingAccess({
    required this.stop,
    required this.route,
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

  final List<TransportJourneySegmentModel>
  segments;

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