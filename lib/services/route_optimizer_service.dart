import 'dart:math';

import 'ai_travel_geoapify_service.dart';

enum RouteOptimizationMode {
  balanced,
  lessTravel,
  lessWalking,
  publicTransport,
  foodTiming,
}

extension RouteOptimizationModeLabel on RouteOptimizationMode {
  String get label {
    switch (this) {
      case RouteOptimizationMode.balanced:
        return 'Balanced';
      case RouteOptimizationMode.lessTravel:
        return 'Less Travel';
      case RouteOptimizationMode.lessWalking:
        return 'Less Walking';
      case RouteOptimizationMode.publicTransport:
        return 'Public Transport';
      case RouteOptimizationMode.foodTiming:
        return 'Food & Timing';
    }
  }
}

class RouteOptimizationSummary {
  final List<Map<String, dynamic>> stops;
  final int beforeTravelMinutes;
  final int afterTravelMinutes;
  final double beforeDistanceKm;
  final double afterDistanceKm;
  final RouteOptimizationMode mode;

  const RouteOptimizationSummary({
    required this.stops,
    required this.beforeTravelMinutes,
    required this.afterTravelMinutes,
    required this.beforeDistanceKm,
    required this.afterDistanceKm,
    required this.mode,
  });

  int get savedMinutes =>
      beforeTravelMinutes - afterTravelMinutes;

  double get savedDistanceKm =>
      beforeDistanceKm - afterDistanceKm;
}

class RouteOptimizerService {
  final AITravelGeoapifyService geoapifyService;

  RouteOptimizerService({
    AITravelGeoapifyService? geoapify,
  }) : geoapifyService =
      geoapify ?? AITravelGeoapifyService();

  static const double unreachablePenalty = 999999;
  static const int maxTwoOptIterations = 40;
  static const double fallbackSpeedKmH = 30;

  // ============================================================
  // PUBLIC: OPTIMIZE CURRENT DAY
  //
  // Meals and locked stops are treated as fixed boundaries.
  // Only flexible attraction segments are reordered.
  //
  // alternativeIndex allows the UI to cycle through other
  // feasible candidates when the user presses Optimize again.
  // ============================================================

  Future<List<Map<String, dynamic>>> optimizeDayRoute({
    required List<Map<String, dynamic>> stops,
    String mode = 'drive',
    bool keepFirstStop = false,
    double? originLatitude,
    double? originLongitude,
    RouteOptimizationMode optimizationMode =
        RouteOptimizationMode.balanced,
    int alternativeIndex = 0,
  }) async {
    final result = await optimizeDayRouteWithSummary(
      stops: stops,
      mode: mode,
      keepFirstStop: keepFirstStop,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      optimizationMode: optimizationMode,
      alternativeIndex: alternativeIndex,
    );

    return result.stops;
  }

