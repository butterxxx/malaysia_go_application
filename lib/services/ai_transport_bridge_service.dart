import '../models/transport_recommendation_model.dart';
import 'transport_recommendation_service.dart';

/// Thin adapter owned by the AI Travel Planner.
///
/// Transportation owns route/fare/GTFS facts. The AI planner only consumes
/// those facts and decides which option best matches the user's preference.
class AITransportBridgeService {
  final TransportRecommendationService transportService;

  final Map<String, List<TransportRecommendationModel>> _cache = {};

  AITransportBridgeService({
    TransportRecommendationService? transportService,
  }) : transportService =
      transportService ?? TransportRecommendationService();

  Future<List<TransportRecommendationModel>> getOptions({
    required double fromLatitude,
    required double fromLongitude,
    required double toLatitude,
    required double toLongitude,
    DateTime? departureTime,
  }) async {
    final DateTime effectiveTime = departureTime ?? DateTime.now();

    final String cacheKey =
        '${fromLatitude.toStringAsFixed(5)},'
        '${fromLongitude.toStringAsFixed(5)}>'
        '${toLatitude.toStringAsFixed(5)},'
        '${toLongitude.toStringAsFixed(5)}@'
        '${effectiveTime.year}-${effectiveTime.month}-${effectiveTime.day}-'
        '${effectiveTime.hour}';

    final List<TransportRecommendationModel>? cached =
    _cache[cacheKey];

    if (cached != null) {
      return cached;
    }

    final List<TransportRecommendationModel> result =
    await transportService.getRecommendations(
      originLatitude: fromLatitude,
      originLongitude: fromLongitude,
      destinationLatitude: toLatitude,
      destinationLongitude: toLongitude,
      departureTime: departureTime,
    );

    _cache[cacheKey] = result;
    return result;
  }

  TransportRecommendationModel? recommend({
    required List<TransportRecommendationModel> options,
    required String preference,
  }) {
    if (options.isEmpty) return null;

    final value = preference.trim().toLowerCase();
    final sorted = [...options];

    double score(TransportRecommendationModel option) {
      final mode = option.databaseMode.toLowerCase();
      final cost = option.estimatedCost;
      final minutes = option.totalDurationMinutes;
      final walking = option.walkingDistanceKm;
      final transfers = option.transferCount;

      if (value == 'prefer walking') {
        return (mode == 'walking' || mode == 'walk' ? -1000 : 0) +
            minutes + transfers * 8;
      }

      if (value == 'prefer public transport') {
        return (mode == 'public_transport' ||
            mode == 'transit' ||
            mode == 'bus'
            ? -1000
            : 0) +
            minutes + walking * 5 + transfers * 7;
      }

      if (value == 'lowest cost') {
        return (cost ?? 9999) * 100 + minutes + transfers * 5;
      }

      if (value == 'prefer driving') {
        // The teammate TransportationRecommendationService currently
        // owns walking / bus / ferry recommendations. Driving stays
        // in the Geoapify road-routing layer, so do not manufacture a
        // fake driving option here.
        return option.rankingScore + 10000;
      }

      // Smart / Recommended: use Transportation module's own ranking.
      // estimatedCost already includes bus/ferry fare when supplied by
      // that service.
      return option.rankingScore;
    }

    sorted.sort((a, b) => score(a).compareTo(score(b)));
    return sorted.first;
  }

  void applyToIncomingStop({
    required Map<String, dynamic> stop,
    required TransportRecommendationModel recommendation,
  }) {
    stop['transport_mode'] = recommendation.databaseMode;
    stop['travel_minutes'] = recommendation.totalDurationMinutes.round();
    stop['distance_km'] = recommendation.totalDistanceKm;
    // IMPORTANT: BudgetPlanPage sums this field for every itinerary leg.
    // Public bus/ferry recommendations therefore contribute their real
    // Transportation-module estimated fare immediately after selection.
    stop['estimated_transport_cost'] = recommendation.estimatedCost;
    stop['transport_cost_status'] =
    recommendation.estimatedCost == null ? 'pending' : 'estimated';
    stop['transport_route_summary'] = recommendation.routeSummary;
    stop['transport_recommendation_id'] = recommendation.id;
    stop['transport_payload'] = recommendation.toPayload();
    stop['routing_source'] = 'transportation_module';

    // The provided Transportation service currently does not expose route
    // geometry. Clear old geometry rather than drawing a stale road line.
    stop['route_geometry'] = null;
  }
}
