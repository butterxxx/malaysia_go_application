import 'package:flutter/material.dart';

import '../models/heritage_timeline_event.dart';
import '../models/past_present_model.dart';

import '../services/heritage_timeline_service.dart';
import '../services/heritage_comparison_service.dart';

class PastPresentController extends ChangeNotifier {
  // =========================================================
  // SERVICES
  // =========================================================

  final HeritageTimelineService _timelineService;

  final HeritageComparisonService _comparisonService;

  // =========================================================
  // MODEL
  // =========================================================

  final PastPresentModel model =
  PastPresentModel();

  // =========================================================
  // CONSTRUCTOR
  // =========================================================

  PastPresentController({
    HeritageTimelineService? timelineService,
    HeritageComparisonService? comparisonService,
  })  : _timelineService =
      timelineService ??
          HeritageTimelineService(),
        _comparisonService =
            comparisonService ??
                HeritageComparisonService();

  // =========================================================
  // GETTERS
  // =========================================================

  bool get isLoading =>
      model.isLoading;

  String? get errorMessage =>
      model.errorMessage;

  List<HeritageTimelineEvent>
  get historicalEvents =>
      List.unmodifiable(
        model.historicalEvents,
      );

  HeritageTimelineEvent?
  get selectedHistoricalEvent =>
      model.selectedHistoricalEvent;

  HeritageTimelineEvent?
  get presentEvent =>
      model.presentEvent;

  double get sliderPosition =>
      model.sliderPosition;

  List<PastPresentComparisonPoint>
  get comparisonPoints =>
      List.unmodifiable(
        model.comparisonPoints,
      );

  bool get hasComparisonData =>
      model.selectedHistoricalEvent != null &&
          model.presentEvent != null;

  // =========================================================
  // LOAD COMPARISON PAGE DATA
  // =========================================================

  Future<void> loadComparison(
      String historicalPlaceId,
      ) async {
    model.isLoading = true;
    model.errorMessage = null;

    notifyListeners();

    try {
      // =====================================================
      // LOAD TIMELINE EVENTS
      // =====================================================

      final List<HeritageTimelineEvent>
      events =
      await _timelineService
          .getTimelineEvents(
        historicalPlaceId,
      );

      // =====================================================
      // LOAD "CHANGES THROUGH TIME"
      // =====================================================

      final List<PastPresentComparisonPoint>
      comparisonPoints =
      await _comparisonService
          .getComparisonPoints(
        historicalPlaceId,
      );

      model.comparisonPoints =
          comparisonPoints;

      // =====================================================
      // NO TIMELINE DATA
      // =====================================================

      if (events.isEmpty) {
        model.historicalEvents = [];

        model.selectedHistoricalEvent =
        null;

        model.presentEvent =
        null;

        model.sliderPosition =
        0.5;

        return;
      }

      // =====================================================
      // SORT TIMELINE BY YEAR
      // =====================================================

      final List<HeritageTimelineEvent>
      sortedEvents =
      List<HeritageTimelineEvent>.from(
        events,
      )
        ..sort(
              (
              a,
              b,
              ) =>
              a.eventYear.compareTo(
                b.eventYear,
              ),
        );

      // =====================================================
      // PRESENT EVENT
      //
      // Latest timeline record becomes Present.
      //
      // Example:
      //
      // KOMTAR:
      // 1986
      // 1997
      // 2003
      // 2009
      // 2012
      // 2016
      // 2026 ← Present
      // =====================================================

      final HeritageTimelineEvent
      latestEvent =
          sortedEvents.last;

      model.presentEvent =
          latestEvent;

      // =====================================================
      // HISTORICAL EVENTS
      //
      // Everything except latest record.
      // =====================================================

      model.historicalEvents =
          sortedEvents
              .where(
                (event) =>
            event.id !=
                latestEvent.id,
          )
              .toList();

      // =====================================================
      // DEFAULT SELECTED HISTORICAL YEAR
      // =====================================================

      if (model.historicalEvents
          .isNotEmpty) {
        model.selectedHistoricalEvent =
            model.historicalEvents.first;
      } else {
        model.selectedHistoricalEvent =
        null;
      }

      // =====================================================
      // DEFAULT SLIDER POSITION
      // =====================================================

      model.sliderPosition =
      0.5;
    } catch (e) {
      model.historicalEvents = [];

      model.selectedHistoricalEvent =
      null;

      model.presentEvent =
      null;

      model.comparisonPoints = [];

      model.sliderPosition =
      0.5;

      model.errorMessage =
      'Unable to load comparison data.';
    } finally {
      model.isLoading =
      false;

      notifyListeners();
    }
  }

