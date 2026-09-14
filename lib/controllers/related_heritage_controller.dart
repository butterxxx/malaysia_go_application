import 'package:flutter/material.dart';

import '../models/related_heritage_recommendation.dart';
import '../services/recommendation_service.dart';

class RelatedHeritageController extends ChangeNotifier {
  final RecommendationService _recommendationService;

  RelatedHeritageController({
    RecommendationService? recommendationService,
  }) : _recommendationService =
      recommendationService ?? RecommendationService();

  bool _isLoading = false;

  String? _errorMessage;

  List<RelatedHeritageRecommendation> _recommendations = [];

  String? _currentPlaceId;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  String? get currentPlaceId => _currentPlaceId;

  bool get hasError => _errorMessage != null;

  bool get hasRecommendations => _recommendations.isNotEmpty;

  List<RelatedHeritageRecommendation> get recommendations =>
      List.unmodifiable(_recommendations);

  List<RelatedHeritageRecommendation> get recommendedForYou {
    if (_recommendations.length <= 3) {
      return List.unmodifiable(_recommendations);
    }

    return List.unmodifiable(
      _recommendations.take(3).toList(),
    );
  }

  List<RelatedHeritageRecommendation> get moreHeritage {
    if (_recommendations.length <= 3) {
      return [];
    }

    return List.unmodifiable(
      _recommendations.skip(3).take(2).toList(),
    );
  }

  Future<void> loadRecommendations({
    required String currentPlaceId,
  }) async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _currentPlaceId = currentPlaceId;
    _recommendations = [];

    notifyListeners();

    try {
      _recommendations =
      await _recommendationService.getRecommendations(
        currentPlaceId: currentPlaceId,
        limit: 5,
      );
    } catch (e) {
      debugPrint(
        'Related heritage recommendation error: $e',
      );

      _errorMessage =
      'Unable to load related heritage recommendations.';
    } finally {
      _isLoading = false;

      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final String? placeId = _currentPlaceId;

    if (placeId == null || placeId.isEmpty) {
      return;
    }

    await loadRecommendations(
      currentPlaceId: placeId,
    );
  }

  void clear() {
    _isLoading = false;
    _errorMessage = null;
    _currentPlaceId = null;
    _recommendations = [];

    notifyListeners();
  }
}