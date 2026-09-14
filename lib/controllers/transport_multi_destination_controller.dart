import 'package:flutter/material.dart';

import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../services/transport_multi_destination_service.dart';
import '../services/transport_saved_routes_service.dart';

class TransportMultiDestinationController extends ChangeNotifier {
  final TransportMultiDestinationService service;

  final TransportSavedRoutesService savedRoutesService;

  final TransportLocationModel origin;

  final List<TransportLocationModel> destinations;

  TransportMultiDestinationPlan? plan;

  bool loading = false;
  bool saving = false;

  int? updatingLegIndex;

  String? errorMessage;

  TransportMultiDestinationController({
    required this.origin,
    required this.destinations,
    TransportMultiDestinationService? service,
    TransportSavedRoutesService? savedRoutesService,
  }) : service = service ?? TransportMultiDestinationService(),
       savedRoutesService = savedRoutesService ?? TransportSavedRoutesService();

  Future<void> loadPlan() async {
    if (loading) {
      return;
    }

    loading = true;
    errorMessage = null;

    notifyListeners();

    try {
      plan = await service.createPlan(
        origin: origin,
        destinations: destinations,
      );
    } catch (error) {
      plan = null;

      errorMessage = _errorText(error);
    } finally {
      loading = false;

      notifyListeners();
    }
  }

  Future<void> reoptimise() async {
    await loadPlan();
  }

  Future<void> applyRecommendation({
    required int legIndex,
    required TransportRecommendationModel recommendation,
  }) async {
    final TransportMultiDestinationPlan? currentPlan = plan;

    if (currentPlan == null) {
      return;
    }

    if (legIndex < 0 || legIndex >= currentPlan.legs.length) {
      return;
    }

    final TransportMultiDestinationLeg currentLeg = currentPlan.legs[legIndex];

    if (currentLeg.selectedRecommendation.id == recommendation.id) {
      return;
    }

    updatingLegIndex = legIndex;

    errorMessage = null;

    notifyListeners();

    try {
      final TransportMultiDestinationLeg updatedLeg = await service
          .changeRecommendation(
            leg: currentLeg,
            recommendation: recommendation,
          );

      final List<TransportMultiDestinationLeg> updatedLegs =
          List<TransportMultiDestinationLeg>.from(currentPlan.legs);

      updatedLegs[legIndex] = updatedLeg;

      plan = currentPlan.copyWith(legs: updatedLegs);
    } catch (error) {
      errorMessage = _errorText(error);
    } finally {
      updatingLegIndex = null;

      notifyListeners();
    }
  }

  Future<void> saveLeg(int legIndex) async {
    final TransportMultiDestinationPlan? currentPlan = plan;

    if (currentPlan == null ||
        legIndex < 0 ||
        legIndex >= currentPlan.legs.length) {
      return;
    }

    await service.saveLeg(leg: currentPlan.legs[legIndex]);
  }

  Future<void> savePlan() async {
    final TransportMultiDestinationPlan? currentPlan = plan;

    if (currentPlan == null || saving) {
      return;
    }

    saving = true;
    errorMessage = null;

    notifyListeners();

    try {
      await savedRoutesService.saveOptimizedPlan(plan: currentPlan);
    } catch (error) {
      errorMessage = _errorText(error);

      rethrow;
    } finally {
      saving = false;

      notifyListeners();
    }
  }

  String _errorText(Object error) {
    final String value = error.toString();

    if (value.startsWith('Exception: ')) {
      return value.substring('Exception: '.length);
    }

    return 'Unable to prepare the multi-destination route.';
  }
}
