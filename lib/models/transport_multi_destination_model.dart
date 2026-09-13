import 'transport_location_model.dart';
import 'transport_recommendation_model.dart';
import 'transport_route_map_model.dart';

class TransportMultiDestinationLeg {
  final int index;

  final TransportLocationModel from;
  final TransportLocationModel to;

  final List<TransportRecommendationModel> recommendations;

  TransportRecommendationModel selectedRecommendation;

  TransportRouteMapData? selectedMapData;

  TransportMultiDestinationLeg({
    required this.index,
    required this.from,
    required this.to,
    required this.recommendations,
    required this.selectedRecommendation,
    this.selectedMapData,
  });

  TransportRecommendationModel get bestRecommendation {
    return recommendations.first;
  }

  bool get isUsingBest {
    return selectedRecommendation.id == bestRecommendation.id;
  }
}

class TransportMultiDestinationPlan {
  final TransportLocationModel origin;

  final List<TransportLocationModel> originalDestinations;

  final List<TransportLocationModel> optimisedDestinations;

  final List<TransportMultiDestinationLeg> legs;

  final double optimisationDistanceKm;

  final double optimisationTravelMinutes;

  const TransportMultiDestinationPlan({
    required this.origin,
    required this.originalDestinations,
    required this.optimisedDestinations,
    required this.legs,
    required this.optimisationDistanceKm,
    required this.optimisationTravelMinutes,
  });

  int get destinationCount {
    return optimisedDestinations.length;
  }

  double get totalTravelMinutes {
    double total = 0;

    for (final TransportMultiDestinationLeg leg in legs) {
      total += leg.selectedRecommendation.totalDurationMinutes;
    }

    return total;
  }

  double get totalDistanceKm {
    double total = 0;

    for (final TransportMultiDestinationLeg leg in legs) {
      total += leg.selectedRecommendation.totalDistanceKm;
    }

    return total;
  }

  double get totalWalkingDistanceKm {
    double total = 0;

    for (final TransportMultiDestinationLeg leg in legs) {
      total += leg.selectedRecommendation.walkingDistanceKm;
    }

    return total;
  }

  int get totalTransfers {
    int total = 0;

    for (final TransportMultiDestinationLeg leg in legs) {
      total += leg.selectedRecommendation.transferCount;
    }

    return total;
  }

  double? get totalEstimatedCost {
    double total = 0;

    for (final TransportMultiDestinationLeg leg in legs) {
      final double? cost = leg.selectedRecommendation.estimatedCost;

      if (cost == null) {
        return null;
      }

      total += cost;
    }

    return total;
  }

  List<TransportRouteMapSection> get overviewSections {
    final List<TransportRouteMapSection> result = [];

    for (final TransportMultiDestinationLeg leg in legs) {
      final TransportRouteMapData? mapData = leg.selectedMapData;

      if (mapData == null) {
        continue;
      }

      result.addAll(mapData.sections);
    }

    return result;
  }

  List<TransportRouteMapPoint> get overviewPoints {
    final List<TransportRouteMapPoint> result = [];

    for (final TransportMultiDestinationLeg leg in legs) {
      final TransportRouteMapData? mapData = leg.selectedMapData;

      if (mapData == null) {
        continue;
      }

      result.addAll(mapData.allPoints);
    }

    return result;
  }
}

class TransportMultiDestinationPairMetric {
  final TransportLocationModel from;
  final TransportLocationModel to;

  final double distanceKm;
  final double durationMinutes;

  const TransportMultiDestinationPairMetric({
    required this.from,
    required this.to,
    required this.distanceKm,
    required this.durationMinutes,
  });

  double get optimisationScore {
    return durationMinutes + distanceKm * 1.5;
  }
}
