import 'package:flutter/material.dart';

class KyEventModel {
  final String id;
  final String title;
  final String category;

  final String date;
  final String time;
  final String duration;

  final DateTime? startAt;
  final DateTime? endAt;

  final String location;

  final String description;
  final String about;
  final String tip;

  final String image;

  final double latitude;
  final double longitude;

  final Color color;
  final IconData icon;

  final String? sourceUrl;
  final String? sourceName;

  final bool dateAdjusted;
  final bool active;

  // Controls whether the Review section is shown on Event Details.
  final bool reviewable;

  const KyEventModel({
    required this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.time,
    required this.duration,
    required this.startAt,
    required this.endAt,
    required this.location,
    required this.description,
    required this.about,
    required this.tip,
    required this.image,
    required this.latitude,
    required this.longitude,
    required this.color,
    required this.icon,
    required this.sourceUrl,
    required this.sourceName,
    required this.dateAdjusted,
    required this.active,

    // Default keeps any older manual KyEventModel(...) usages working.
    this.reviewable = false,
  });

  factory KyEventModel.fromMap(
      Map<String, dynamic> map,
      ) {
    return KyEventModel(
      id: map['id']?.toString() ?? '',

      title: map['title']?.toString() ?? '',

      category: map['category']?.toString() ?? '',

      date: map['date_text']?.toString() ?? '',

      time: map['time_text']?.toString() ?? '',

      duration: map['duration_text']?.toString() ?? '',

      startAt: _parseDateTime(
        map['start_at'],
      ),

      endAt: _parseDateTime(
        map['end_at'],
      ),

      location: map['location']?.toString() ?? '',

      description: map['description']?.toString() ?? '',

      about: map['about']?.toString() ?? '',

      tip: map['tip']?.toString() ?? '',

      image: map['image_url']?.toString() ?? '',

      latitude: _toDouble(
        map['latitude'],
      ),

      longitude: _toDouble(
        map['longitude'],
      ),

      color: _parseColor(
        map['color_hex']?.toString(),
      ),

      icon: _parseIcon(
        map['icon_name']?.toString(),
      ),

      sourceUrl: _nullableString(
        map['source_url'],
      ),

      sourceName: _nullableString(
        map['source_name'],
      ),

      dateAdjusted:
      map['date_adjusted'] == true,

      active:
      map['active'] != false,

      reviewable:
      map['reviewable'] == true,
    );
  }

  // ============================================================
  // DATE TIME
  // ============================================================

  static DateTime? _parseDateTime(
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

    return DateTime.tryParse(
      text,
    )?.toLocal();
  }

  // ============================================================
  // DOUBLE
  // ============================================================

  static double _toDouble(
      dynamic value,
      ) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    ) ??
        0;
  }

  // ============================================================
  // NULLABLE STRING
  // ============================================================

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

  // ============================================================
  // COLOR
  // ============================================================

  static Color _parseColor(
      String? hex,
      ) {
    if (hex == null ||
        hex.trim().isEmpty) {
      return const Color(
        0xFF1155F5,
      );
    }

    String value =
    hex
        .trim()
        .replaceAll(
      '#',
      '',
    );

    if (value.length == 6) {
      value = 'FF$value';
    }

    final int? colorValue =
    int.tryParse(
      value,
      radix: 16,
    );

    if (colorValue == null) {
      return const Color(
        0xFF1155F5,
      );
    }

    return Color(
      colorValue,
    );
  }

  // ============================================================
  // ICON
  // ============================================================

  static IconData _parseIcon(
      String? name,
      ) {
    switch (name) {
      case 'celebration':
        return Icons.celebration_rounded;

      case 'festival':
        return Icons.festival_rounded;

      case 'account_balance':
        return Icons.account_balance_rounded;

      case 'museum':
        return Icons.museum_rounded;

      case 'school':
        return Icons.school_rounded;

      case 'camera_alt':
        return Icons.camera_alt_rounded;

      case 'science':
        return Icons.science_rounded;

      case 'palette':
        return Icons.palette_rounded;

      case 'checkroom':
        return Icons.checkroom_rounded;

      case 'music_note':
        return Icons.music_note_rounded;

      case 'theater_comedy':
        return Icons.theater_comedy_rounded;

      case 'sports':
        return Icons.sports_rounded;

      case 'rowing':
        return Icons.rowing_rounded;

      case 'directions_run':
        return Icons.directions_run_rounded;

      default:
        return Icons.event_rounded;
    }
  }
}
