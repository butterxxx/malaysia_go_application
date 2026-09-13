import 'package:flutter/material.dart';

import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../services/transport_multi_destination_service.dart';
import '../services/transport_place_service.dart';

class TransportMultiDestinationController extends ChangeNotifier {
  final TransportMultiDestinationService service;

  final TransportPlaceService placeService;

  final TextEditingController originTextController = TextEditingController();

  final FocusNode originFocusNode = FocusNode();

  final List<TextEditingController> destinationTextControllers = [];

  final List<FocusNode> destinationFocusNodes = [];

  TransportLocationModel? origin;

  final List<TransportLocationModel?> destinations = [];

  List<TransportLocationModel> originSuggestions = [];

  final Map<int, List<TransportLocationModel>> destinationSuggestions = {};

  TransportMultiDestinationPlan? plan;

  bool isPlanning = false;

  int? updatingLegIndex;

  String? errorMessage;

  int _originSearchVersion = 0;

  final Map<int, int> _destinationSearchVersions = {};

  TransportMultiDestinationController({
    TransportMultiDestinationService? service,
    TransportPlaceService? placeService,
    TransportLocationModel? initialOrigin,
  }) : service = service ?? TransportMultiDestinationService(),
       placeService = placeService ?? TransportPlaceService() {
    for (int index = 0; index < 3; index++) {
      _addDestinationField(notify: false);
    }

    if (initialOrigin != null) {
      setOrigin(initialOrigin, notify: false);
    }
  }

  bool get canAddDestination {
    return destinations.length <
        TransportMultiDestinationService.maximumDestinations;
  }

  bool get canRemoveDestination {
    return destinations.length >
        TransportMultiDestinationService.minimumDestinations;
  }

  Future<void> searchOrigin(String query) async {
    final int version = ++_originSearchVersion;

    final String value = query.trim();

    if (value.length < 2) {
      originSuggestions = [];

      origin = null;

      notifyListeners();

      return;
    }

    try {
      final List<TransportLocationModel> result = await placeService
          .autocomplete(value);

      if (version != _originSearchVersion) {
        return;
      }

      originSuggestions = result;

      notifyListeners();
    } catch (_) {
      if (version != _originSearchVersion) {
        return;
      }

      originSuggestions = [];

      notifyListeners();
    }
  }

  Future<void> searchDestination(int index, String query) async {
    if (index < 0 || index >= destinations.length) {
      return;
    }

    final int nextVersion = (_destinationSearchVersions[index] ?? 0) + 1;

    _destinationSearchVersions[index] = nextVersion;

    final String value = query.trim();

    if (value.length < 2) {
      destinationSuggestions[index] = [];

      destinations[index] = null;

      notifyListeners();

      return;
    }

    try {
      final List<TransportLocationModel> result = await placeService
          .autocomplete(value);

      if (_destinationSearchVersions[index] != nextVersion) {
        return;
      }

      destinationSuggestions[index] = result;

      notifyListeners();
    } catch (_) {
      if (_destinationSearchVersions[index] != nextVersion) {
        return;
      }

      destinationSuggestions[index] = [];

      notifyListeners();
    }
  }

  void setOrigin(TransportLocationModel location, {bool notify = true}) {
    origin = location;

    originTextController.text = location.name;

    originTextController.selection = TextSelection.collapsed(
      offset: originTextController.text.length,
    );

    originSuggestions = [];

    errorMessage = null;

    if (notify) {
      notifyListeners();
    }
  }

  void setDestination(int index, TransportLocationModel location) {
    if (index < 0 || index >= destinations.length) {
      return;
    }

    destinations[index] = location;

    destinationTextControllers[index].text = location.name;

    destinationTextControllers[index].selection = TextSelection.collapsed(
      offset: destinationTextControllers[index].text.length,
    );

    destinationSuggestions[index] = [];

    errorMessage = null;

    notifyListeners();
  }

