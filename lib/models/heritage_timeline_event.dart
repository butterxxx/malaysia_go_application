class HeritageTimelineEvent {
  // ============================================================
  // BASIC INFORMATION
  // ============================================================

  final String id;
  final String historicalPlaceId;

  // ============================================================
  // TIMELINE EVENT
  // ============================================================

  final int eventYear;
  final String eventTitle;
  final String eventDescription;

  // ============================================================
  // IMAGE
  // ============================================================

  final String? imagePath;
  final String? imageCaption;

  // ============================================================
  // IMAGE POSITION / SCALE SETTINGS
  // ============================================================

  /// Horizontal image translation factor used in
  /// Past vs Present comparison.
  ///
  ///  0.0 = no horizontal movement
  /// <0.0 = move image left
  /// >0.0 = move image right
  ///
  /// The controller decides the actual safe movement range.
  final double focusX;

  /// Vertical image translation factor used in
  /// Past vs Present comparison.
  ///
  ///  0.0 = no vertical movement
  /// <0.0 = move image upward
  /// >0.0 = move image downward
  ///
  /// The controller decides the actual safe movement range.
  final double focusY;

  /// Image zoom level used for Past vs Present comparison.
  ///
  /// 1.0 = normal scale
  /// >1.0 = zoom in
  ///
  /// Example:
  /// 1.0 = normal
  /// 1.5 = 1.5x zoom
  /// 2.0 = 2x zoom
  final double imageScale;

  /// Controls how the image fits inside the
  /// Past vs Present comparison frame.
  ///
  /// Supported values:
  ///
  /// cover
  /// contain
  /// fitWidth
  /// fitHeight
  ///
  /// Default = cover
  final String imageFit;

  // ============================================================
  // STATUS / DISPLAY
  // ============================================================

  final bool isActive;
  final int displayOrder;

  // ============================================================
  // CONSTRUCTOR
  // ============================================================

  const HeritageTimelineEvent({
    required this.id,
    required this.historicalPlaceId,
    required this.eventYear,
    required this.eventTitle,
    required this.eventDescription,
    this.imagePath,
    this.imageCaption,
    required this.focusX,
    required this.focusY,
    required this.imageScale,
    required this.imageFit,
    required this.isActive,
    required this.displayOrder,
  });

  // ============================================================
  // FROM SUPABASE MAP
  // ============================================================

  factory HeritageTimelineEvent.fromMap(Map<String, dynamic> map) {
    return HeritageTimelineEvent(
      id: map['id'].toString(),

      historicalPlaceId: map['historical_place_id'].toString(),

      eventYear: (map['event_year'] as num).toInt(),

      eventTitle: map['event_title']?.toString() ?? '',

      eventDescription: map['event_description']?.toString() ?? '',

      imagePath: map['image_path']?.toString(),

      imageCaption: map['image_caption']?.toString(),

      // ========================================================
      // IMAGE POSITION / SCALE
      // ========================================================
      focusX: (map['focus_x'] as num?)?.toDouble() ?? 0.0,

      focusY: (map['focus_y'] as num?)?.toDouble() ?? 0.0,

      imageScale: (map['image_scale'] as num?)?.toDouble() ?? 1.0,

      imageFit: map['image_fit']?.toString() ?? 'cover',

      // ========================================================
      // STATUS
      // ========================================================
      isActive: map['is_active'] as bool? ?? true,

      displayOrder: (map['display_order'] as num?)?.toInt() ?? 0,
    );
  }
}