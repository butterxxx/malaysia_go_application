import 'dart:async';

import 'package:flutter/material.dart';

import '../models/transport_location_model.dart';
import '../models/transport_recommendation_model.dart';
import '../services/transport_place_service.dart';
import '../services/transport_recommendation_service.dart';

enum TransportRecommendationFilter { all, publicTransport, walking, cycling }

class TransportRecommendationController extends ChangeNotifier {
  static final Map<String, _RecommendationCacheEntry> _sessionCache = {};

  final TransportRecommendationService service;
  final TransportPlaceService placeService;

  final TextEditingController originSearchController = TextEditingController();
  final TextEditingController destinationSearchController =
      TextEditingController();

  final FocusNode originFocusNode = FocusNode();
  final FocusNode destinationFocusNode = FocusNode();

  TransportRecommendationController({
    TransportRecommendationService? service,
    TransportPlaceService? placeService,
  }) : service = service ?? TransportRecommendationService(),
       placeService = placeService ?? TransportPlaceService();

  bool isLoading = false;
  String? errorMessage;

  TransportRecommendationFilter selectedFilter =
      TransportRecommendationFilter.all;

  List<TransportRecommendationModel> recommendations = [];

  List<TransportLocationModel> originSuggestions = [];
  List<TransportLocationModel> destinationSuggestions = [];

  bool isSearchingOrigin = false;
  bool isSearchingDestination = false;
  bool isResolvingOrigin = false;
  bool isResolvingDestination = false;

  TransportLocationModel? selectedOrigin;
  TransportLocationModel? selectedDestination;

  double? _originLatitude;
  double? _originLongitude;
  double? _destinationLatitude;
  double? _destinationLongitude;

  Timer? _originDebounce;
  Timer? _destinationDebounce;

  int _originRequestId = 0;
  int _destinationRequestId = 0;

