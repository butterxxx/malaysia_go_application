import 'dart:math' as math;

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/transport_gtfs_model.dart';

class TransportGtfsScheduledTrip {
  final TransportGtfsTrip trip;
  final TransportGtfsRoute route;
  final TransportGtfsStopTime boardingStopTime;

  final DateTime serviceDate;
  final DateTime departureTime;

  const TransportGtfsScheduledTrip({
    required this.trip,
    required this.route,
    required this.boardingStopTime,
    required this.serviceDate,
    required this.departureTime,
  });
}

class TransportGtfsService {
  static final TransportGtfsService _instance =
  TransportGtfsService._internal();

  factory TransportGtfsService() {
    return _instance;
  }

  TransportGtfsService._internal();

  bool _loaded = false;
  bool _shapesLoaded = false;

  Future<void>? _loadingFuture;
  Future<void>? _shapeLoadingFuture;

  bool get isLoaded => _loaded;
  bool get areShapesLoaded => _shapesLoaded;

  final Map<String, TransportGtfsAgency> _agencies = {};

  final Map<String, TransportGtfsStop> _stops = {};

  final Map<String, TransportGtfsRoute> _routes = {};

  final Map<String, TransportGtfsTrip> _trips = {};

  final Map<String, TransportGtfsCalendar> _calendars = {};

  final Map<String, List<TransportGtfsCalendarDate>> _calendarDatesByService =
  {};

  final Map<String, List<TransportGtfsStopTime>> _stopTimesByTrip = {};

  final Map<String, List<TransportGtfsStopTime>> _stopTimesByStop = {};

  final Map<String, List<TransportGtfsTrip>> _tripsByRoute = {};

  final Map<String, Set<String>> _tripIdsByStop = {};

  final Map<String, Set<String>> _routeIdsByStop = {};

  final Map<String, List<TransportGtfsShapePoint>> _shapePointsByShapeId = {};

  List<TransportGtfsAgency> get agencies => _agencies.values.toList();

  List<TransportGtfsStop> get stops => _stops.values.toList();

  List<TransportGtfsRoute> get routes => _routes.values.toList();

  List<TransportGtfsTrip> get trips => _trips.values.toList();

  int get stopCount => _stops.length;

  int get routeCount => _routes.length;

  int get tripCount => _trips.length;

  int get shapeCount => _shapePointsByShapeId.length;

  Future<void> ensureLoaded() {
    if (_loaded) {
      return Future.value();
    }

    _loadingFuture ??= _loadGtfs();

    return _loadingFuture!;
  }

  Future<void> ensureShapesLoaded() {
    if (_shapesLoaded) {
      return Future.value();
    }

    _shapeLoadingFuture ??= _loadShapes();

    return _shapeLoadingFuture!;
  }

  Future<void> _loadGtfs() async {
    try {
      final List<dynamic> smallFiles = await Future.wait<dynamic>([
        _loadCsv('assets/gtfs/agency.txt', optional: true),
        _loadCsv('assets/gtfs/stops.txt'),
        _loadCsv('assets/gtfs/routes.txt'),
        _loadCsv('assets/gtfs/trips.txt'),
        _loadCsv('assets/gtfs/calendar.txt', optional: true),
        _loadCsv('assets/gtfs/calendar_dates.txt', optional: true),
      ]);

      final List<Map<String, String>> agencyRows =
      smallFiles[0] as List<Map<String, String>>;

      final List<Map<String, String>> stopRows =
      smallFiles[1] as List<Map<String, String>>;

      final List<Map<String, String>> routeRows =
      smallFiles[2] as List<Map<String, String>>;

      final List<Map<String, String>> tripRows =
      smallFiles[3] as List<Map<String, String>>;

      final List<Map<String, String>> calendarRows =
      smallFiles[4] as List<Map<String, String>>;

      final List<Map<String, String>> calendarDateRows =
      smallFiles[5] as List<Map<String, String>>;

      _parseAgencies(agencyRows);

      _parseStops(stopRows);

      _parseRoutes(routeRows);

      _parseTrips(tripRows);

      _parseCalendar(calendarRows);

      _parseCalendarDates(calendarDateRows);

      final List<Map<String, String>> stopTimeRows = await _loadCsv(
        'assets/gtfs/stop_times.txt',
      );

      _parseStopTimes(stopTimeRows);

      _buildIndexes();

      _loaded = true;

      debugPrint('GTFS loaded successfully.');

      debugPrint('Stops: ${_stops.length}');

      debugPrint('Routes: ${_routes.length}');

      debugPrint('Trips: ${_trips.length}');

      debugPrint('Trips with stop times: ${_stopTimesByTrip.length}');
    } catch (_) {
      _loadingFuture = null;

      rethrow;
    }
  }