  Future<RouteOptimizationSummary> optimizeDayRouteWithSummary({
    required List<Map<String, dynamic>> stops,
    String mode = 'drive',
    bool keepFirstStop = false,
    double? originLatitude,
    double? originLongitude,
    RouteOptimizationMode optimizationMode =
        RouteOptimizationMode.balanced,
    int alternativeIndex = 0,
  }) async {
    if (stops.isEmpty) {
      return RouteOptimizationSummary(
        stops: const [],
        beforeTravelMinutes: 0,
        afterTravelMinutes: 0,
        beforeDistanceKm: 0,
        afterDistanceKm: 0,
        mode: optimizationMode,
      );
    }

    final working = _copyStops(stops);
    _validateStops(working);

    final int beforeMinutes =
    calculateTravelMinutes(working);

    final double beforeDistance =
    calculateDistanceKm(working);

    if (working.length == 1) {
      _setStartStop(
        working.first,
        mode,
      );

      return RouteOptimizationSummary(
        stops: working,
        beforeTravelMinutes: beforeMinutes,
        afterTravelMinutes:
        calculateTravelMinutes(working),
        beforeDistanceKm: beforeDistance,
        afterDistanceKm:
        calculateDistanceKm(working),
        mode: optimizationMode,
      );
    }

    final String matrixMode =
    optimizationMode ==
        RouteOptimizationMode.publicTransport
        ? 'transit'
        : mode;

    final segments =
    _splitByFixedStops(
      working,
    );

    final List<Map<String, dynamic>> optimized = [];

    double? currentOriginLat = originLatitude;
    double? currentOriginLng = originLongitude;

    for (int segmentIndex = 0;
    segmentIndex < segments.length;
    segmentIndex++) {
      final segment =
      segments[segmentIndex];

      if (segment.isFixedStop) {
        final fixed =
        Map<String, dynamic>.from(
          segment.stops.first,
        );

        optimized.add(fixed);

        currentOriginLat =
            _toDouble(
              fixed['latitude'],
            );

        currentOriginLng =
            _toDouble(
              fixed['longitude'],
            );

        continue;
      }

      final optimizedSegment =
      await _optimizeFlexibleSegment(
        stops: segment.stops,
        mode: matrixMode,
        optimizationMode: optimizationMode,
        keepFirstStop:
        keepFirstStop &&
            optimized.isEmpty,
        originLatitude:
        currentOriginLat,
        originLongitude:
        currentOriginLng,
        alternativeIndex:
        alternativeIndex +
            segmentIndex,
      );

      optimized.addAll(
        optimizedSegment,
      );

      if (optimizedSegment.isNotEmpty) {
        final last =
            optimizedSegment.last;

        currentOriginLat =
            _toDouble(
              last['latitude'],
            );

        currentOriginLng =
            _toDouble(
              last['longitude'],
            );
      }
    }

    final recalculated =
    optimizationMode ==
        RouteOptimizationMode.publicTransport
        ? await recalculateWithSmartTransport(
      stops: optimized,
      travelStyle: 'Public Transport',
      preferLowCost: true,
      originLatitude:
      originLatitude,
      originLongitude:
      originLongitude,
    )
        : await recalculateOrderedRoute(
      stops: optimized,
      mode: mode,
      originLatitude:
      originLatitude,
      originLongitude:
      originLongitude,
    );

    return RouteOptimizationSummary(
      stops: recalculated,
      beforeTravelMinutes: beforeMinutes,
      afterTravelMinutes:
      calculateTravelMinutes(recalculated),
      beforeDistanceKm: beforeDistance,
      afterDistanceKm:
      calculateDistanceKm(recalculated),
      mode: optimizationMode,
    );
  }

  // ============================================================
  // FLEXIBLE SEGMENT OPTIMIZATION
  // ============================================================

  Future<List<Map<String, dynamic>>> _optimizeFlexibleSegment({
    required List<Map<String, dynamic>> stops,
    required String mode,
    required RouteOptimizationMode optimizationMode,
    required bool keepFirstStop,
    required int alternativeIndex,
    double? originLatitude,
    double? originLongitude,
  }) async {
    if (stops.length <= 1) {
      return _copyStops(stops);
    }

    final working =
    _copyStops(stops);

    // IMPORTANT:
    // The order is chosen from REAL route-matrix travel time,
    // not straight-line distance.
    //
    // Example:
    // 1 ---- 3 ---- 2 on the actual road
    //
    // If 1 -> 3 takes less time than 1 -> 2,
    // the result becomes 1 -> 3 -> 2.
    final RouteMatrixResult matrix =
    await _loadRouteMatrixWithFallback(
      stops: working,
      mode: mode,
    );

    int startIndex = 0;

    // For the first segment, keep stop #1 as the trip/day starting point.
    // For a segment after a fixed meal boundary, select the place that
    // is fastest to reach from that boundary.
    if (!keepFirstStop &&
        originLatitude != null &&
        originLongitude != null) {
      startIndex =
      await _nearestIndexFromExternalOrigin(
        stops: working,
        mode: mode,
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
      );
    }

    final List<int> order =
    _greedyNearestByTravelTime(
      count: working.length,
      matrix: matrix,
      start: startIndex,
      optimizationMode:
      optimizationMode,
    );

    return order
        .map(
          (index) =>
      Map<String, dynamic>.from(
        working[index],
      ),
    )
        .toList();
  }

