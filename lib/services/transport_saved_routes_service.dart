import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_saved_route_model.dart';

class TransportSavedRoutesService {
  static const double _duplicateCoordinateTolerance = 0.00015;

  final SupabaseClient _client;

  TransportSavedRoutesService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<List<TransportSavedTransportationRoute>>
  loadTransportationRoutes() async {
    final String userId = _requireUserId();

    final dynamic response = await _client
        .from('saved_transport_recommendation')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final List<dynamic> rows = response is List ? response : <dynamic>[];

    return rows.whereType<Map>().map((Map row) {
      return TransportSavedTransportationRoute.fromMap(
        Map<String, dynamic>.from(row),
      );
    }).toList();
  }

  Future<List<TransportSavedOptimizedRoute>> loadOptimizedRoutes() async {
    final String userId = _requireUserId();

    final dynamic response = await _client
        .from('saved_transport_optimized_route')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final List<dynamic> rows = response is List ? response : <dynamic>[];

    return rows.whereType<Map>().map((Map row) {
      return TransportSavedOptimizedRoute.fromMap(
        Map<String, dynamic>.from(row),
      );
    }).toList();
  }

  Future<void> deleteTransportationRoute(String savedRouteId) async {
    final String userId = _requireUserId();

    try {
      await _client
          .from('saved_transport_recommendation_segment')
          .delete()
          .eq('saved_recommendation_id', savedRouteId);
    } catch (_) {}

    await _client
        .from('saved_transport_recommendation')
        .delete()
        .eq('saved_recommendation_id', savedRouteId)
        .eq('user_id', userId);
  }

  Future<void> deleteOptimizedRoute(String savedRouteId) async {
    final String userId = _requireUserId();

    await _client
        .from('saved_transport_optimized_route')
        .delete()
        .eq('saved_optimized_route_id', savedRouteId)
        .eq('user_id', userId);
  }

  Future<void> saveOptimizedPlan({
    required TransportMultiDestinationPlan plan,
  }) async {
    final String userId = _requireUserId();

    final List<Map<String, dynamic>> destinations = [];

    for (int index = 0; index < plan.optimisedDestinations.length; index++) {
      final location = plan.optimisedDestinations[index];
      final leg = plan.legs[index];
      final recommendation = leg.selectedRecommendation;

      destinations.add({
        'name': location.name,
        'latitude': location.latitude,
        'longitude': location.longitude,
        'transport_mode': recommendation.databaseMode,
        'route_summary': recommendation.routeSummary,
      });
    }

    final bool duplicate = await _optimizedRouteAlreadySaved(
      userId: userId,
      originLatitude: plan.origin.latitude,
      originLongitude: plan.origin.longitude,
      destinations: destinations,
    );

    if (duplicate) {
      throw Exception('This optimized route has already been saved.');
    }

    double totalDistanceKm = 0;
    double totalDurationMinutes = 0;
    double totalCost = 0;

    bool unknownCost = false;

    for (final TransportMultiDestinationLeg leg in plan.legs) {
      final recommendation = leg.selectedRecommendation;

      totalDistanceKm += recommendation.totalDistanceKm;

      totalDurationMinutes += recommendation.totalDurationMinutes;

      final double? cost = recommendation.estimatedCost;

      if (cost == null) {
        unknownCost = true;
      } else {
        totalCost += cost;
      }
    }

    await _client.from('saved_transport_optimized_route').insert({
      'user_id': userId,
      'origin_name': plan.origin.name,
      'origin_latitude': plan.origin.latitude,
      'origin_longitude': plan.origin.longitude,
      'destinations': destinations,
      'stop_count': destinations.length,
      'total_distance_km': totalDistanceKm,
      'estimated_duration_minutes': totalDurationMinutes.round(),
      'estimated_cost': unknownCost ? null : totalCost,
    });
  }

  Future<bool> _optimizedRouteAlreadySaved({
    required String userId,
    required double originLatitude,
    required double originLongitude,
    required List<Map<String, dynamic>> destinations,
  }) async {
    final dynamic response = await _client
        .from('saved_transport_optimized_route')
        .select(
      'origin_latitude, origin_longitude, destinations, stop_count',
    )
        .eq('user_id', userId)
        .eq('stop_count', destinations.length);

    final List<dynamic> rows = response is List ? response : <dynamic>[];

    for (final dynamic rawRow in rows) {
      if (rawRow is! Map) {
        continue;
      }

      final Map<String, dynamic> row = Map<String, dynamic>.from(rawRow);

      final double? savedOriginLatitude = _toDouble(row['origin_latitude']);
      final double? savedOriginLongitude = _toDouble(row['origin_longitude']);

      if (savedOriginLatitude == null || savedOriginLongitude == null) {
        continue;
      }

      if (!_sameCoordinate(originLatitude, savedOriginLatitude) ||
          !_sameCoordinate(originLongitude, savedOriginLongitude)) {
        continue;
      }

      final List<Map<String, dynamic>> savedDestinations =
      _destinationList(row['destinations']);

      if (savedDestinations.length != destinations.length) {
        continue;
      }

      bool sameSequence = true;

      for (int index = 0; index < destinations.length; index++) {
        final Map<String, dynamic> current = destinations[index];
        final Map<String, dynamic> saved = savedDestinations[index];

        final double? currentLatitude = _toDouble(current['latitude']);
        final double? currentLongitude = _toDouble(current['longitude']);
        final double? savedLatitude = _toDouble(saved['latitude']);
        final double? savedLongitude = _toDouble(saved['longitude']);

        final String currentMode =
            current['transport_mode']?.toString().trim() ?? '';
        final String savedMode =
            saved['transport_mode']?.toString().trim() ?? '';

        final String currentRouteSummary =
            current['route_summary']?.toString().trim() ?? '';
        final String savedRouteSummary =
            saved['route_summary']?.toString().trim() ?? '';

        if (currentLatitude == null ||
            currentLongitude == null ||
            savedLatitude == null ||
            savedLongitude == null ||
            !_sameCoordinate(currentLatitude, savedLatitude) ||
            !_sameCoordinate(currentLongitude, savedLongitude) ||
            currentMode != savedMode ||
            currentRouteSummary != savedRouteSummary) {
          sameSequence = false;
          break;
        }
      }

      if (sameSequence) {
        return true;
      }
    }

    return false;
  }

  List<Map<String, dynamic>> _destinationList(dynamic value) {
    if (value is! List) {
      return <Map<String, dynamic>>[];
    }

    return value.whereType<Map>().map((Map item) {
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  bool _sameCoordinate(double first, double second) {
    return (first - second).abs() <= _duplicateCoordinateTolerance;
  }

  double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  String _requireUserId() {
    final String? userId = _client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in to view saved routes.');
    }

    return userId;
  }
}
