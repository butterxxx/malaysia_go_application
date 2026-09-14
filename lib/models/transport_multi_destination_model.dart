import 'transport_location_model.dart';
import 'transport_recommendation_model.dart';
import 'transport_route_map_model.dart';

class TransportMultiDestinationLeg {
  final int index;

  final TransportLocationModel from;
  final TransportLocationModel to;

  final List<TransportRecommendationModel> recommendations;

  final TransportRecommendationModel selectedRecommendation;

  final TransportRouteMapData? selectedMapData;

  const TransportMultiDestinationLeg({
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

  TransportMultiDestinationLeg copyWith({
    TransportRecommendationModel? selectedRecommendation,
    TransportRouteMapData? selectedMapData,
  }) {
    return TransportMultiDestinationLeg(
      index: index,
      from: from,
      to: to,
      recommendations: recommendations,
      selectedRecommendation:
          selectedRecommendation ?? this.selectedRecommendation,
      selectedMapData: selectedMapData ?? this.selectedMapData,
    );
  }
}

class TransportMultiDestinationPlan {
  final TransportLocationModel origin;

  final List<TransportLocationModel> originalDestinations;

  final List<TransportLocationModel> optimisedDestinations;

  final List<TransportMultiDestinationLeg> legs;

  final DateTime planningStartTime;

  final double optimisationDistanceKm;
  final double optimisationTravelMinutes;

  const TransportMultiDestinationPlan({
    required this.origin,
    required this.originalDestinations,
    required this.optimisedDestinations,
    required this.legs,
    required this.planningStartTime,
    required this.optimisationDistanceKm,
    required this.optimisationTravelMinutes,
  });

  int get destinationCount {
    return optimisedDestinations.length;
  }

  double get totalTravelMinutes {
    return legs.fold(0, (double total, TransportMultiDestinationLeg leg) {
      return total + leg.selectedRecommendation.totalDurationMinutes;
    });
  }

  double get totalDistanceKm {
    return legs.fold(0, (double total, TransportMultiDestinationLeg leg) {
      return total + leg.selectedRecommendation.totalDistanceKm;
    });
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

  int get totalTransfers {
    return legs.fold(0, (int total, TransportMultiDestinationLeg leg) {
      return total + leg.selectedRecommendation.transferCount;
    });
  }

  double get totalWalkingDistanceKm {
    return legs.fold(0, (double total, TransportMultiDestinationLeg leg) {
      return total + leg.selectedRecommendation.walkingDistanceKm;
    });
  }

  DateTime travelOnlyArrivalForLeg(int legIndex) {
    DateTime value = planningStartTime;

    for (int index = 0; index <= legIndex && index < legs.length; index++) {
      value = value.add(
        Duration(
          seconds:
              (legs[index].selectedRecommendation.totalDurationMinutes * 60)
                  .round(),
        ),
      );
    }

    return value;
  }

  TransportMultiDestinationPlan copyWith({
    List<TransportMultiDestinationLeg>? legs,
  }) {
    return TransportMultiDestinationPlan(
      origin: origin,
      originalDestinations: originalDestinations,
      optimisedDestinations: optimisedDestinations,
      legs: legs ?? this.legs,
      planningStartTime: planningStartTime,
      optimisationDistanceKm: optimisationDistanceKm,
      optimisationTravelMinutes: optimisationTravelMinutes,
    );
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

  double get score {
    return durationMinutes + distanceKm * 1.5;
  }
}
