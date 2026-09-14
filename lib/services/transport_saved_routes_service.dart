import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_saved_route_model.dart';

class TransportSavedRoutesService {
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

    final List<Map<String, dynamic>> destinations = plan.optimisedDestinations
        .map((location) {
          return {
            'name': location.name,
            'latitude': location.latitude,
            'longitude': location.longitude,
          };
        })
        .toList();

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

  String _requireUserId() {
    final String? userId = _client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please sign in to view saved routes.');
    }

    return userId;
  }
}
