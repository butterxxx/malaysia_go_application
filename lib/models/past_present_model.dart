import 'heritage_timeline_event.dart';

// ============================================================
// PAST VS PRESENT COMPARISON POINT
//
// Data source:
// Supabase -> heritage_comparison_points
//
// Used by:
// "Changes Through Time" section
// ============================================================

class PastPresentComparisonPoint {
  final String id;

  final String historicalPlaceId;

  final String title;

  final String description;

  final String? iconType;

  final int displayOrder;

  final bool isActive;

  const PastPresentComparisonPoint({
    required this.id,
    required this.historicalPlaceId,
    required this.title,
    required this.description,
    this.iconType,
    required this.displayOrder,
    required this.isActive,
  });

  // =========================================================
  // FROM SUPABASE MAP
  // =========================================================

  factory PastPresentComparisonPoint.fromMap(
      Map<String, dynamic> map,
      ) {
    return PastPresentComparisonPoint(
      id:
      map['id'].toString(),

      historicalPlaceId:
      map['historical_place_id']
          .toString(),

      title:
      map['title']
          ?.toString() ??
          '',

      description:
      map['description']
          ?.toString() ??
          '',

      iconType:
      map['icon_type']
          ?.toString(),

      displayOrder:
      (map['display_order'] as num?)
          ?.toInt() ??
          0,

      isActive:
      map['is_active'] as bool? ??
          true,
    );
  }
}

// ============================================================
// PAST VS PRESENT MODEL
// ============================================================

class PastPresentModel {
  // =========================================================
  // TIMELINE DATA
  // =========================================================

  List<HeritageTimelineEvent> historicalEvents;

  HeritageTimelineEvent? selectedHistoricalEvent;

  HeritageTimelineEvent? presentEvent;

  // =========================================================
  // COMPARISON SLIDER
  // =========================================================

  double sliderPosition;

  // =========================================================
  // CHANGES THROUGH TIME
  //
  // Loaded dynamically from Supabase.
  // No landmark-specific text is hardcoded here.
  // =========================================================

  List<PastPresentComparisonPoint> comparisonPoints;

  // =========================================================
  // PAGE STATE
  // =========================================================

  bool isLoading;

  String? errorMessage;

  // =========================================================
  // CONSTRUCTOR
  // =========================================================

  PastPresentModel({
    this.historicalEvents = const [],
    this.selectedHistoricalEvent,
    this.presentEvent,
    this.sliderPosition = 0.5,
    this.comparisonPoints = const [],
    this.isLoading = false,
    this.errorMessage,
  });
}