  Future<void> _loadShapes() async {
    try {
      final List<Map<String, String>> rows = await _loadCsv(
        'assets/gtfs/shapes.txt',
      );

      _shapePointsByShapeId.clear();

      for (final Map<String, String> row in rows) {
        final TransportGtfsShapePoint point = TransportGtfsShapePoint.fromMap(
          row,
        );

        if (point.shapeId.isEmpty ||
            point.latitude == 0 ||
            point.longitude == 0) {
          continue;
        }

        _shapePointsByShapeId.putIfAbsent(point.shapeId, () => []).add(point);
      }

      for (final List<TransportGtfsShapePoint> points
      in _shapePointsByShapeId.values) {
        points.sort((TransportGtfsShapePoint a, TransportGtfsShapePoint b) {
          return a.sequence.compareTo(b.sequence);
        });
      }

      _shapesLoaded = true;

      debugPrint('GTFS shapes loaded successfully.');

      debugPrint('Shapes: ${_shapePointsByShapeId.length}');
    } catch (_) {
      _shapeLoadingFuture = null;

      rethrow;
    }
  }

  void _parseAgencies(List<Map<String, String>> rows) {
    _agencies.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsAgency agency = TransportGtfsAgency.fromMap(row);

      if (agency.agencyName.isEmpty) {
        continue;
      }

      final String id = agency.agencyId.isNotEmpty
          ? agency.agencyId
          : agency.agencyName;

      _agencies[id] = agency;
    }
  }

  void _parseStops(List<Map<String, String>> rows) {
    _stops.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsStop stop = TransportGtfsStop.fromMap(row);

      if (stop.stopId.isEmpty || stop.latitude == 0 || stop.longitude == 0) {
        continue;
      }

      _stops[stop.stopId] = stop;
    }
  }

  void _parseRoutes(List<Map<String, String>> rows) {
    _routes.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsRoute route = TransportGtfsRoute.fromMap(row);

      if (route.routeId.isEmpty) {
        continue;
      }

      _routes[route.routeId] = route;
    }
  }

  void _parseTrips(List<Map<String, String>> rows) {
    _trips.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsTrip trip = TransportGtfsTrip.fromMap(row);

      if (trip.tripId.isEmpty || trip.routeId.isEmpty) {
        continue;
      }

      _trips[trip.tripId] = trip;
    }
  }

  void _parseCalendar(List<Map<String, String>> rows) {
    _calendars.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsCalendar calendar = TransportGtfsCalendar.fromMap(row);

      if (calendar.serviceId.isEmpty) {
        continue;
      }

      _calendars[calendar.serviceId] = calendar;
    }
  }

  void _parseCalendarDates(List<Map<String, String>> rows) {
    _calendarDatesByService.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsCalendarDate calendarDate =
      TransportGtfsCalendarDate.fromMap(row);

      if (calendarDate.serviceId.isEmpty) {
        continue;
      }

      _calendarDatesByService
          .putIfAbsent(calendarDate.serviceId, () => [])
          .add(calendarDate);
    }
  }

  void _parseStopTimes(List<Map<String, String>> rows) {
    _stopTimesByTrip.clear();

    for (final Map<String, String> row in rows) {
      final TransportGtfsStopTime stopTime = TransportGtfsStopTime.fromMap(row);

      if (stopTime.tripId.isEmpty || stopTime.stopId.isEmpty) {
        continue;
      }

      if (!_trips.containsKey(stopTime.tripId)) {
        continue;
      }

      if (!_stops.containsKey(stopTime.stopId)) {
        continue;
      }

      _stopTimesByTrip.putIfAbsent(stopTime.tripId, () => []).add(stopTime);
    }

    for (final List<TransportGtfsStopTime> times in _stopTimesByTrip.values) {
      times.sort((TransportGtfsStopTime a, TransportGtfsStopTime b) {
        return a.stopSequence.compareTo(b.stopSequence);
      });
    }
  }

  void _buildIndexes() {
    _stopTimesByStop.clear();

    _tripsByRoute.clear();

    _tripIdsByStop.clear();

    _routeIdsByStop.clear();

    for (final TransportGtfsTrip trip in _trips.values) {
      _tripsByRoute.putIfAbsent(trip.routeId, () => []).add(trip);
    }

    for (final MapEntry<String, List<TransportGtfsStopTime>> entry
    in _stopTimesByTrip.entries) {
      final String tripId = entry.key;

      final TransportGtfsTrip? trip = _trips[tripId];

      if (trip == null) {
        continue;
      }

      for (final TransportGtfsStopTime stopTime in entry.value) {
        _stopTimesByStop.putIfAbsent(stopTime.stopId, () => []).add(stopTime);

        _tripIdsByStop.putIfAbsent(stopTime.stopId, () => <String>{});

        _tripIdsByStop[stopTime.stopId]!.add(tripId);

        _routeIdsByStop.putIfAbsent(stopTime.stopId, () => <String>{});

        _routeIdsByStop[stopTime.stopId]!.add(trip.routeId);
      }
    }

    for (final List<TransportGtfsStopTime> stopTimes
    in _stopTimesByStop.values) {
      stopTimes.sort((TransportGtfsStopTime a, TransportGtfsStopTime b) {
        final int aTime = a.departureSeconds ?? a.arrivalSeconds ?? 999999;

        final int bTime = b.departureSeconds ?? b.arrivalSeconds ?? 999999;

        return aTime.compareTo(bTime);
      });
    }
  }

  TransportGtfsStop? getStopById(String stopId) {
    return _stops[stopId];
  }

  TransportGtfsRoute? getRouteById(String routeId) {
    return _routes[routeId];
  }

  TransportGtfsTrip? getTripById(String tripId) {
    return _trips[tripId];
  }

  List<TransportGtfsShapePoint> getShapePoints(String shapeId) {
    return List.unmodifiable(
      _shapePointsByShapeId[shapeId] ?? const <TransportGtfsShapePoint>[],
    );
  }

  List<TransportGtfsShapePoint> getShapePointsForTrip(String tripId) {
    final TransportGtfsTrip? trip = _trips[tripId];

    if (trip == null || trip.shapeId == null || trip.shapeId!.trim().isEmpty) {
      return const <TransportGtfsShapePoint>[];
    }

    return getShapePoints(trip.shapeId!);
  }

  List<TransportGtfsStopTime> getStopTimesForTrip(String tripId) {
    return List.unmodifiable(
      _stopTimesByTrip[tripId] ?? const <TransportGtfsStopTime>[],
    );
  }

  List<TransportGtfsStopTime> getStopTimesForStop(String stopId) {
    return List.unmodifiable(
      _stopTimesByStop[stopId] ?? const <TransportGtfsStopTime>[],
    );
  }

  List<TransportGtfsTrip> getTripsForRoute(String routeId) {
    return List.unmodifiable(
      _tripsByRoute[routeId] ?? const <TransportGtfsTrip>[],
    );
  }

  List<TransportGtfsTrip> getTripsForStop(String stopId, {DateTime? date}) {
    final Set<String> tripIds = _tripIdsByStop[stopId] ?? const <String>{};

    final List<TransportGtfsTrip> result = [];

    for (final String tripId in tripIds) {
      final TransportGtfsTrip? trip = _trips[tripId];

      if (trip == null) {
        continue;
      }

      if (date != null && !isServiceRunningOnDate(trip.serviceId, date)) {
        continue;
      }

      result.add(trip);
    }

    return result;
  }

  List<TransportGtfsRoute> getRoutesForStop(String stopId, {DateTime? date}) {
    if (date == null) {
      final Set<String> routeIds = _routeIdsByStop[stopId] ?? const <String>{};

      final List<TransportGtfsRoute> result = [];

      for (final String routeId in routeIds) {
        final TransportGtfsRoute? route = _routes[routeId];

        if (route != null) {
          result.add(route);
        }
      }

      result.sort(_compareRoutes);

      return result;
    }

    final List<TransportGtfsTrip> trips = getTripsForStop(stopId, date: date);

    final Set<String> routeIds = trips
        .map((TransportGtfsTrip trip) => trip.routeId)
        .toSet();

    final List<TransportGtfsRoute> result = [];

    for (final String routeId in routeIds) {
      final TransportGtfsRoute? route = _routes[routeId];

      if (route != null) {
        result.add(route);
      }
    }

    result.sort(_compareRoutes);

    return result;
  }

  bool isServiceRunningOnDate(String serviceId, DateTime date) {
    final DateTime target = DateTime(date.year, date.month, date.day);

    final List<TransportGtfsCalendarDate> exceptions =
        _calendarDatesByService[serviceId] ??
            const <TransportGtfsCalendarDate>[];

    for (final TransportGtfsCalendarDate exception in exceptions) {
      if (!_sameDate(exception.date, target)) {
        continue;
      }

      if (exception.serviceAdded) {
        return true;
      }

      if (exception.serviceRemoved) {
        return false;
      }
    }

    final TransportGtfsCalendar? calendar = _calendars[serviceId];

    if (calendar == null) {
      return true;
    }

    return calendar.runsOnWeekday(target.weekday);
  }

  List<TransportGtfsScheduledTrip> findNextTripsAtStop({
    required String stopId,
    required DateTime earliestTime,
    Set<String> excludeRouteIds = const <String>{},
    String? routeId,
    int limit = 8,
    double maxWaitMinutes = 90,
    int boardingBufferSeconds = 60,
  }) {
    final List<TransportGtfsStopTime> stopTimes =
        _stopTimesByStop[stopId] ?? const <TransportGtfsStopTime>[];

    if (stopTimes.isEmpty) {
      return [];
    }

    final DateTime boardingThreshold = earliestTime.add(
      Duration(seconds: boardingBufferSeconds),
    );

    final DateTime targetDate = DateTime(
      earliestTime.year,
      earliestTime.month,
      earliestTime.day,
    );

    final List<DateTime> serviceDates = [
      targetDate.subtract(const Duration(days: 1)),
      targetDate,
      targetDate.add(const Duration(days: 1)),
    ];

    final Map<String, TransportGtfsScheduledTrip> bestByPattern = {};

    for (final DateTime serviceDate in serviceDates) {
      for (final TransportGtfsStopTime stopTime in stopTimes) {
        final TransportGtfsTrip? trip = _trips[stopTime.tripId];

        if (trip == null) {
          continue;
        }

        if (routeId != null && trip.routeId != routeId) {
          continue;
        }

        if (excludeRouteIds.contains(trip.routeId)) {
          continue;
        }

        if (!isServiceRunningOnDate(trip.serviceId, serviceDate)) {
          continue;
        }

        final TransportGtfsRoute? route = _routes[trip.routeId];

        if (route == null) {
          continue;
        }

        final DateTime? departure = dateTimeForStopTime(
          stopTime: stopTime,
          serviceDate: serviceDate,
          preferDeparture: true,
        );

        if (departure == null) {
          continue;
        }

        if (departure.isBefore(boardingThreshold)) {
          continue;
        }

        final double waitMinutes =
            departure.difference(earliestTime).inSeconds / 60.0;

        if (waitMinutes < 0 || waitMinutes > maxWaitMinutes) {
          continue;
        }

        final String patternKey =
            '${trip.routeId}|'
            '${trip.directionId}|'
            '${trip.tripHeadsign ?? ''}';

        final TransportGtfsScheduledTrip candidate = TransportGtfsScheduledTrip(
          trip: trip,
          route: route,
          boardingStopTime: stopTime,
          serviceDate: serviceDate,
          departureTime: departure,
        );

        final TransportGtfsScheduledTrip? current = bestByPattern[patternKey];

        if (current == null ||
            candidate.departureTime.isBefore(current.departureTime)) {
          bestByPattern[patternKey] = candidate;
        }
      }
    }

    final List<TransportGtfsScheduledTrip> result =
    bestByPattern.values.toList()..sort((
        TransportGtfsScheduledTrip first,
        TransportGtfsScheduledTrip second,
        ) {
      return first.departureTime.compareTo(second.departureTime);
    });

    if (result.length > limit) {
      return result.take(limit).toList();
    }

    return result;
  }

  DateTime? dateTimeForStopTime({
    required TransportGtfsStopTime stopTime,
    required DateTime serviceDate,
    bool preferDeparture = false,
  }) {
    final int? seconds;

    if (preferDeparture) {
      seconds = stopTime.departureSeconds ?? stopTime.arrivalSeconds;
    } else {
      seconds = stopTime.arrivalSeconds ?? stopTime.departureSeconds;
    }

    if (seconds == null) {
      return null;
    }

    final DateTime midnight = DateTime(
      serviceDate.year,
      serviceDate.month,
      serviceDate.day,
    );

    return midnight.add(Duration(seconds: seconds));
  }

  List<TransportGtfsNearbyStop> findNearbyStops({
    required double latitude,
    required double longitude,
    double radiusKm = 2.0,
    int limit = 20,
  }) {
    final List<TransportGtfsNearbyStop> result = [];

    for (final TransportGtfsStop stop in _stops.values) {
      final double distanceKm = _distanceKm(
        latitude,
        longitude,
        stop.latitude,
        stop.longitude,
      );

      if (distanceKm > radiusKm) {
        continue;
      }

      result.add(TransportGtfsNearbyStop(stop: stop, distanceKm: distanceKm));
    }

    result.sort((TransportGtfsNearbyStop a, TransportGtfsNearbyStop b) {
      return a.distanceKm.compareTo(b.distanceKm);
    });

    if (result.length > limit) {
      return result.take(limit).toList();
    }

    return result;
  }

  List<TransportGtfsStop> getStopsForTrip(String tripId) {
    final List<TransportGtfsStopTime> stopTimes =
        _stopTimesByTrip[tripId] ?? const <TransportGtfsStopTime>[];

    final List<TransportGtfsStop> result = [];

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      final TransportGtfsStop? stop = _stops[stopTime.stopId];

      if (stop != null) {
        result.add(stop);
      }
    }

    return result;
  }

  TransportGtfsStopTime? findStopTimeInTrip({
    required String tripId,
    required String stopId,
    int? afterSequence,
  }) {
    final List<TransportGtfsStopTime> stopTimes =
        _stopTimesByTrip[tripId] ?? const <TransportGtfsStopTime>[];

    for (final TransportGtfsStopTime stopTime in stopTimes) {
      if (stopTime.stopId != stopId) {
        continue;
      }

      if (afterSequence != null && stopTime.stopSequence <= afterSequence) {
        continue;
      }

      return stopTime;
    }

    return null;
  }

  List<TransportGtfsTrip> findDirectTrips({
    required String originStopId,
    required String destinationStopId,
    DateTime? date,
  }) {
    final Set<String> originTrips =
        _tripIdsByStop[originStopId] ?? const <String>{};

    final Set<String> destinationTrips =
        _tripIdsByStop[destinationStopId] ?? const <String>{};

    final Set<String> sharedTrips = originTrips.intersection(destinationTrips);

    final List<TransportGtfsTrip> result = [];

    for (final String tripId in sharedTrips) {
      final TransportGtfsTrip? trip = _trips[tripId];

      if (trip == null) {
        continue;
      }

      if (date != null && !isServiceRunningOnDate(trip.serviceId, date)) {
        continue;
      }

      final TransportGtfsStopTime? originStopTime = findStopTimeInTrip(
        tripId: tripId,
        stopId: originStopId,
      );

      if (originStopTime == null) {
        continue;
      }

      final TransportGtfsStopTime? destinationStopTime = findStopTimeInTrip(
        tripId: tripId,
        stopId: destinationStopId,
        afterSequence: originStopTime.stopSequence,
      );

      if (destinationStopTime == null) {
        continue;
      }

      result.add(trip);
    }

    return result;
  }

  Future<List<Map<String, String>>> _loadCsv(
      String path, {
        bool optional = false,
      }) async {
    try {
      final String content = await rootBundle.loadString(path);

      if (content.trim().isEmpty) {
        return [];
      }

      return compute(_parseCsv, content);
    } catch (_) {
      if (optional) {
        return [];
      }

      rethrow;
    }
  }

  static int _compareRoutes(TransportGtfsRoute a, TransportGtfsRoute b) {
    final String first = a.displayName;

    final String second = b.displayName;

    final int? firstNumber = int.tryParse(
      first.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    final int? secondNumber = int.tryParse(
      second.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    if (firstNumber != null &&
        secondNumber != null &&
        firstNumber != secondNumber) {
      return firstNumber.compareTo(secondNumber);
    }

    return first.compareTo(second);
  }

  static bool _sameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static double _distanceKm(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    const double earthRadiusKm = 6371.0;

    final double latDifference = _radians(latitude2 - latitude1);

    final double lonDifference = _radians(longitude2 - longitude1);

    final double firstLatitude = _radians(latitude1);

    final double secondLatitude = _radians(latitude2);

    final double a =
        math.sin(latDifference / 2) * math.sin(latDifference / 2) +
            math.cos(firstLatitude) *
                math.cos(secondLatitude) *
                math.sin(lonDifference / 2) *
                math.sin(lonDifference / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusKm * c;
  }

  static double _radians(double value) {
    return value * math.pi / 180.0;
  }
}

List<Map<String, String>> _parseCsv(String content) {
  final String cleaned = content.replaceFirst('\uFEFF', '');

  final List<List<dynamic>> rows = const CsvToListConverter(
    shouldParseNumbers: false,
  ).convert(cleaned);

  if (rows.isEmpty) {
    return [];
  }

  final List<String> headers = rows.first
      .map((dynamic value) => value.toString().trim())
      .toList();

  final List<Map<String, String>> result = [];

  for (int rowIndex = 1; rowIndex < rows.length; rowIndex++) {
    final List<dynamic> row = rows[rowIndex];

    if (row.isEmpty) {
      continue;
    }

    final Map<String, String> item = {};

    for (int columnIndex = 0; columnIndex < headers.length; columnIndex++) {
      final String header = headers[columnIndex];

      if (header.isEmpty) {
        continue;
      }

      final String value = columnIndex < row.length
          ? row[columnIndex].toString().trim()
          : '';

      item[header] = value;
    }

    result.add(item);
  }

  return result;
}