  Future<int> _nearestIndexFromExternalOrigin({
    required List<Map<String, dynamic>> stops,
    required String mode,
    required double originLatitude,
    required double originLongitude,
  }) async {
    int bestIndex = 0;
    int bestMinutes =
        RouteMatrixResult.unreachableMinutes;
    double bestDistance =
        RouteMatrixResult.unreachableDistanceKm;

    for (int index = 0;
    index < stops.length;
    index++) {
      final stop =
      stops[index];

      try {
        final route =
        await geoapifyService.getRoute(
          fromLatitude:
          originLatitude,
          fromLongitude:
          originLongitude,
          toLatitude:
          _toDouble(
            stop['latitude'],
          ),
          toLongitude:
          _toDouble(
            stop['longitude'],
          ),
          mode: mode,
        );

        if (route.travelMinutes <
            bestMinutes ||
            (route.travelMinutes ==
                bestMinutes &&
                route.distanceKm <
                    bestDistance)) {
          bestMinutes =
              route.travelMinutes;
          bestDistance =
              route.distanceKm;
          bestIndex = index;
        }
      } catch (_) {
        final fallbackDistance =
        _haversineDistanceKm(
          originLatitude,
          originLongitude,
          _toDouble(
            stop['latitude'],
          ),
          _toDouble(
            stop['longitude'],
          ),
        );

        final fallbackMinutes =
        _fallbackTravelMinutes(
          fallbackDistance,
        );

        if (fallbackMinutes <
            bestMinutes ||
            (fallbackMinutes ==
                bestMinutes &&
                fallbackDistance <
                    bestDistance)) {
          bestMinutes =
              fallbackMinutes;
          bestDistance =
              fallbackDistance;
          bestIndex = index;
        }
      }
    }

    return bestIndex;
  }

  List<int> _greedyNearestByTravelTime({
    required int count,
    required RouteMatrixResult matrix,
    required int start,
    required RouteOptimizationMode optimizationMode,
  }) {
    if (count <= 0) {
      return [];
    }

    final Set<int> unvisited = {
      for (int i = 0;
      i < count;
      i++)
        i,
    };

    final List<int> order = [
      start,
    ];

    unvisited.remove(
      start,
    );

    int current = start;

    while (unvisited.isNotEmpty) {
      int? nearest;
      double bestScore =
          double.infinity;

      // Find the true nearest reachable option first.
      int nearestMinutes =
          RouteMatrixResult.unreachableMinutes;

      for (final candidate in unvisited) {
        final int minutes =
        matrix.timeBetween(
          current,
          candidate,
        );

        if (minutes <
            nearestMinutes) {
          nearestMinutes =
              minutes;
        }
      }

      for (final candidate
      in unvisited) {
        final int minutes =
        matrix.timeBetween(
          current,
          candidate,
        );

        final double distance =
        matrix.distanceBetween(
          current,
          candidate,
        );

        if (minutes >=
            RouteMatrixResult.unreachableMinutes ||
            distance >=
                RouteMatrixResult.unreachableDistanceKm) {
          continue;
        }

        // HARD near-first gate:
        // do not skip a nearby stop for a much farther one.
        //
        // A candidate may only compete when it is within a small
        // travel-time tolerance of the nearest reachable stop.
        final int toleranceMinutes =
        optimizationMode ==
            RouteOptimizationMode.publicTransport
            ? 4
            : 3;

        if (nearestMinutes <
            RouteMatrixResult.unreachableMinutes &&
            minutes >
                nearestMinutes +
                    toleranceMinutes) {
          continue;
        }

        double score;

        switch (optimizationMode) {
          case RouteOptimizationMode.lessTravel:
            score =
                minutes * 10000 +
                    distance * 10;
            break;

          case RouteOptimizationMode.lessWalking:
            score =
                minutes * 1000 +
                    distance * 8;
            break;

          case RouteOptimizationMode.publicTransport:
            score =
                minutes * 10000 +
                    distance;
            break;

          case RouteOptimizationMode.foodTiming:
            score =
                minutes * 10000 +
                    distance * 5;
            break;

          case RouteOptimizationMode.balanced:
            score =
                minutes * 10000 +
                    distance * 10;
            break;
        }

        if (score <
            bestScore) {
          bestScore = score;
          nearest = candidate;
        }
      }

      // If Geoapify says some matrix cells are unreachable,
      // choose the geographically nearest fallback rather than
      // appending all remaining stops in arbitrary order.
      nearest ??=
          _nearestFallbackIndex(
            current: current,
            candidates:
            unvisited,
            stopsCount: count,
            matrix: matrix,
          );

      order.add(
        nearest,
      );

      unvisited.remove(
        nearest,
      );

      current = nearest;
    }

    return order;
  }

