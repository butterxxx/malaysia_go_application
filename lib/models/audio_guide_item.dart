class AudioGuideItem {
  final String id;

  final String historicalPlaceId;

  final int eventYear;

  final String eventTitle;

  final String eventDescription;

  final String? imagePath;

  final String? imageCaption;

  final int displayOrder;

  final bool isActive;

  const AudioGuideItem({
    required this.id,
    required this.historicalPlaceId,
    required this.eventYear,
    required this.eventTitle,
    required this.eventDescription,
    this.imagePath,
    this.imageCaption,
    required this.displayOrder,
    required this.isActive,
  });

  // =========================================================
  // CREATE MODEL FROM SUPABASE ROW
  // =========================================================

  factory AudioGuideItem.fromMap(
      Map<String, dynamic> map,
      ) {
    return AudioGuideItem(
      id: map['id']?.toString() ?? '',

      historicalPlaceId:
      map['historical_place_id']?.toString() ?? '',

      eventYear:
      _toInt(
        map['event_year'],
      ) ??
          0,

      eventTitle:
      map['event_title']?.toString().trim() ?? '',

      eventDescription:
      map['event_description']?.toString().trim() ?? '',

      imagePath:
      _nullableString(
        map['image_path'],
      ),

      imageCaption:
      _nullableString(
        map['image_caption'],
      ),

      displayOrder:
      _toInt(
        map['display_order'],
      ) ??
          0,

      isActive:
      _toBool(
        map['is_active'],
      ),
    );
  }

  // =========================================================
  // DISPLAY TITLE
  // =========================================================

  String get chapterTitle {
    return '$eventYear · $eventTitle';
  }

  // =========================================================
  // HAS IMAGE
  // =========================================================

  bool get hasImage {
    return imagePath != null &&
        imagePath!.trim().isNotEmpty;
  }

  // =========================================================
  // HAS STORY
  // =========================================================

  bool get hasStory {
    return eventDescription.trim().isNotEmpty;
  }

  // =========================================================
  // TYPE HELPERS
  // =========================================================

  static int? _toInt(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    return int.tryParse(
      value.toString(),
    );
  }

  static bool _toBool(
      dynamic value,
      ) {
    if (value is bool) {
      return value;
    }

    if (value == null) {
      return false;
    }

    final String normalized =
    value.toString().trim().toLowerCase();

    return normalized == 'true' ||
        normalized == '1';
  }

  static String? _nullableString(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    final String text =
    value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return text;
  }
}