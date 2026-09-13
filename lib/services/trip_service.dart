import 'package:supabase_flutter/supabase_flutter.dart';

class TripService {
  TripService({
    SupabaseClient? client,
  }) : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  // ============================================================
  // CONFIRM TRIP
  // ============================================================

  Future<Map<String, dynamic>> confirmTrip({
    required Map<String, dynamic> preferences,
    required List<Map<String, dynamic>> itinerary,
  }) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw StateError('Please login before confirming a trip.');
    }

    final String destinationCity =
    _string(preferences['destination']).isNotEmpty
        ? _string(preferences['destination'])
        : 'Penang';

    final String? destinationState =
        _nullableString(preferences['destination_state']) ??
            _defaultStateFor(destinationCity);

    final int durationDays = _positiveInt(
      preferences['duration_days'],
      fallback: itinerary.isEmpty ? 1 : itinerary.length,
    );

    final double budgetMin = _nonNegativeDouble(
      preferences['budget_min'],
    );

    final double budgetMax = _nonNegativeDouble(
      preferences['budget_max'],
    );

    final String travelStyle = _normalizeTravelStyle(
      preferences['travel_style'],
    );

    final String? startDate =
    _nullableDateString(preferences['start_date']);

    final String? endDate =
        _nullableDateString(preferences['end_date']) ??
            _calculateEndDate(
              startDate,
              durationDays,
            );

    final double estimatedTotalCost =
    _calculateEstimatedTotalCost(itinerary);

    final double totalDistanceKm =
    _calculateTotalDistanceKm(itinerary);

    final int totalTravelMinutes =
    _calculateTotalTravelMinutes(itinerary);

    final String tripName =
    _buildTripName(
      destinationCity: destinationCity,
      preferences: preferences,
    );

    // NOTE:
    // Your trips table still has BOTH:
    //   status      -> old/current application status
    //   trip_status -> new lifecycle status
    //
    // Confirming an AI itinerary means:
    //   status      = confirmed
    //   trip_status = preparing
    //
    // preparing -> ready -> ongoing -> completed
    final payload = <String, dynamic>{
      'user_id': user.id,
      'trip_name': tripName,
      'destination_city': destinationCity,
      'destination_state': destinationState,
      'budget_min': budgetMin,
      'budget_max': budgetMax,
      'duration_days': durationDays,

      // trips_travel_style_check only allows:
      // solo / couple / family / friends
      'travel_style': travelStyle,

      'start_date': startDate,
      'end_date': endDate,

      'status': 'confirmed',
      'trip_status': 'preparing',

      'estimated_total_cost': estimatedTotalCost,
      'actual_total_cost': null,
      'total_distance_km': totalDistanceKm,
      'total_travel_minutes': totalTravelMinutes,
    };

    final inserted = await supabase
        .from('trips')
        .insert(payload)
        .select()
        .single();

    return Map<String, dynamic>.from(inserted);
  }

  // ============================================================
  // TRAVEL STYLE
  // ============================================================

  String _normalizeTravelStyle(
      dynamic rawValue,
      ) {
    final String value =
        rawValue?.toString().trim().toLowerCase() ?? '';

    // Exact values from your database constraint:
    // CHECK travel_style IN ('solo', 'couple', 'family', 'friends')

    if (value == 'solo' ||
        value.contains('solo')) {
      return 'solo';
    }

    if (value == 'couple' ||
        value.contains('couple')) {
      return 'couple';
    }

    if (value == 'family' ||
        value.contains('family')) {
      return 'family';
    }

    if (value == 'friends' ||
        value == 'friend' ||
        value.contains('friend')) {
      return 'friends';
    }

    // Your Create Trip page requires one of the four choices,
    // so reaching here normally means old / malformed data.
    //
    // Use solo as a safe DB-valid fallback instead of sending an
    // invalid UI label and breaking Confirm Trip.
    return 'solo';
  }

  // ============================================================
  // TRIP NAME
  // ============================================================

  String _buildTripName({
    required String destinationCity,
    required Map<String, dynamic> preferences,
  }) {
    final String explicit =
    _string(
      preferences['trip_name'] ??
          preferences['name'],
    );

    if (explicit.isNotEmpty) {
      return explicit;
    }

    final List<String> interests =
    _stringList(
      preferences['interests'] ??
          preferences['selected_interests'],
    );

    if (interests.isNotEmpty) {
      final String first =
      _shortInterestName(interests.first);

      if (first.isNotEmpty) {
        return '$destinationCity $first Adventure';
      }
    }

    return '$destinationCity Adventure';
  }

  String _shortInterestName(
      String value,
      ) {
    final String normalized =
    value.trim();

    if (normalized.isEmpty) {
      return '';
    }

    // Keep the title user friendly.
    return normalized
        .replaceAll(' & Drinks', '')
        .replaceAll(' & History', '')
        .replaceAll(' & Arts', '')
        .replaceAll(' & Scenic', '')
        .replaceAll(' & Fun', '')
        .replaceAll(' & Lifestyle', '')
        .trim();
  }

  // ============================================================
  // ESTIMATED COST
  // ============================================================

  double _calculateEstimatedTotalCost(
      List<Map<String, dynamic>> itinerary,
      ) {
    double total = 0;

    for (final day in itinerary) {
      final List<Map<String, dynamic>> stops =
      _stops(day);

      for (final stop in stops) {
        // Only sum values actually present in itinerary data.
        // Do not invent restaurant prices or transport fares.
        total += _nonNegativeDouble(
          stop['entry_fee'],
        );

        final dynamic transportCost =
        stop['estimated_transport_cost'];

        if (transportCost != null) {
          total += _nonNegativeDouble(
            transportCost,
          );
        }

        final dynamic foodCost =
            stop['estimated_food_cost'] ??
                stop['estimated_meal_cost'] ??
                stop['meal_cost'];

        if (foodCost != null) {
          total += _nonNegativeDouble(
            foodCost,
          );
        }
      }
    }

    return _round2(total);
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double _calculateTotalDistanceKm(
      List<Map<String, dynamic>> itinerary,
      ) {
    double total = 0;

    for (final day in itinerary) {
      for (final stop in _stops(day)) {
        total += _nonNegativeDouble(
          stop['distance_km'] ??
              stop['travel_distance_km'],
        );
      }
    }

    return _round2(total);
  }

  // ============================================================
  // TRAVEL MINUTES
  // ============================================================

  int _calculateTotalTravelMinutes(
      List<Map<String, dynamic>> itinerary,
      ) {
    int total = 0;

    for (final day in itinerary) {
      for (final stop in _stops(day)) {
        total += _nonNegativeInt(
          stop['travel_minutes'] ??
              stop['travel_time_minutes'] ??
              stop['transport_minutes'],
        );
      }
    }

    return total;
  }

  // ============================================================
  // DATES
  // ============================================================

  String? _calculateEndDate(
      String? startDate,
      int durationDays,
      ) {
    if (startDate == null) {
      return null;
    }

    final DateTime? start =
    DateTime.tryParse(startDate);

    if (start == null) {
      return null;
    }

    // Example:
    // 3-day trip starting Sep 14 ends Sep 16.
    final DateTime end =
    start.add(
      Duration(
        days: durationDays > 0
            ? durationDays - 1
            : 0,
      ),
    );

    return _databaseDate(end);
  }

  String? _nullableDateString(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return _databaseDate(value);
    }

    final String raw =
    value.toString().trim();

    if (raw.isEmpty ||
        raw.toLowerCase() == 'null') {
      return null;
    }

    final DateTime? parsed =
    DateTime.tryParse(raw);

    if (parsed == null) {
      return raw;
    }

    return _databaseDate(parsed);
  }

  String _databaseDate(
      DateTime date,
      ) {
    final String month =
    date.month.toString().padLeft(2, '0');

    final String day =
    date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  // ============================================================
  // STATE
  // ============================================================

  String? _defaultStateFor(
      String destinationCity,
      ) {
    final String city =
    destinationCity.trim().toLowerCase();

    if (city.contains('penang') ||
        city.contains('george town')) {
      return 'Penang';
    }

    return null;
  }

  // ============================================================
  // HELPERS
  // ============================================================

  List<Map<String, dynamic>> _stops(
      Map<String, dynamic> day,
      ) {
    final dynamic rawStops =
    day['stops'];

    if (rawStops is! List) {
      return const <Map<String, dynamic>>[];
    }

    return rawStops
        .whereType<Map>()
        .map(
          (item) =>
      Map<String, dynamic>.from(item),
    )
        .toList();
  }

  List<String> _stringList(
      dynamic value,
      ) {
    if (value is! List) {
      return const <String>[];
    }

    return value
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  String _string(
      dynamic value,
      ) {
    return value?.toString().trim() ?? '';
  }

  String? _nullableString(
      dynamic value,
      ) {
    final String result =
    _string(value);

    return result.isEmpty
        ? null
        : result;
  }

  int _positiveInt(
      dynamic value, {
        required int fallback,
      }) {
    final int parsed =
    _toInt(value);

    return parsed > 0
        ? parsed
        : fallback;
  }

  int _nonNegativeInt(
      dynamic value,
      ) {
    final int parsed =
    _toInt(value);

    return parsed < 0
        ? 0
        : parsed;
  }

  int _toInt(
      dynamic value,
      ) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  double _nonNegativeDouble(
      dynamic value,
      ) {
    final double parsed =
    _toDouble(value);

    return parsed < 0
        ? 0
        : parsed;
  }

  double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  double _round2(
      double value,
      ) {
    return (value * 100).round() / 100;
  }
}