  int _nearestFallbackIndex({
    required int current,
    required Set<int> candidates,
    required int stopsCount,
    required RouteMatrixResult matrix,
  }) {
    int? best;
    double bestDistance =
        double.infinity;

    for (final candidate
    in candidates) {
      final distance =
      matrix.distanceBetween(
        current,
        candidate,
      );

      if (distance <
          bestDistance) {
        bestDistance = distance;
        best = candidate;
      }
    }

    return best ??
        candidates.first;
  }

  // ============================================================
  // RECALCULATE EXISTING ORDER - DOES NOT REORDER
  // ============================================================

  Future<List<Map<String, dynamic>>> recalculateOrderedRoute({
    required List<Map<String, dynamic>> stops,
    String mode = 'drive',
    double? originLatitude,
    double? originLongitude,
  }) async {
    if (stops.isEmpty) {
      return [];
    }

    final working = _copyStops(stops);
    _validateStops(working);

    if (originLatitude != null &&
        originLongitude != null &&
        _validCoordinate(
          originLatitude,
          originLongitude,
        )) {
      await _applyRouteOrFallback(
        stop: working.first,
        fromLatitude: originLatitude,
        fromLongitude: originLongitude,
        toLatitude:
        _toDouble(
          working.first['latitude'],
        ),
        toLongitude:
        _toDouble(
          working.first['longitude'],
        ),
        mode: mode,
      );
    } else {
      _setStartStop(
        working.first,
        mode,
      );
    }

    for (int index = 1;
    index < working.length;
    index++) {
      final from =
      working[index - 1];

      final to =
      working[index];

      await _applyRouteOrFallback(
        stop: to,
        fromLatitude:
        _toDouble(
          from['latitude'],
        ),
        fromLongitude:
        _toDouble(
          from['longitude'],
        ),
        toLatitude:
        _toDouble(
          to['latitude'],
        ),
        toLongitude:
        _toDouble(
          to['longitude'],
        ),
        mode: mode,
      );
    }

    return working;
  }

  // ============================================================
  // SMART TRANSPORT - DOES NOT REORDER
  // ============================================================

  Future<List<Map<String, dynamic>>> recalculateWithSmartTransport({
    required List<Map<String, dynamic>> stops,
    String travelStyle = '',
    bool preferLowCost = false,
    double? originLatitude,
    double? originLongitude,
  }) async {
    if (stops.isEmpty) {
      return [];
    }

    final working = _copyStops(stops);
    _validateStops(working);

    if (originLatitude != null &&
        originLongitude != null &&
        _validCoordinate(
          originLatitude,
          originLongitude,
        )) {
      await _applySmartTransportOrFallback(
        stop: working.first,
        fromLatitude:
        originLatitude,
        fromLongitude:
        originLongitude,
        toLatitude:
        _toDouble(
          working.first['latitude'],
        ),
        toLongitude:
        _toDouble(
          working.first['longitude'],
        ),
        travelStyle:
        travelStyle,
        preferLowCost:
        preferLowCost,
      );
    } else {
      _setStartStop(
        working.first,
        'start',
      );
    }

    for (int index = 1;
    index < working.length;
    index++) {
      final previous =
      working[index - 1];

      final current =
      working[index];

      await _applySmartTransportOrFallback(
        stop: current,
        fromLatitude:
        _toDouble(
          previous['latitude'],
        ),
        fromLongitude:
        _toDouble(
          previous['longitude'],
        ),
        toLatitude:
        _toDouble(
          current['latitude'],
        ),
        toLongitude:
        _toDouble(
          current['longitude'],
        ),
        travelStyle:
        travelStyle,
        preferLowCost:
        preferLowCost,
      );
    }

    return working;
  }