  void initialiseLocationEditors({
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    selectedOrigin = TransportLocationModel(
      name: originName,
      latitude: originLatitude,
      longitude: originLongitude,
    );

    selectedDestination = TransportLocationModel(
      name: destinationName,
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );

    originSearchController.text = originName;
    destinationSearchController.text = destinationName;
  }

  void setEditorLocations({
    required TransportLocationModel origin,
    required TransportLocationModel destination,
  }) {
    selectedOrigin = origin;
    selectedDestination = destination;

    originSearchController.text = origin.name;
    destinationSearchController.text = destination.name;

    originSuggestions = [];
    destinationSuggestions = [];
    isSearchingOrigin = false;
    isSearchingDestination = false;

    notifyListeners();
  }

  Future<void> loadRecommendations({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    bool forceRefresh = false,
  }) async {
    if (isLoading) {
      return;
    }

    _originLatitude = originLatitude;
    _originLongitude = originLongitude;
    _destinationLatitude = destinationLatitude;
    _destinationLongitude = destinationLongitude;

    final String cacheKey = _cacheKey(
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );

    if (!forceRefresh) {
      final _RecommendationCacheEntry? cached = _sessionCache[cacheKey];

      if (cached != null) {
        recommendations = List<TransportRecommendationModel>.from(
          cached.recommendations,
        );
        errorMessage = cached.errorMessage;
        isLoading = false;
        notifyListeners();
        return;
      }
    }

    isLoading = true;
    errorMessage = null;
    recommendations = [];
    notifyListeners();

    try {
      recommendations = await service.getRecommendations(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      if (recommendations.isEmpty) {
        errorMessage = 'No transportation route was found.';
      }

      _sessionCache[cacheKey] = _RecommendationCacheEntry(
        recommendations: List<TransportRecommendationModel>.from(
          recommendations,
        ),
        errorMessage: errorMessage,
      );
    } catch (_) {
      errorMessage = 'Unable to retrieve transportation recommendations.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> retry() async {
    if (_originLatitude == null ||
        _originLongitude == null ||
        _destinationLatitude == null ||
        _destinationLongitude == null) {
      return;
    }

    await loadRecommendations(
      originLatitude: _originLatitude!,
      originLongitude: _originLongitude!,
      destinationLatitude: _destinationLatitude!,
      destinationLongitude: _destinationLongitude!,
      forceRefresh: true,
    );
  }

  void onOriginChanged(String value) {
    _originDebounce?.cancel();

    final String query = value.trim();

    if (selectedOrigin != null && query != selectedOrigin!.name.trim()) {
      selectedOrigin = null;
    }

    if (query.length < 2) {
      originSuggestions = [];
      isSearchingOrigin = false;
      notifyListeners();
      return;
    }

    isSearchingOrigin = true;
    notifyListeners();

    _originDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _loadOriginSuggestions(query),
    );
  }

  Future<void> _loadOriginSuggestions(String query) async {
    final int requestId = ++_originRequestId;

    try {
      final List<TransportLocationModel> results = await placeService
          .autocomplete(query);

      if (requestId != _originRequestId) {
        return;
      }

      originSuggestions = results;
    } catch (_) {
      if (requestId != _originRequestId) {
        return;
      }

      originSuggestions = [];
    } finally {
      if (requestId == _originRequestId) {
        isSearchingOrigin = false;
        notifyListeners();
      }
    }
  }

  void onDestinationChanged(String value) {
    _destinationDebounce?.cancel();

    final String query = value.trim();

    if (selectedDestination != null &&
        query != selectedDestination!.name.trim()) {
      selectedDestination = null;
    }

    if (query.length < 2) {
      destinationSuggestions = [];
      isSearchingDestination = false;
      notifyListeners();
      return;
    }

    isSearchingDestination = true;
    notifyListeners();

    _destinationDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _loadDestinationSuggestions(query),
    );
  }

  Future<void> _loadDestinationSuggestions(String query) async {
    final int requestId = ++_destinationRequestId;

    try {
      final List<TransportLocationModel> results = await placeService
          .autocomplete(query);

      if (requestId != _destinationRequestId) {
        return;
      }

      destinationSuggestions = results;
    } catch (_) {
      if (requestId != _destinationRequestId) {
        return;
      }

      destinationSuggestions = [];
    } finally {
      if (requestId == _destinationRequestId) {
        isSearchingDestination = false;
        notifyListeners();
      }
    }
  }

  void selectOrigin(TransportLocationModel location) {
    selectedOrigin = location;
    originSearchController.text = location.name;
    originSuggestions = [];
    isSearchingOrigin = false;
    originFocusNode.unfocus();
    notifyListeners();
  }

  void selectDestination(TransportLocationModel location) {
    selectedDestination = location;
    destinationSearchController.text = location.name;
    destinationSuggestions = [];
    isSearchingDestination = false;
    destinationFocusNode.unfocus();
    notifyListeners();
  }

  Future<TransportLocationModel?> resolveOrigin() async {
    final String query = originSearchController.text.trim();

    if (query.isEmpty) {
      return null;
    }

    if (selectedOrigin != null) {
      return selectedOrigin;
    }

    isResolvingOrigin = true;
    originSuggestions = [];
    notifyListeners();

    try {
      final TransportLocationModel? location = await placeService.searchOne(
        query,
      );

      if (location != null) {
        selectOrigin(location);
      }

      return location;
    } finally {
      isResolvingOrigin = false;
      notifyListeners();
    }
  }

  Future<TransportLocationModel?> resolveDestination() async {
    final String query = destinationSearchController.text.trim();

    if (query.isEmpty) {
      return null;
    }

    if (selectedDestination != null) {
      return selectedDestination;
    }

    isResolvingDestination = true;
    destinationSuggestions = [];
    notifyListeners();

    try {
      final TransportLocationModel? location = await placeService.searchOne(
        query,
      );

      if (location != null) {
        selectDestination(location);
      }

      return location;
    } finally {
      isResolvingDestination = false;
      notifyListeners();
    }
  }

  void restoreOriginEditor(TransportLocationModel location) {
    selectedOrigin = location;
    originSearchController.text = location.name;
    originSuggestions = [];
    isSearchingOrigin = false;
    notifyListeners();
  }

  void restoreDestinationEditor(TransportLocationModel location) {
    selectedDestination = location;
    destinationSearchController.text = location.name;
    destinationSuggestions = [];
    isSearchingDestination = false;
    notifyListeners();
  }

  void setFilter(TransportRecommendationFilter filter) {
    selectedFilter = filter;
    notifyListeners();
  }

  List<TransportRecommendationModel> get publicTransportOptions {
    return recommendations
        .where(
          (item) => item.mode == TransportRecommendationMode.publicTransport,
        )
        .toList()
      ..sort((a, b) => a.rankingScore.compareTo(b.rankingScore));
  }

  List<TransportRecommendationModel> get walkingOptions {
    return recommendations
        .where((item) => item.mode == TransportRecommendationMode.walking)
        .toList();
  }

  List<TransportRecommendationModel> get cyclingOptions {
    return recommendations
        .where((item) => item.mode == TransportRecommendationMode.cycling)
        .toList();
  }

  List<TransportRecommendationModel> get filteredResults {
    switch (selectedFilter) {
      case TransportRecommendationFilter.all:
        return List<TransportRecommendationModel>.from(recommendations)
          ..sort((a, b) => a.rankingScore.compareTo(b.rankingScore));

      case TransportRecommendationFilter.publicTransport:
        return publicTransportOptions;

      case TransportRecommendationFilter.walking:
        return walkingOptions;

      case TransportRecommendationFilter.cycling:
        return cyclingOptions;
    }
  }

  List<TransportRecommendationModel> get featuredResults {
    if (selectedFilter != TransportRecommendationFilter.all) {
      final List<TransportRecommendationModel> values = filteredResults;

      if (values.isEmpty) {
        return [];
      }

      return [values.first];
    }

    final List<TransportRecommendationModel> result = [];

    if (publicTransportOptions.isNotEmpty) {
      result.add(publicTransportOptions.first);
    }

    if (walkingOptions.isNotEmpty) {
      result.add(walkingOptions.first);
    }

    if (cyclingOptions.isNotEmpty) {
      result.add(cyclingOptions.first);
    }

    return result;
  }

  TransportRecommendationModel? get bestOverall {
    if (recommendations.isEmpty) {
      return null;
    }

    final List<TransportRecommendationModel> values =
        List<TransportRecommendationModel>.from(recommendations)
          ..sort((a, b) => a.rankingScore.compareTo(b.rankingScore));

    return values.first;
  }

  TransportRecommendationModel? get bestForSelectedFilter {
    final List<TransportRecommendationModel> values = filteredResults;

    if (values.isEmpty) {
      return null;
    }

    return values.first;
  }

  Future<void> saveRecommendation({
    required TransportRecommendationModel recommendation,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return service.saveRecommendation(
      recommendation: recommendation,
      originName: originName,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationName: destinationName,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );
  }

  String _cacheKey({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return '${originLatitude.toStringAsFixed(5)},'
        '${originLongitude.toStringAsFixed(5)}>'
        '${destinationLatitude.toStringAsFixed(5)},'
        '${destinationLongitude.toStringAsFixed(5)}';
  }

  @override
  void dispose() {
    _originDebounce?.cancel();
    _destinationDebounce?.cancel();

    originSearchController.dispose();
    destinationSearchController.dispose();

    originFocusNode.dispose();
    destinationFocusNode.dispose();

    super.dispose();
  }
}

class _RecommendationCacheEntry {
  final List<TransportRecommendationModel> recommendations;
  final String? errorMessage;

  const _RecommendationCacheEntry({
    required this.recommendations,
    required this.errorMessage,
  });
}
