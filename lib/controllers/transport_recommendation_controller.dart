import 'package:flutter/material.dart';

import '../models/transport_recommendation_model.dart';
import '../services/transport_recommendation_service.dart';

enum TransportRecommendationFilter {
  all,
  publicTransport,
  walking,
  cycling,
}

class TransportRecommendationController
    extends ChangeNotifier {
  final TransportRecommendationService
  service;

  TransportRecommendationController({
    TransportRecommendationService?
    service,
  }) : service =
      service ??
          TransportRecommendationService();

  bool isLoading = false;

  String? errorMessage;

  TransportRecommendationFilter
  selectedFilter =
      TransportRecommendationFilter.all;

  List<TransportRecommendationModel>
  recommendations = [];

  double? _originLatitude;
  double? _originLongitude;
  double? _destinationLatitude;
  double? _destinationLongitude;

  Future<void> loadRecommendations({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    if (isLoading) {
      return;
    }

    _originLatitude =
        originLatitude;

    _originLongitude =
        originLongitude;

    _destinationLatitude =
        destinationLatitude;

    _destinationLongitude =
        destinationLongitude;

    isLoading = true;

    errorMessage = null;

    recommendations = [];

    notifyListeners();

    try {
      recommendations =
      await service
          .getRecommendations(
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
        destinationLatitude:
        destinationLatitude,
        destinationLongitude:
        destinationLongitude,
      );

      if (recommendations.isEmpty) {
        errorMessage =
        'No transportation route was found.';
      }
    } catch (_) {
      errorMessage =
      'Unable to retrieve transportation recommendations.';
    } finally {
      isLoading = false;

      notifyListeners();
    }
  }

  Future<void> retry() async {
    if (_originLatitude == null ||
        _originLongitude == null ||
        _destinationLatitude ==
            null ||
        _destinationLongitude ==
            null) {
      return;
    }

    await loadRecommendations(
      originLatitude:
      _originLatitude!,
      originLongitude:
      _originLongitude!,
      destinationLatitude:
      _destinationLatitude!,
      destinationLongitude:
      _destinationLongitude!,
    );
  }

  void setFilter(
      TransportRecommendationFilter
      filter,
      ) {
    selectedFilter = filter;

    notifyListeners();
  }

  List<TransportRecommendationModel>
  get publicTransportOptions {
    return recommendations
        .where(
          (item) =>
      item.mode ==
          TransportRecommendationMode
              .publicTransport,
    )
        .toList()
      ..sort(
            (a, b) =>
            a.rankingScore
                .compareTo(
              b.rankingScore,
            ),
      );
  }

  List<TransportRecommendationModel>
  get walkingOptions {
    return recommendations
        .where(
          (item) =>
      item.mode ==
          TransportRecommendationMode
              .walking,
    )
        .toList();
  }

  List<TransportRecommendationModel>
  get cyclingOptions {
    return recommendations
        .where(
          (item) =>
      item.mode ==
          TransportRecommendationMode
              .cycling,
    )
        .toList();
  }

  List<TransportRecommendationModel>
  get filteredResults {
    switch (selectedFilter) {
      case TransportRecommendationFilter
          .all:
        return List<
            TransportRecommendationModel>.from(
          recommendations,
        )..sort(
              (a, b) =>
              a.rankingScore
                  .compareTo(
                b.rankingScore,
              ),
        );

      case TransportRecommendationFilter
          .publicTransport:
        return publicTransportOptions;

      case TransportRecommendationFilter
          .walking:
        return walkingOptions;

      case TransportRecommendationFilter
          .cycling:
        return cyclingOptions;
    }
  }

  List<TransportRecommendationModel>
  get featuredResults {
    if (selectedFilter !=
        TransportRecommendationFilter
            .all) {
      final List<
          TransportRecommendationModel>
      values =
          filteredResults;

      if (values.isEmpty) {
        return [];
      }

      return [
        values.first,
      ];
    }

    final List<
        TransportRecommendationModel>
    result = [];

    if (publicTransportOptions
        .isNotEmpty) {
      result.add(
        publicTransportOptions.first,
      );
    }

    if (walkingOptions.isNotEmpty) {
      result.add(
        walkingOptions.first,
      );
    }

    if (cyclingOptions.isNotEmpty) {
      result.add(
        cyclingOptions.first,
      );
    }

    return result;
  }

  TransportRecommendationModel?
  get bestOverall {
    if (recommendations.isEmpty) {
      return null;
    }

    final List<
        TransportRecommendationModel>
    values =
    List<
        TransportRecommendationModel>.from(
      recommendations,
    )..sort(
          (a, b) =>
          a.rankingScore
              .compareTo(
            b.rankingScore,
          ),
    );

    return values.first;
  }

  TransportRecommendationModel?
  get bestForSelectedFilter {
    final List<
        TransportRecommendationModel>
    values =
        filteredResults;

    if (values.isEmpty) {
      return null;
    }

    return values.first;
  }

  Future<void> saveRecommendation({
    required TransportRecommendationModel
    recommendation,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return service
        .saveRecommendation(
      recommendation:
      recommendation,
      originName:
      originName,
      originLatitude:
      originLatitude,
      originLongitude:
      originLongitude,
      destinationName:
      destinationName,
      destinationLatitude:
      destinationLatitude,
      destinationLongitude:
      destinationLongitude,
    );
  }
}