  Future<void> _applySmartTransportOrFallback({
    required Map<String, dynamic> stop,
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    required String travelStyle,
    required bool preferLowCost,
  }) async {
    try {
      final option =
      await geoapifyService
          .chooseBestTransportMode(
        fromLatitude:
        fromLatitude,
        fromLongitude:
        fromLongitude,
        toLatitude:
        toLatitude,
        toLongitude:
        toLongitude,
        travelStyle:
        travelStyle,
        preferLowCost:
        preferLowCost,
      );

      if (option != null) {
        _applyTransportOption(
          stop,
          option,
        );
        return;
      }
    } catch (_) {}

    _applyFallbackRoute(
      stop: stop,
      fromLatitude:
      fromLatitude,
      fromLongitude:
      fromLongitude,
      toLatitude:
      toLatitude,
      toLongitude:
      toLongitude,
      mode: 'drive',
    );
  }

  // ============================================================
  // FIXED STOPS = MEALS OR USER-LOCKED STOPS
  // ============================================================

  List<_RouteSegment> _splitByFixedStops(
      List<Map<String, dynamic>> stops,
      ) {
    final List<_RouteSegment> segments = [];
    List<Map<String, dynamic>> buffer = [];

    for (final stop in stops) {
      if (_isFixedStop(stop)) {
        if (buffer.isNotEmpty) {
          segments.add(
            _RouteSegment(
              stops:
              List<Map<String, dynamic>>.from(
                buffer,
              ),
              isFixedStop:
              false,
            ),
          );
          buffer = [];
        }

        segments.add(
          _RouteSegment(
            stops: [
              Map<String, dynamic>.from(
                stop,
              ),
            ],
            isFixedStop:
            true,
          ),
        );
      } else {
        buffer.add(
          Map<String, dynamic>.from(
            stop,
          ),
        );
      }
    }

    if (buffer.isNotEmpty) {
      segments.add(
        _RouteSegment(
          stops:
          List<Map<String, dynamic>>.from(
            buffer,
          ),
          isFixedStop:
          false,
        ),
      );
    }

    return segments;
  }

  bool _isFixedStop(
      Map<String, dynamic> stop,
      ) {
    return _isMealStop(stop) ||
        stop['is_locked'] == true;
  }

  bool _isMealStop(
      Map<String, dynamic> stop,
      ) {
    final String itemType =
        stop['item_type']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    return const {
      'breakfast',
      'lunch',
      'dinner',
      'snack',
    }.contains(itemType);
  }

  // ============================================================
  // MATRIX FALLBACK
  // ============================================================

  Future<RouteMatrixResult> _loadRouteMatrixWithFallback({
    required List<Map<String, dynamic>> stops,
    required String mode,
  }) async {
    try {
      return await geoapifyService
          .getRouteMatrix(
        places: stops,
        mode: mode,
      );
    } catch (_) {
      return _buildFallbackMatrix(
        stops,
      );
    }
  }

  RouteMatrixResult _buildFallbackMatrix(
      List<Map<String, dynamic>> stops,
      ) {
    final List<List<int>> times = [];
    final List<List<double>> distances = [];

    for (int from = 0;
    from < stops.length;
    from++) {
      final List<int> timeRow = [];
      final List<double> distanceRow = [];

      for (int to = 0;
      to < stops.length;
      to++) {
        if (from == to) {
          timeRow.add(0);
          distanceRow.add(0);
          continue;
        }

        final fromLat =
        _toDouble(
          stops[from]['latitude'],
        );
        final fromLng =
        _toDouble(
          stops[from]['longitude'],
        );
        final toLat =
        _toDouble(
          stops[to]['latitude'],
        );
        final toLng =
        _toDouble(
          stops[to]['longitude'],
        );

        if (!_validCoordinate(
          fromLat,
          fromLng,
        ) ||
            !_validCoordinate(
              toLat,
              toLng,
            )) {
          timeRow.add(
            RouteMatrixResult.unreachableMinutes,
          );
          distanceRow.add(
            RouteMatrixResult.unreachableDistanceKm,
          );
          continue;
        }

        final distance =
        _haversineDistanceKm(
          fromLat,
          fromLng,
          toLat,
          toLng,
        );

        timeRow.add(
          _fallbackTravelMinutes(
            distance,
          ),
        );
        distanceRow.add(
          distance,
        );
      }

      times.add(timeRow);
      distances.add(distanceRow);
    }

    return RouteMatrixResult(
      travelMinutes: times,
      distanceKm: distances,
    );
  }

