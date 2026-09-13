import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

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

  static const double _samePointKm = 0.02;

  final SupabaseClient _client;

  final TransportGtfsService gtfsService;

  final TransportRoutingService routingService;

  List<_BikeStation>? _bikeStations;

  TransportRouteMapService({
    SupabaseClient? client,
    TransportGtfsService? gtfsService,
    TransportRoutingService? routingService,
  }) : _client = client ?? Supabase.instance.client,
       gtfsService = gtfsService ?? TransportGtfsService(),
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

    final List<_BikeStation> stations = await _loadBikeStations();

    final TransportRouteMapPoint origin = TransportRouteMapPoint(
      latitude: originLatitude,
      longitude: originLongitude,
    );

    final TransportRouteMapPoint destination = TransportRouteMapPoint(
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    final List<TransportRouteMapSection> sections = [];

    final List<TransportRouteMapMarker> markers = [
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.origin,
        title: originName,
        point: origin,
      ),
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.destination,
        title: destinationName,
        point: destination,
      ),
    ];

    final Set<String> busMarkers = {};

    final Set<String> bikeMarkers = {};

    TransportRouteMapPoint current = origin;

    for (int index = 0; index < recommendation.segments.length; index++) {
      final TransportJourneySegmentModel segment =
          recommendation.segments[index];

      if (segment.type == TransportJourneySegmentType.walking ||
          segment.type == TransportJourneySegmentType.transfer) {
        final TransportRouteMapPoint target = _nextTarget(
          recommendation: recommendation,
          currentIndex: index,
          currentPoint: current,
          destination: destination,
          stations: stations,
        );

        if (!_samePoint(current, target)) {
          sections.add(
            await _roadSection(
              start: current,
              end: target,
              title: segment.title,
              subtitle: segment.subtitle,
              sourceSegmentIndex: index,
              cycling: false,
            ),
          );

          current = target;
        }

        continue;
      }

      if (segment.type == TransportJourneySegmentType.cycling) {
        final _BikeRoute? bike = _bikeRoute(segment, stations);

        if (bike == null) {
          continue;
        }

        if (!_samePoint(current, bike.fromPoint)) {
          sections.add(
            await _roadSection(
              start: current,
              end: bike.fromPoint,
              title: 'Walk to ${bike.from.name}',
              subtitle: 'Walk to LinkBike station',
              sourceSegmentIndex: index,
              cycling: false,
            ),
          );
        }

        sections.add(
          await _roadSection(
            start: bike.fromPoint,
            end: bike.toPoint,
            title: segment.title,
            subtitle: segment.subtitle,
            sourceSegmentIndex: index,
            cycling: true,
          ),
        );

        _addBikeMarker(markers, bikeMarkers, bike.from);

        _addBikeMarker(markers, bikeMarkers, bike.to);

        current = bike.toPoint;

        continue;
      }

      if (segment.type != TransportJourneySegmentType.publicTransport) {
        continue;
      }

      if (_isFerry(segment)) {
        final _FerryRoute ferry = _ferryRoute(current, segment);

        if (!_samePoint(current, ferry.fromPoint)) {
          sections.add(
            await _roadSection(
              start: current,
              end: ferry.fromPoint,
              title: 'Walk to ferry terminal',
              subtitle: ferry.fromName,
              sourceSegmentIndex: index,
              cycling: false,
            ),
          );
        }

        sections.add(
          TransportRouteMapSection(
            type: TransportRouteMapSectionType.ferry,
            title: 'Penang Ferry',
            subtitle:
                '${ferry.fromName} → '
                '${ferry.toName}',
            serviceNumber: 'Ferry',
            sourceSegmentIndex: index,
            points: [ferry.fromPoint, ferry.toPoint],
          ),
        );

        markers.add(
          TransportRouteMapMarker(
            type: TransportRouteMapMarkerType.ferryTerminal,
            title: ferry.fromName,
            point: ferry.fromPoint,
          ),
        );

        markers.add(
          TransportRouteMapMarker(
            type: TransportRouteMapMarkerType.ferryTerminal,
            title: ferry.toName,
            point: ferry.toPoint,
          ),
        );

        current = ferry.toPoint;

        continue;
      }

      final _BusRoute? bus = _busRoute(segment);

      if (bus == null) {
        continue;
      }

      if (!_samePoint(current, bus.fromPoint)) {
        sections.add(
          await _roadSection(
            start: current,
            end: bus.fromPoint,
            title: 'Walk to ${bus.fromStop.stopName}',
            subtitle: 'Walk to the boarding stop',
            sourceSegmentIndex: index,
            cycling: false,
          ),
        );
      }

      sections.add(
        TransportRouteMapSection(
          type: TransportRouteMapSectionType.bus,
          title: 'Bus ${segment.serviceNumber ?? ''}',
          subtitle:
              '${bus.fromStop.stopName} → '
              '${bus.toStop.stopName}',
          serviceNumber: segment.serviceNumber,
          sourceSegmentIndex: index,
          points: bus.points,
        ),
      );

      if (busMarkers.add(bus.fromStop.stopId)) {
        markers.add(
          TransportRouteMapMarker(
            type: TransportRouteMapMarkerType.busStop,
            title: bus.fromStop.stopName,
            point: bus.fromPoint,
          ),
        );
      }

      if (busMarkers.add(bus.toStop.stopId)) {
        markers.add(
          TransportRouteMapMarker(
            type: TransportRouteMapMarkerType.busStop,
            title: bus.toStop.stopName,
            point: bus.toPoint,
          ),
        );
      }

      current = bus.toPoint;
    }

    if (!_samePoint(current, destination)) {
      sections.add(
        await _roadSection(
          start: current,
          end: destination,
          title: 'Walk to destination',
          subtitle: destinationName,
          sourceSegmentIndex: recommendation.segments.length,
          cycling: false,
        ),
      );
    }

    return TransportRouteMapData(
      sections: sections,
      markers: _uniqueMarkers(markers),
    );
  }

  TransportRouteMapPoint _nextTarget({
    required TransportRecommendationModel recommendation,
    required int currentIndex,
    required TransportRouteMapPoint currentPoint,
    required TransportRouteMapPoint destination,
    required List<_BikeStation> stations,
  }) {
    for (
      int index = currentIndex + 1;
      index < recommendation.segments.length;
      index++
    ) {
      final TransportJourneySegmentModel next = recommendation.segments[index];

      if (next.type == TransportJourneySegmentType.cycling) {
        final _BikeRoute? bike = _bikeRoute(next, stations);

        if (bike != null) {
          return bike.fromPoint;
        }
      }

      if (next.type == TransportJourneySegmentType.publicTransport) {
        if (_isFerry(next)) {
          return _ferryRoute(currentPoint, next).fromPoint;
        }

        final _BusRoute? bus = _busRoute(next);

        if (bus != null) {
          return bus.fromPoint;
        }
      }
    }

    return destination;
  }

  Future<TransportRouteMapSection> _roadSection({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
    required String title,
    required String subtitle,
    required int sourceSegmentIndex,
    required bool cycling,
  }) async {
    final List<TransportRouteMapPoint> points = await _roadGeometry(
      start: start,
      end: end,
      cycling: cycling,
    );

    return TransportRouteMapSection(
      type: cycling
          ? TransportRouteMapSectionType.cycling
          : TransportRouteMapSectionType.walking,
      title: title,
      subtitle: subtitle,
      serviceNumber: cycling ? 'LinkBike' : null,
      sourceSegmentIndex: sourceSegmentIndex,
      points: points,
    );
  }

  Future<List<TransportRouteMapPoint>> _roadGeometry({
    required TransportRouteMapPoint start,
    required TransportRouteMapPoint end,
    required bool cycling,
  }) async {
    if (_samePoint(start, end)) {
      return [start, end];
    }

    try {
      final RoadRouteModel route = cycling
          ? await routingService.getCyclingRoute(
              originLatitude: start.latitude,
              originLongitude: start.longitude,
              destinationLatitude: end.latitude,
              destinationLongitude: end.longitude,
            )
          : await routingService.getWalkingRoute(
              originLatitude: start.latitude,
              originLongitude: start.longitude,
              destinationLatitude: end.latitude,
              destinationLongitude: end.longitude,
            );

      final List<TransportRouteMapPoint> points = route.points
          .map(
            (RoadRoutePoint point) => TransportRouteMapPoint(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
          )
          .toList();

      if (points.length < 2) {
        return [start, end];
      }

      points[0] = start;

      points[points.length - 1] = end;

      return points;
    } catch (_) {
      return [start, end];
    }
  }

  _BikeRoute? _bikeRoute(
    TransportJourneySegmentModel segment,
    List<_BikeStation> stations,
  ) {
    final _BikeStation? from = _findStation(stations, segment.boardingStopName);

    final _BikeStation? to = _findStation(stations, segment.alightingStopName);

    if (from == null || to == null) {
      return null;
    }

    return _BikeRoute(
      from: from,
      to: to,
      fromPoint: TransportRouteMapPoint(
        latitude: from.latitude,
        longitude: from.longitude,
      ),
      toPoint: TransportRouteMapPoint(
        latitude: to.latitude,
        longitude: to.longitude,
      ),
    );
  }

  Future<List<_BikeStation>> _loadBikeStations() async {
    if (_bikeStations != null && _bikeStations!.isNotEmpty) {
      return _bikeStations!;
    }

    try {
      final dynamic response = await _client.from('linkbike_station').select();

      if (response is! List) {
        return [];
      }

      final List<_BikeStation> result = [];

      for (final dynamic raw in response) {
        if (raw is! Map) {
          continue;
        }

        if (!_toBool(raw['is_active'], defaultValue: true)) {
          continue;
        }

        final String accessType =
            raw['access_type']?.toString().trim().toLowerCase() ?? '';

        if (accessType == 'private') {
          continue;
        }

        final double? latitude = _toDouble(raw['latitude']);

        final double? longitude = _toDouble(raw['longitude']);

        if (latitude == null || longitude == null) {
          continue;
        }

        final String name =
            (raw['station_name'] ?? raw['name'] ?? 'LinkBike Station')
                .toString()
                .trim();

        result.add(
          _BikeStation(
            id:
                (raw['linkbike_station_id'] ??
                        raw['station_id'] ??
                        raw['id'] ??
                        '')
                    .toString()
                    .trim(),
            stationNo: _toInt(
              raw['station_no'] ??
                  raw['station_number'] ??
                  raw['linkbike_station_id'] ??
                  raw['station_id'] ??
                  raw['id'],
            ),
            name: name.isEmpty ? 'LinkBike Station' : name,
            latitude: latitude,
            longitude: longitude,
          ),
        );
      }

      if (result.isNotEmpty) {
        _bikeStations = result;
      }

      return result;
    } catch (_) {
      return [];
    }
  }

  _BikeStation? _findStation(List<_BikeStation> stations, String? name) {
    final String wanted = _normaliseName(name);

    if (wanted.isEmpty) {
      return null;
    }

    for (final _BikeStation station in stations) {
      if (_normaliseName(station.name) == wanted) {
        return station;
      }
    }

    for (final _BikeStation station in stations) {
      final String candidate = _normaliseName(station.name);

      if (candidate.contains(wanted) || wanted.contains(candidate)) {
        return station;
      }
    }

    return null;
  }

  _BusRoute? _busRoute(TransportJourneySegmentModel segment) {
    final String? fromId = segment.boardingStopId;

    final String? toId = segment.alightingStopId;

    final String? tripId = segment.routeDirectionId;

    if (fromId == null || toId == null) {
      return null;
    }

    final TransportGtfsStop? fromStop = gtfsService.getStopById(fromId);

    final TransportGtfsStop? toStop = gtfsService.getStopById(toId);

    if (fromStop == null || toStop == null) {
      return null;
    }

    final TransportRouteMapPoint fromPoint = _pointFromStop(fromStop);

    final TransportRouteMapPoint toPoint = _pointFromStop(toStop);

    if (tripId == null || tripId.isEmpty) {
      return _BusRoute(
        fromStop: fromStop,
        toStop: toStop,
        fromPoint: fromPoint,
        toPoint: toPoint,
        points: [fromPoint, toPoint],
      );
    }

    final TransportGtfsTrip? trip = gtfsService.getTripById(tripId);

    if (trip == null) {
      return _stopBasedBusRoute(
        tripId: tripId,
        fromStop: fromStop,
        toStop: toStop,
      );
    }

    final String? shapeId = trip.shapeId;

    if (shapeId != null && shapeId.isNotEmpty) {
      final List<TransportGtfsShapePoint> shape = gtfsService.getShapePoints(
        shapeId,
      );

      final List<TransportRouteMapPoint> clipped = _clipShape(
        shape: shape,
        fromStop: fromStop,
        toStop: toStop,
      );

      if (clipped.length >= 2) {
        return _BusRoute(
          fromStop: fromStop,
          toStop: toStop,
          fromPoint: clipped.first,
          toPoint: clipped.last,
          points: clipped,
        );
      }
    }

    return _stopBasedBusRoute(
      tripId: tripId,
      fromStop: fromStop,
      toStop: toStop,
    );
  }

  _BusRoute _stopBasedBusRoute({
    required String tripId,
    required TransportGtfsStop fromStop,
    required TransportGtfsStop toStop,
  }) {
    final List<TransportGtfsStopTime> stopTimes = gtfsService
        .getStopTimesForTrip(tripId);

    int? fromSequence;

    int? toSequence;

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (fromSequence == null && stopTime.stopId == fromStop.stopId) {
        fromSequence = stopTime.stopSequence;

        continue;
      }

      if (fromSequence != null &&
          stopTime.stopId == toStop.stopId &&
          stopTime.stopSequence > fromSequence) {
        toSequence = stopTime.stopSequence;

        break;
      }
    }

    final List<TransportRouteMapPoint> points = [];

    if (fromSequence != null && toSequence != null) {
      for (final TransportGtfsStopTime stopTime in stopTimes) {
        if (stopTime.stopSequence < fromSequence) {
          continue;
        }

        if (stopTime.stopSequence > toSequence) {
          break;
        }

        final TransportGtfsStop? stop = gtfsService.getStopById(
          stopTime.stopId,
        );

        if (stop != null) {
          points.add(_pointFromStop(stop));
        }
      }
    }

    final TransportRouteMapPoint fromPoint = _pointFromStop(fromStop);

    final TransportRouteMapPoint toPoint = _pointFromStop(toStop);

    return _BusRoute(
      fromStop: fromStop,
      toStop: toStop,
      fromPoint: fromPoint,
      toPoint: toPoint,
      points: points.length >= 2 ? points : [fromPoint, toPoint],
    );
  }

  List<TransportRouteMapPoint> _clipShape({
    required List<TransportGtfsShapePoint> shape,
    required TransportGtfsStop fromStop,
    required TransportGtfsStop toStop,
  }) {
    if (shape.length < 2) {
      return [];
    }

    final List<int> fromIndexes = _nearestShapeIndexes(
      shape,
      fromStop.latitude,
      fromStop.longitude,
    );

    final List<int> toIndexes = _nearestShapeIndexes(
      shape,
      toStop.latitude,
      toStop.longitude,
    );

    int? bestFrom;

    int? bestTo;

    double bestScore = double.infinity;

    for (final int first in fromIndexes) {
      for (final int second in toIndexes) {
        if (second <= first) {
          continue;
        }

        final double score =
            _coordinateDistanceKm(
              fromStop.latitude,
              fromStop.longitude,
              shape[first].latitude,
              shape[first].longitude,
            ) +
            _coordinateDistanceKm(
              toStop.latitude,
              toStop.longitude,
              shape[second].latitude,
              shape[second].longitude,
            );

        if (score < bestScore) {
          bestScore = score;
          bestFrom = first;
          bestTo = second;
        }
      }
    }

    if (bestFrom == null || bestTo == null) {
      return [];
    }

    final List<TransportRouteMapPoint> result = [_pointFromStop(fromStop)];

    for (int index = bestFrom; index <= bestTo; index++) {
      final TransportRouteMapPoint point = TransportRouteMapPoint(
        latitude: shape[index].latitude,
        longitude: shape[index].longitude,
      );

      if (!_samePoint(result.last, point)) {
        result.add(point);
      }
    }

    result.add(_pointFromStop(toStop));

    return result;
  }

  List<int> _nearestShapeIndexes(
    List<TransportGtfsShapePoint> shape,
    double latitude,
    double longitude,
  ) {
    final List<int> indexes = List<int>.generate(
      shape.length,
      (int index) => index,
    );

    indexes.sort((int first, int second) {
      return _coordinateDistanceKm(
        latitude,
        longitude,
        shape[first].latitude,
        shape[first].longitude,
      ).compareTo(
        _coordinateDistanceKm(
          latitude,
          longitude,
          shape[second].latitude,
          shape[second].longitude,
        ),
      );
    });

    return indexes.take(math.min(10, indexes.length)).toList();
  }

  bool _isFerry(TransportJourneySegmentModel segment) {
    final String service = segment.serviceNumber?.trim().toLowerCase() ?? '';

    return service == 'ferry' || segment.title.toLowerCase().contains('ferry');
  }

  _FerryRoute _ferryRoute(
    TransportRouteMapPoint current,
    TransportJourneySegmentModel segment,
  ) {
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
        fromPoint: island,
        toPoint: mainland,
        fromName: 'Raja Tun Uda Ferry Terminal',
        toName: 'Sultan Abdul Halim Ferry Terminal',
      );
    }

    if (direction == 'ferry_mainland_island') {
      return const _FerryRoute(
        fromPoint: mainland,
        toPoint: island,
        fromName: 'Sultan Abdul Halim Ferry Terminal',
        toName: 'Raja Tun Uda Ferry Terminal',
      );
    }

    if (_distanceKm(current, island) <= _distanceKm(current, mainland)) {
      return const _FerryRoute(
        fromPoint: island,
        toPoint: mainland,
        fromName: 'Raja Tun Uda Ferry Terminal',
        toName: 'Sultan Abdul Halim Ferry Terminal',
      );
    }

    return const _FerryRoute(
      fromPoint: mainland,
      toPoint: island,
      fromName: 'Sultan Abdul Halim Ferry Terminal',
      toName: 'Raja Tun Uda Ferry Terminal',
    );
  }

  void _addBikeMarker(
    List<TransportRouteMapMarker> markers,
    Set<String> keys,
    _BikeStation station,
  ) {
    final String key = station.id.isNotEmpty
        ? station.id
        : station.stationNo != 0
        ? station.stationNo.toString()
        : '${station.latitude},'
              '${station.longitude}';

    if (!keys.add(key)) {
      return;
    }

    markers.add(
      TransportRouteMapMarker(
        type: TransportRouteMapMarkerType.linkBikeStation,
        title: station.name,
        point: TransportRouteMapPoint(
          latitude: station.latitude,
          longitude: station.longitude,
        ),
      ),
    );
  }

  List<TransportRouteMapMarker> _uniqueMarkers(
    List<TransportRouteMapMarker> markers,
  ) {
    final List<TransportRouteMapMarker> result = [];

    for (final TransportRouteMapMarker marker in markers) {
      final bool exists = result.any((TransportRouteMapMarker existing) {
        return existing.type == marker.type &&
            _samePoint(existing.point, marker.point);
      });

      if (!exists) {
        result.add(marker);
      }
    }

    return result;
  }

  TransportRouteMapPoint _pointFromStop(TransportGtfsStop stop) {
    return TransportRouteMapPoint(
      latitude: stop.latitude,
      longitude: stop.longitude,
    );
  }

  String _normaliseName(String? value) {
    return value
            ?.toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim() ??
        '';
  }

  bool _samePoint(TransportRouteMapPoint first, TransportRouteMapPoint second) {
    return _distanceKm(first, second) <= _samePointKm;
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
    const double radius = 6371.0;

    final double firstLatitude = latitude1 * math.pi / 180;

    final double secondLatitude = latitude2 * math.pi / 180;

    final double latitudeDifference = (latitude2 - latitude1) * math.pi / 180;

    final double longitudeDifference =
        (longitude2 - longitude1) * math.pi / 180;

    final double value =
        math.sin(latitudeDifference / 2) * math.sin(latitudeDifference / 2) +
        math.cos(firstLatitude) *
            math.cos(secondLatitude) *
            math.sin(longitudeDifference / 2) *
            math.sin(longitudeDifference / 2);

    return radius * 2 * math.atan2(math.sqrt(value), math.sqrt(1 - value));
  }

  static double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  static int _toInt(dynamic value) {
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

    final String text = value.toString().toLowerCase().trim();

    if (text == 'true' || text == '1' || text == 'yes') {
      return true;
    }

    if (text == 'false' || text == '0' || text == 'no') {
      return false;
    }

    return defaultValue;
  }
}

class _BusRoute {
  final TransportGtfsStop fromStop;

  final TransportGtfsStop toStop;

  final TransportRouteMapPoint fromPoint;

  final TransportRouteMapPoint toPoint;

  final List<TransportRouteMapPoint> points;

  const _BusRoute({
    required this.fromStop,
    required this.toStop,
    required this.fromPoint,
    required this.toPoint,
    required this.points,
  });
}

class _BikeRoute {
  final _BikeStation from;

  final _BikeStation to;

  final TransportRouteMapPoint fromPoint;

  final TransportRouteMapPoint toPoint;

  const _BikeRoute({
    required this.from,
    required this.to,
    required this.fromPoint,
    required this.toPoint,
  });
}

class _BikeStation {
  final String id;

  final int stationNo;

  final String name;

  final double latitude;

  final double longitude;

  const _BikeStation({
    required this.id,
    required this.stationNo,
    required this.name,
    required this.latitude,
    required this.longitude,
  });
}

class _FerryRoute {
  final TransportRouteMapPoint fromPoint;

  final TransportRouteMapPoint toPoint;

  final String fromName;

  final String toName;

  const _FerryRoute({
    required this.fromPoint,
    required this.toPoint,
    required this.fromName,
    required this.toName,
  });
}