  // =========================================================
  // SELECT HISTORICAL YEAR
  // =========================================================

  void selectHistoricalEvent(
      HeritageTimelineEvent event,
      ) {
    model.selectedHistoricalEvent =
        event;

    // Reset slider to middle whenever
    // another historical year is selected.
    model.sliderPosition =
    0.5;

    notifyListeners();
  }

  // =========================================================
  // SLIDER POSITION
  // =========================================================

  void updateSliderPosition(
      double position,
      ) {
    model.sliderPosition =
        position.clamp(
          0.0,
          1.0,
        );

    notifyListeners();
  }

  // =========================================================
  // IMAGE URL
  // =========================================================

  String? getImageUrl(
      HeritageTimelineEvent event,
      ) {
    return _timelineService
        .getTimelineImageUrl(
      event,
    );
  }

  // =========================================================
  // IMAGE FIT
  //
  // Reads image_fit from Supabase.
  // =========================================================

  BoxFit getImageFit(
      HeritageTimelineEvent event,
      ) {
    switch (event.imageFit) {
      case 'contain':
        return BoxFit.contain;

      case 'fitWidth':
        return BoxFit.fitWidth;

      case 'fitHeight':
        return BoxFit.fitHeight;

      case 'cover':
      default:
        return BoxFit.cover;
    }
  }

  // =========================================================
  // IMAGE DISPLAY SCALE
  // =========================================================

  double getImageScale(
      HeritageTimelineEvent event,
      ) {
    if (event.imageScale <= 0) {
      return 1.0;
    }

    return event.imageScale;
  }

  // =========================================================
  // NORMALIZED HORIZONTAL FOCUS
  //
  // -1.0 = maximum safe movement left
  //  0.0 = center
  //  1.0 = maximum safe movement right
  // =========================================================

  double getNormalizedFocusX(
      HeritageTimelineEvent event,
      ) {
    return event.focusX.clamp(
      -1.0,
      1.0,
    );
  }

  // =========================================================
  // NORMALIZED VERTICAL FOCUS
  //
  // -1.0 = maximum safe movement upward
  //  0.0 = center
  //  1.0 = maximum safe movement downward
  // =========================================================

  double getNormalizedFocusY(
      HeritageTimelineEvent event,
      ) {
    return event.focusY.clamp(
      -1.0,
      1.0,
    );
  }

  // =========================================================
  // SAFE HORIZONTAL IMAGE MOVEMENT
  //
  // Movement is limited to the extra space
  // created by image scaling.
  //
  // This prevents empty gaps from appearing.
  // =========================================================

  double getImageTranslateX({
    required HeritageTimelineEvent event,
    required double containerWidth,
  }) {
    final double scale =
    getImageScale(
      event,
    );

    if (scale <= 1.0) {
      return 0.0;
    }

    final double focusX =
    getNormalizedFocusX(
      event,
    );

    final double maximumSafeMovement =
        ((scale - 1.0) *
            containerWidth) /
            2;

    final double requestedMovement =
        focusX *
            maximumSafeMovement;

    return requestedMovement.clamp(
      -maximumSafeMovement,
      maximumSafeMovement,
    );
  }

  // =========================================================
  // SAFE VERTICAL IMAGE MOVEMENT
  // =========================================================

  double getImageTranslateY({
    required HeritageTimelineEvent event,
    required double containerHeight,
  }) {
    final double scale =
    getImageScale(
      event,
    );

    if (scale <= 1.0) {
      return 0.0;
    }

    final double focusY =
    getNormalizedFocusY(
      event,
    );

    final double maximumSafeMovement =
        ((scale - 1.0) *
            containerHeight) /
            2;

    final double requestedMovement =
        focusY *
            maximumSafeMovement;

    return requestedMovement.clamp(
      -maximumSafeMovement,
      maximumSafeMovement,
    );
  }
}