  // ============================================================
  // ORDER FROM EXTERNAL ORIGIN
  // ============================================================

  Future<List<int>> _buildOrderFromOrigin({
    required List<Map<String, dynamic>> stops,
    required RouteMatrixResult matrix,
    required String mode,
    required double originLatitude,
    required double originLongitude,
  }) async {
    int? bestFirst;
    int bestTime =
        RouteMatrixResult.unreachableMinutes;

    for (int index = 0;
    index < stops.length;
    index++) {
      try {
        final route =
        await geoapifyService
            .getRoute(
          fromLatitude:
          originLatitude,
          fromLongitude:
          originLongitude,
          toLatitude:
          _toDouble(
            stops[index]['latitude'],
          ),
          toLongitude:
          _toDouble(
            stops[index]['longitude'],
          ),
          mode: mode,
        );

        if (route.travelMinutes <
            bestTime) {
          bestTime =
              route.travelMinutes;
          bestFirst = index;
        }
      } catch (_) {}
    }

    bestFirst ??=
        _findCentralStartingPoint(
          count: stops.length,
          matrix: matrix,
        );

    return _nearestNeighbourFromStart(
      count: stops.length,
      matrix: matrix,
      start: bestFirst,
    );
  }

  // ============================================================
  // NEAREST NEIGHBOUR
  // ============================================================

  List<int> _nearestNeighbourOrder({
    required int count,
    required RouteMatrixResult matrix,
    required bool keepFirstStop,
  }) {
    if (count <= 0) {
      return [];
    }

    final int start =
    keepFirstStop
        ? 0
        : _findCentralStartingPoint(
      count: count,
      matrix: matrix,
    );

    return _nearestNeighbourFromStart(
      count: count,
      matrix: matrix,
      start: start,
    );
  }

  List<int> _nearestNeighbourFromStart({
    required int count,
    required RouteMatrixResult matrix,
    required int start,
  }) {
    final Set<int> unvisited = {
      for (int i = 0;
      i < count;
      i++)
        i,
    };

    final List<int> route = [
      start,
    ];

    unvisited.remove(start);
    int current = start;

    while (unvisited.isNotEmpty) {
      int? next;
      double bestCost =
          double.infinity;

      for (final candidate
      in unvisited) {
        final int minutes =
        matrix.timeBetween(
          current,
          candidate,
        );

        final double distance =
        matrix.distanceBetween(
          current,
          candidate,
        );

        if (minutes >=
            RouteMatrixResult.unreachableMinutes ||
            distance >=
                RouteMatrixResult.unreachableDistanceKm) {
          continue;
        }

        final cost =
            minutes +
                distance *
                    0.25;

        if (cost < bestCost) {
          bestCost = cost;
          next = candidate;
        }
      }

      if (next == null) {
        route.addAll(unvisited);
        break;
      }

      route.add(next);
      unvisited.remove(next);
      current = next;
    }

    return route;
  }

  int _findCentralStartingPoint({
    required int count,
    required RouteMatrixResult matrix,
  }) {
    if (count <= 1) {
      return 0;
    }

    int bestIndex = 0;
    double bestAverage =
        double.infinity;

    for (int from = 0;
    from < count;
    from++) {
      double total = 0;
      int valid = 0;

      for (int to = 0;
      to < count;
      to++) {
        if (from == to) {
          continue;
        }

        final minutes =
        matrix.timeBetween(
          from,
          to,
        );

        if (minutes <= 0 ||
            minutes >=
                RouteMatrixResult.unreachableMinutes) {
          continue;
        }

        total += minutes;
        valid++;
      }

      if (valid == 0) {
        continue;
      }

      final average =
          total / valid;

      if (average <
          bestAverage) {
        bestAverage = average;
        bestIndex = from;
      }
    }

    return bestIndex;
  }