  void addDestination() {
    if (!canAddDestination) {
      return;
    }

    _addDestinationField();
  }

  void removeDestination(int index) {
    if (!canRemoveDestination) {
      return;
    }

    if (index < 0 || index >= destinations.length) {
      return;
    }

    destinationTextControllers[index].dispose();

    destinationFocusNodes[index].dispose();

    destinationTextControllers.removeAt(index);

    destinationFocusNodes.removeAt(index);

    destinations.removeAt(index);

    destinationSuggestions.clear();

    _destinationSearchVersions.clear();

    notifyListeners();
  }

  Future<void> optimiseRoute() async {
    if (isPlanning) {
      return;
    }

    errorMessage = null;

    final String? validation = _validate();

    if (validation != null) {
      errorMessage = validation;

      notifyListeners();

      return;
    }

    isPlanning = true;

    plan = null;

    notifyListeners();

    try {
      final List<TransportLocationModel> selectedDestinations = destinations
          .whereType<TransportLocationModel>()
          .toList();

      plan = await service.createPlan(
        origin: origin!,
        destinations: selectedDestinations,
      );
    } catch (error) {
      final String text = error.toString();

      if (text.startsWith('Exception: ')) {
        errorMessage = text.substring('Exception: '.length);
      } else {
        errorMessage = 'Unable to optimise the route.';
      }
    } finally {
      isPlanning = false;

      notifyListeners();
    }
  }

  Future<void> selectRecommendation({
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

    final TransportMultiDestinationLeg leg = currentPlan.legs[legIndex];

    if (leg.selectedRecommendation.id == recommendation.id) {
      return;
    }

    updatingLegIndex = legIndex;

    leg.selectedRecommendation = recommendation;

    notifyListeners();

    try {
      final mapData = await service.buildRecommendationMap(
        from: leg.from,
        to: leg.to,
        recommendation: recommendation,
      );

      leg.selectedMapData = mapData;
    } catch (_) {
      errorMessage = 'Unable to update this route on the map.';
    } finally {
      updatingLegIndex = null;

      notifyListeners();
    }
  }

  void editPlan() {
    plan = null;

    errorMessage = null;

    notifyListeners();
  }

  String? _validate() {
    if (origin == null) {
      return 'Please select a starting point.';
    }

    final List<TransportLocationModel> selected = destinations
        .whereType<TransportLocationModel>()
        .toList();

    if (selected.length != destinations.length) {
      return 'Please select every destination from the suggestions.';
    }

    if (selected.length <
        TransportMultiDestinationService.minimumDestinations) {
      return 'Please select at least two destinations.';
    }

    if (_containsDuplicatePlaces(selected)) {
      return 'Please select different destinations.';
    }

    for (final TransportLocationModel item in selected) {
      if (_samePlace(origin!, item)) {
        return 'The starting point cannot also be a destination.';
      }
    }

    return null;
  }

  bool _containsDuplicatePlaces(List<TransportLocationModel> values) {
    for (int first = 0; first < values.length; first++) {
      for (int second = first + 1; second < values.length; second++) {
        if (_samePlace(values[first], values[second])) {
          return true;
        }
      }
    }

    return false;
  }

  bool _samePlace(TransportLocationModel first, TransportLocationModel second) {
    final double latitudeDifference = (first.latitude - second.latitude).abs();

    final double longitudeDifference = (first.longitude - second.longitude)
        .abs();

    return latitudeDifference < 0.00001 && longitudeDifference < 0.00001;
  }

  void _addDestinationField({bool notify = true}) {
    destinationTextControllers.add(TextEditingController());

    destinationFocusNodes.add(FocusNode());

    destinations.add(null);

    if (notify) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    originTextController.dispose();

    originFocusNode.dispose();

    for (final TextEditingController controller in destinationTextControllers) {
      controller.dispose();
    }

    for (final FocusNode node in destinationFocusNodes) {
      node.dispose();
    }

    super.dispose();
  }
}
