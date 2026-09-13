enum HomeFeatureType {
  aiTravelPlan,
  culturalDiscovery,
  mobilityGuide,
  rewardsAchievements,
  community,
}

class HomeFeatureItem {
  final String title;
  final String image;
  final HomeFeatureType type;

  const HomeFeatureItem({
    required this.title,
    required this.image,
    required this.type,
  });
}

class NearbyPlace {
  final String name;
  final String category;
  final String distance;
  final double rating;
  final String image;

  final String id;
  final double? latitude;
  final double? longitude;
  final Map<String, dynamic> raw;

  const NearbyPlace({
    required this.name,
    required this.category,
    required this.distance,
    required this.rating,
    required this.image,
    this.id = '',
    this.latitude,
    this.longitude,
    this.raw = const <String, dynamic>{},
  });
}

class HomeTripCardData {
  final Map<String, dynamic> raw;

  const HomeTripCardData({
    required this.raw,
  });

  String get id =>
      (raw['id'] ?? '').toString();

  String get tripName {
    final value =
    (raw['trip_name'] ?? '').toString().trim();

    return value.isEmpty
        ? 'Your Malaysia Trip'
        : value;
  }

  String get status =>
      (raw['trip_status'] ?? raw['status'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

  String get travelStyle =>
      (raw['travel_style'] ?? '')
          .toString()
          .trim();

  int get durationDays {
    final value = raw['duration_days'];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        1;
  }

  DateTime? get startDate =>
      _parseDate(raw['start_date']);

  DateTime? get endDate =>
      _parseDate(raw['end_date']);

  bool get isOngoing =>
      status == 'ongoing';

  bool get isUpcoming =>
      status == 'preparing' ||
          status == 'ready';

  String get eyebrowText {
    if (isOngoing) {
      return 'TRIP IN PROGRESS';
    }

    if (status == 'ready') {
      return 'YOUR NEXT ADVENTURE';
    }

    return 'TRIP IN PREPARATION';
  }

  String get subtitleText {
    if (isOngoing) {
      final int day =
          _currentTripDay;

      return 'Day $day of $durationDays'
          '${travelStyle.isNotEmpty ? '  ·  ${_capitalise(travelStyle)} trip' : ''}';
    }

    final start = startDate;

    if (start != null) {
      return '$durationDays days trip  ·  Starts ${_formatDate(start)}'
          '${travelStyle.isNotEmpty ? '\n${_capitalise(travelStyle)} travel' : ''}';
    }

    return '$durationDays days trip'
        '${travelStyle.isNotEmpty ? '  ·  ${_capitalise(travelStyle)} travel' : ''}';
  }

  double get progressValue {
    if (!isOngoing) {
      return status == 'ready' ? 1.0 : 0.45;
    }

    final start = startDate;
    final end = endDate;

    if (start == null || end == null) {
      return 0.0;
    }

    final now = DateTime.now();
    final totalDays =
        end.difference(start).inDays + 1;

    if (totalDays <= 0) {
      return 0.0;
    }

    final elapsedDays =
        now.difference(start).inDays + 1;

    return (elapsedDays / totalDays)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  int get _currentTripDay {
    final start = startDate;

    if (start == null) {
      return 1;
    }

    final day =
        DateTime.now().difference(start).inDays + 1;

    return day.clamp(1, durationDays);
  }

  static DateTime? _parseDate(
      dynamic value,
      ) {
    final text =
        value?.toString().trim() ?? '';

    if (text.isEmpty) {
      return null;
    }

    return DateTime.tryParse(text);
  }

  static String _formatDate(
      DateTime date,
      ) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]}';
  }

  static String _capitalise(
      String value,
      ) {
    if (value.isEmpty) return value;

    return value[0].toUpperCase() +
        value.substring(1);
  }
}