  // ============================================================
  // 2-OPT
  // ============================================================

  List<int> _twoOptOptimize({
    required List<int> route,
    required RouteMatrixResult matrix,
    required bool keepFirstStop,
    required RouteOptimizationMode optimizationMode,
  }) {
    if (route.length < 4) {
      return List<int>.from(route);
    }

    List<int> best =
    List<int>.from(route);

    double bestCost =
    _routeCost(
      best,
      matrix,
      optimizationMode,
    );

    bool improved = true;
    int iteration = 0;

    while (improved &&
        iteration <
            maxTwoOptIterations) {
      improved = false;
      iteration++;

      final int firstIndex =
      keepFirstStop ? 1 : 0;

      for (int i = firstIndex;
      i < best.length - 1;
      i++) {
        for (int k = i + 1;
        k < best.length;
        k++) {
          final candidate =
          _twoOptSwap(
            best,
            i,
            k,
          );

          final candidateCost =
          _routeCost(
            candidate,
            matrix,
            optimizationMode,
          );

          if (candidateCost +
              0.01 <
              bestCost) {
            best = candidate;
            bestCost = candidateCost;
            improved = true;
          }
        }
      }
    }

    return best;
  }

  List<int> _twoOptSwap(
      List<int> route,
      int from,
      int to,
      ) {
    return [
      ...route.sublist(
        0,
        from,
      ),
      ...route
          .sublist(
        from,
        to + 1,
      )
          .reversed,
      ...route.sublist(
        to + 1,
      ),
    ];
  }

  double _routeCost(
      List<int> route,
      RouteMatrixResult matrix,
      RouteOptimizationMode optimizationMode,
      ) {
    if (route.length <= 1) {
      return 0;
    }

    double total = 0;

    for (int index = 1;
    index < route.length;
    index++) {
      final int from =
      route[index - 1];
      final int to =
      route[index];

      final int minutes =
      matrix.timeBetween(
        from,
        to,
      );

      final double distance =
      matrix.distanceBetween(
        from,
        to,
      );

      if (minutes >=
          RouteMatrixResult.unreachableMinutes ||
          distance >=
              RouteMatrixResult.unreachableDistanceKm) {
        return unreachablePenalty;
      }

      switch (optimizationMode) {
        case RouteOptimizationMode.balanced:
          total +=
              minutes +
                  distance *
                      0.25;
          break;

        case RouteOptimizationMode.lessTravel:
          total +=
              minutes *
                  1.35 +
                  distance *
                      0.45;
          break;

        case RouteOptimizationMode.lessWalking:
          total +=
              minutes +
                  distance *
                      0.95;
          break;

        case RouteOptimizationMode.publicTransport:
          total +=
              minutes *
                  1.15 +
                  distance *
                      0.15;
          break;

        case RouteOptimizationMode.foodTiming:
          total +=
              minutes +
                  distance *
                      0.30;
          break;
      }
    }

    return total;
  }

  // ============================================================
  // ROUTE/FALLBACK
  // ============================================================

  Future<void> _applyRouteOrFallback({
    required Map<String, dynamic> stop,
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    required String mode,
  }) async {
    try {
      final route =
      await geoapifyService
          .getRoute(
        fromLatitude:
        fromLatitude,
        fromLongitude:
        fromLongitude,
        toLatitude:
        toLatitude,
        toLongitude:
        toLongitude,
        mode:
        mode,
      );

      stop['distance_km'] =
          route.distanceKm;
      stop['travel_minutes'] =
          route.travelMinutes;
      stop['route_geometry'] =
          route.geometry;
      stop['routing_source'] =
          route.routingSource;
      stop['transport_mode'] =
          route.mode;
    } catch (_) {
      _applyFallbackRoute(
        stop: stop,
        fromLatitude:
        fromLatitude,
        fromLongitude:
        fromLongitude,
        toLatitude:
        toLatitude,
        toLongitude:
        toLongitude,
        mode: mode,
      );
    }
  }

  void _applyFallbackRoute({
    required Map<String, dynamic> stop,
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    required String mode,
  }) {
    final distance =
    _haversineDistanceKm(
      fromLatitude,
      fromLongitude,
      toLatitude,
      toLongitude,
    );

    stop['distance_km'] =
        distance;
    stop['travel_minutes'] =
        _fallbackTravelMinutes(
          distance,
        );
    stop['route_geometry'] =
    null;
    stop['routing_source'] =
    'fallback';
    stop['transport_mode'] =
        mode;
  }

  void _applyTransportOption(
      Map<String, dynamic> stop,
      TransportRouteOption option,
      ) {
    stop['distance_km'] =
        option.distanceKm;
    stop['travel_minutes'] =
        option.travelMinutes;
    stop['route_geometry'] =
        option.geometry;
    stop['routing_source'] =
    'geoapify';
    stop['transport_mode'] =
        option.mode;
  }

  void _setStartStop(
      Map<String, dynamic> stop,
      String mode,
      ) {
    stop['distance_km'] = 0.0;
    stop['travel_minutes'] = 0;
    stop['route_geometry'] = null;
    stop['routing_source'] = 'start';
    stop['transport_mode'] = mode;
  }

  // ============================================================
  // TOTALS
  // ============================================================

  int calculateTravelMinutes(
      List<Map<String, dynamic>> stops,
      ) {
    int total = 0;

    for (final stop in stops) {
      total +=
          _toInt(
            stop['travel_minutes'],
          );
    }

    return total;
  }

  double calculateDistanceKm(
      List<Map<String, dynamic>> stops,
      ) {
    double total = 0;

    for (final stop in stops) {
      total +=
          _toDouble(
            stop['distance_km'],
          );
    }

    return total;
  }

  // ============================================================
  // FALLBACK DISTANCE/TIME
  // ============================================================

  double _haversineDistanceKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    const double earthRadiusKm = 6371;

    final double dLat =
    _degreesToRadians(
      lat2 - lat1,
    );

    final double dLon =
    _degreesToRadians(
      lon2 - lon1,
    );

    final double a =
        sin(dLat / 2) *
            sin(dLat / 2) +
            cos(
              _degreesToRadians(lat1),
            ) *
                cos(
                  _degreesToRadians(lat2),
                ) *
                sin(dLon / 2) *
                sin(dLon / 2);

    final double c =
        2 *
            atan2(
              sqrt(a),
              sqrt(1 - a),
            );

    return earthRadiusKm * c;
  }

  double _degreesToRadians(
      double degrees,
      ) {
    return degrees *
        pi /
        180;
  }

  int _fallbackTravelMinutes(
      double distanceKm,
      ) {
    if (distanceKm <= 0) {
      return 0;
    }

    final int minutes =
    (distanceKm /
        fallbackSpeedKmH *
        60)
        .round();

    return minutes < 5
        ? 5
        : minutes;
  }

  // ============================================================
  // VALIDATION/COPY/NUMBER HELPERS
  // ============================================================

  void _validateStops(
      List<Map<String, dynamic>> stops,
      ) {
    for (final stop in stops) {
      final latitude =
      _toDouble(
        stop['latitude'],
      );

      final longitude =
      _toDouble(
        stop['longitude'],
      );

      if (!_validCoordinate(
        latitude,
        longitude,
      )) {
        throw Exception(
          'Invalid coordinates for '
              '${stop['name'] ?? 'place'}.',
        );
      }
    }
  }

  bool _validCoordinate(
      double latitude,
      double longitude,
      ) {
    return latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180 &&
        !(latitude == 0 &&
            longitude == 0);
  }

  List<Map<String, dynamic>> _copyStops(
      List<Map<String, dynamic>> stops,
      ) {
    return stops
        .map(
          (stop) =>
      Map<String, dynamic>.from(
        stop,
      ),
    )
        .toList();
  }

  double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  int _toInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}

class _RouteSegment {
  final List<Map<String, dynamic>> stops;
  final bool isFixedStop;

  const _RouteSegment({
    required this.stops,
    required this.isFixedStop,
  });
}
