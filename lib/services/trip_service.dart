
import 'package:supabase_flutter/supabase_flutter.dart';

class TripService {
  TripService({SupabaseClient? client})
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  Future<Map<String, dynamic>> confirmTrip({
    required Map<String, dynamic> preferences,
    required List<Map<String, dynamic>> itinerary,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      throw StateError('Please login before confirming a trip.');
    }
    if (itinerary.isEmpty) {
      throw StateError('Cannot confirm trip because the itinerary is empty.');
    }

    // Destination must come from the user's selected trip data.
    // Do not hardcode Penang / Melaka / Kuala Lumpur here.
    final String? selectedDestination =
    _firstNonEmptyString([
      preferences['destination_city'],
      preferences['destination'],
      preferences['city'],
    ]);

    if (selectedDestination == null) {
      throw StateError(
        'Cannot confirm trip because no destination was selected.',
      );
    }

    final String destinationCity =
        selectedDestination;

    // destination_state is nullable in the database.
    // Save it only when the Create Trip flow actually provides it.
    final String? destinationState =
    _firstNonEmptyString([
      preferences['destination_state'],
      preferences['state'],
    ]);

    final durationDays = _positiveInt(
      preferences['duration_days'],
      fallback: itinerary.length,
    );

    final budgetMin = _nonNegativeDouble(preferences['budget_min']);
    final budgetMax = _nonNegativeDouble(preferences['budget_max']);

    final travelStyle = _normalizeTravelStyle(
      preferences['travel_style'] ??
          preferences['traveller_type'] ??
          preferences['group_type'],
    );

    final startDate = _nullableDateString(preferences['start_date']);
    final endDate =
        _nullableDateString(preferences['end_date']) ??
            _calculateEndDate(startDate, durationDays);

    final tripPayload = <String, dynamic>{
      'user_id': user.id,
      'trip_name': _buildTripName(destinationCity, preferences),
      'destination_city': destinationCity,
      'destination_state': destinationState,
      'budget_min': budgetMin,
      'budget_max': budgetMax,
      'duration_days': durationDays,
      'travel_style': travelStyle,
      'start_date': startDate,
      'end_date': endDate,
      'status': 'confirmed',
      'trip_status': 'preparing',
      'estimated_total_cost': _calculateEstimatedTotalCost(itinerary),
      'actual_total_cost': null,
      'total_distance_km': _calculateTotalDistanceKm(itinerary),
      'total_travel_minutes': _calculateTotalTravelMinutes(itinerary),
    };

    String? createdTripId;

    try {
      final insertedTrip = Map<String, dynamic>.from(
        await supabase.from('trips').insert(tripPayload).select().single(),
      );

      createdTripId = insertedTrip['id']?.toString();
      if (createdTripId == null || createdTripId.isEmpty) {
        throw StateError('Trip insert succeeded but no trip id was returned.');
      }

      await _saveItinerary(
        tripId: createdTripId,
        itinerary: itinerary,
        tripStartDate: startDate,
      );

      return Map<String, dynamic>.from(
        await supabase.from('trips').select().eq('id', createdTripId).single(),
      );
    } catch (_) {
      if (createdTripId != null && createdTripId!.isNotEmpty) {
        await _cleanupFailedTrip(createdTripId!);
      }
      rethrow;
    }
  }

  Future<void> _saveItinerary({
    required String tripId,
    required List<Map<String, dynamic>> itinerary,
    required String? tripStartDate,
  }) async {
    for (int dayIndex = 0; dayIndex < itinerary.length; dayIndex++) {
      final day = itinerary[dayIndex];
      final dayNumber = _positiveInt(
        day['day_number'] ?? day['dayNumber'] ?? day['day'],
        fallback: dayIndex + 1,
      );

      final stops = _extractStops(day);

      final dayPayload = <String, dynamic>{
        'trip_id': tripId,
        'day_number': dayNumber,
        'itinerary_date': _resolveDayDate(
          day: day,
          tripStartDate: tripStartDate,
          dayIndex: dayIndex,
        ),
        'title': _firstNonEmptyString([
          day['custom_title'],
          day['generated_title'],
          day['title'],
          day['day_title'],
          day['dayTitle'],
          day['theme'],
        ]),
        'estimated_cost': _firstDouble(
          [
            day['estimated_cost'],
            day['estimatedCost'],
            day['total_cost'],
            day['totalCost'],
          ],
          fallback: _calculateStopsEstimatedCost(stops),
        ),
        'total_distance_km': _firstDouble(
          [
            day['total_distance_km'],
            day['totalDistanceKm'],
            day['distance_km'],
            day['distanceKm'],
          ],
          fallback: _calculateStopsDistanceKm(stops),
        ),
        'total_travel_minutes': _firstInt(
          [
            day['total_travel_minutes'],
            day['totalTravelMinutes'],
            day['travel_minutes'],
            day['travelMinutes'],
          ],
          fallback: _calculateStopsTravelMinutes(stops),
        ),
      };

      final insertedDay = Map<String, dynamic>.from(
        await supabase
            .from('itinerary_days')
            .insert(dayPayload)
            .select()
            .single(),
      );

      final itineraryDayId = insertedDay['id']?.toString();
      if (itineraryDayId == null || itineraryDayId.isEmpty) {
        throw StateError('Day $dayNumber inserted but no id was returned.');
      }

      if (stops.isEmpty) continue;

      final itemPayloads = <Map<String, dynamic>>[];

      for (int stopIndex = 0; stopIndex < stops.length; stopIndex++) {
        final stop = stops[stopIndex];
        final placeId = _extractPlaceId(stop);

        if (placeId == null || !_looksLikeUuid(placeId)) {
          final name = _extractPlaceName(stop) ?? 'Stop ${stopIndex + 1}';
          throw StateError(
            'Cannot save "$name" on Day $dayNumber because it has no valid '
                'Supabase places.id UUID. itinerary_items.place_id is NOT NULL.',
          );
        }

        itemPayloads.add({
          'itinerary_day_id': itineraryDayId,
          'place_id': placeId,
          'sequence_no': _positiveInt(
            stop['sequence_no'] ??
                stop['sequenceNo'] ??
                stop['order'] ??
                stop['position'],
            fallback: stopIndex + 1,
          ),
          'start_time': _normalizeSqlTime(
            stop['start_time'] ??
                stop['startTime'] ??
                stop['arrival_time'] ??
                stop['arrivalTime'] ??
                stop['time'],
          ),
          'end_time': _normalizeSqlTime(
            stop['end_time'] ??
                stop['endTime'] ??
                stop['departure_time'] ??
                stop['departureTime'],
          ),
          'visit_duration_minutes': _positiveInt(
            stop['visit_duration_minutes'] ??
                stop['visitDurationMinutes'] ??
                stop['duration_minutes'] ??
                stop['durationMinutes'] ??
                stop['average_visit_minutes'] ??
                _nestedValue(stop, 'place', 'average_visit_minutes') ??
                _nestedValue(stop, 'raw', 'average_visit_minutes'),
            fallback: 60,
          ),
          'estimated_visit_cost': _firstDouble(
            [
              stop['estimated_visit_cost'],
              stop['estimatedVisitCost'],
              stop['entry_fee'],
              stop['entryFee'],
              _nestedValue(stop, 'place', 'entry_fee'),
              _nestedValue(stop, 'raw', 'entry_fee'),
            ],
            fallback: 0,
          ),
          'predicted_crowd_score': _firstNullableDouble([
            stop['predicted_crowd_score'],
            stop['predictedCrowdScore'],
            stop['crowd_score'],
            stop['crowdScore'],
          ]),
          'predicted_crowd_level': _firstNonEmptyString([
            stop['predicted_crowd_level'],
            stop['predictedCrowdLevel'],
            stop['crowd_level'],
            stop['crowdLevel'],
          ]),
          'is_completed': false,
          'notes': _firstNonEmptyString([stop['notes'], stop['note']]),
          'item_type': _resolveItemType(stop),
          'source_type': _resolveSourceType(stop),
          'external_place_id': _firstNonEmptyString([
            stop['external_place_id'],
            stop['externalPlaceId'],
            _nestedValue(stop, 'place', 'external_place_id'),
            _nestedValue(stop, 'raw', 'external_place_id'),
          ]),
        });
      }

      await supabase.from('itinerary_items').insert(itemPayloads);
    }
  }

  Future<List<Map<String, dynamic>>> loadItinerary(
      String tripId,
      ) async {
    final rawDays = await supabase
        .from('itinerary_days')
        .select()
        .eq('trip_id', tripId)
        .order(
      'day_number',
      ascending: true,
    );

    final result = <Map<String, dynamic>>[];

    for (final rawDay in rawDays) {
      final day = Map<String, dynamic>.from(
        rawDay as Map,
      );

      final dayId =
          day['id']?.toString() ?? '';

      if (dayId.isEmpty) {
        result.add({
          ...day,
          'stops': <Map<String, dynamic>>[],
        });
        continue;
      }

      final rawItems = await supabase
          .from('itinerary_items')
          .select('*, places(*)')
          .eq(
        'itinerary_day_id',
        dayId,
      )
          .order(
        'sequence_no',
        ascending: true,
      );

      final stops = <Map<String, dynamic>>[];

      for (final rawItem in rawItems) {
        final item =
        Map<String, dynamic>.from(
          rawItem as Map,
        );

        // Supabase returns the joined relation under `places`,
        // because the relation is queried as places(*).
        final dynamic joinedPlace =
        item['places'];

        final Map<String, dynamic> place =
        joinedPlace is Map
            ? Map<String, dynamic>.from(
          joinedPlace,
        )
            : <String, dynamic>{};

        // Keep the itinerary item UUID separately.
        final String itineraryItemId =
            item['id']?.toString() ?? '';

        if (itineraryItemId.isNotEmpty) {
          item['itinerary_item_id'] =
              itineraryItemId;
        }

        // Keep both nested forms for compatibility with pages
        // that expect either stop['place'] or stop['places'].
        if (place.isNotEmpty) {
          item['place'] = place;
          item['places'] = place;
        }

        // AIItineraryPage expects the STOP itself to look like a place.
        // Flatten joined place fields onto the stop map.
        for (final entry in place.entries) {
          if (entry.value == null) {
            continue;
          }

          final current = item[entry.key];

          final bool currentIsEmpty =
              current == null ||
                  current.toString().trim().isEmpty;

          if (currentIsEmpty) {
            item[entry.key] = entry.value;
          }
        }

        // IMPORTANT:
        // In the live planner, stop['id'] is places.id.
        // When loading from itinerary_items, item['id'] is instead the
        // itinerary_items.id. Convert it back so the editor, map,
        // place-detail query, replace/remove logic, etc. all receive
        // the same shape as a freshly generated itinerary.
        final String placeId =
        (item['place_id'] ??
            place['id'] ??
            '')
            .toString()
            .trim();

        if (placeId.isNotEmpty) {
          item['place_id'] = placeId;
          item['id'] = placeId;
        }

        // Useful aliases expected by different UI layers.
        if ((item['name'] == null ||
            item['name']
                .toString()
                .trim()
                .isEmpty) &&
            place['name'] != null) {
          item['name'] = place['name'];
        }

        if ((item['place_name'] == null ||
            item['place_name']
                .toString()
                .trim()
                .isEmpty) &&
            place['name'] != null) {
          item['place_name'] =
          place['name'];
        }

        // itinerary_items stores visit duration and visit cost under
        // different column names from the live planner stop model.
        item['average_visit_minutes'] ??=
        item['visit_duration_minutes'];

        item['entry_fee'] ??=
        item['estimated_visit_cost'];

        stops.add(item);
      }

      result.add({
        ...day,
        'stops': stops,
      });
    }

    return result;
  }

  Future<Map<String, dynamic>> updateExistingItinerary({
    required String tripId,
    required List<Map<String, dynamic>> itinerary,
    Map<String, dynamic>? preferences,
  }) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw StateError(
        'Please login before editing a trip.',
      );
    }

    final String normalizedTripId =
    tripId.trim();

    if (normalizedTripId.isEmpty) {
      throw StateError(
        'Cannot update itinerary because trip id is missing.',
      );
    }

    if (itinerary.isEmpty) {
      throw StateError(
        'Cannot save an empty itinerary.',
      );
    }

    final existingTrip =
    Map<String, dynamic>.from(
      await supabase
          .from('trips')
          .select()
          .eq('id', normalizedTripId)
          .single(),
    );

    final String? startDate =
    _nullableDateString(
      existingTrip['start_date'] ??
          preferences?['start_date'],
    );

    // Keep the same trip row / trip_id.
    // Only replace itinerary_days + itinerary_items.
    // This preserves trip_members, invitations, ready state, etc.
    await _deleteSavedItinerary(
      normalizedTripId,
    );

    await _saveItinerary(
      tripId: normalizedTripId,
      itinerary: itinerary,
      tripStartDate: startDate,
    );

    final updatePayload =
    <String, dynamic>{
      'duration_days': itinerary.length,
      'estimated_total_cost':
      _calculateEstimatedTotalCost(
        itinerary,
      ),
      'total_distance_km':
      _calculateTotalDistanceKm(
        itinerary,
      ),
      'total_travel_minutes':
      _calculateTotalTravelMinutes(
        itinerary,
      ),
      'updated_at':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    };

    await supabase
        .from('trips')
        .update(updatePayload)
        .eq('id', normalizedTripId);

    return Map<String, dynamic>.from(
      await supabase
          .from('trips')
          .select()
          .eq('id', normalizedTripId)
          .single(),
    );
  }

  Future<void> _deleteSavedItinerary(
      String tripId,
      ) async {
    final rows = await supabase
        .from('itinerary_days')
        .select('id')
        .eq('trip_id', tripId);

    final List<String> dayIds = [];

    for (final raw in rows) {
      final row =
      Map<String, dynamic>.from(
        raw as Map,
      );

      final String id =
          row['id']?.toString() ?? '';

      if (id.isNotEmpty) {
        dayIds.add(id);
      }
    }

    if (dayIds.isNotEmpty) {
      await supabase
          .from('itinerary_items')
          .delete()
          .inFilter(
        'itinerary_day_id',
        dayIds,
      );
    }

    await supabase
        .from('itinerary_days')
        .delete()
        .eq('trip_id', tripId);
  }

  Future<void> _cleanupFailedTrip(String tripId) async {
    try {
      final days = await supabase
          .from('itinerary_days')
          .select('id')
          .eq('trip_id', tripId);

      for (final row in days.whereType<Map>()) {
        final dayId = row['id']?.toString();
        if (dayId != null && dayId.isNotEmpty) {
          await supabase
              .from('itinerary_items')
              .delete()
              .eq('itinerary_day_id', dayId);
        }
      }

      await supabase.from('itinerary_days').delete().eq('trip_id', tripId);
      await supabase.from('trips').delete().eq('id', tripId);
    } catch (_) {
      // Keep original error.
    }
  }

  String? _extractPlaceId(Map<String, dynamic> stop) {
    final place = stop['place'];
    final raw = stop['raw'];

    final candidates = <dynamic>[
      stop['place_id'],
      stop['placeId'],
      stop['id'],
      if (place is Map) place['id'],
      if (place is Map) place['place_id'],
      if (raw is Map) raw['id'],
      if (raw is Map) raw['place_id'],
    ];

    for (final candidate in candidates) {
      final value = candidate?.toString().trim() ?? '';
      if (_looksLikeUuid(value)) return value;
    }
    return null;
  }

  String? _extractPlaceName(Map<String, dynamic> stop) {
    return _firstNonEmptyString([
      stop['name'],
      stop['place_name'],
      stop['placeName'],
      _nestedValue(stop, 'place', 'name'),
      _nestedValue(stop, 'raw', 'name'),
    ]);
  }

  String _resolveItemType(Map<String, dynamic> stop) {
    final explicit = _firstNonEmptyString([
      stop['item_type'],
      stop['itemType'],
    ]);
    if (explicit != null) return explicit.toLowerCase();

    final text = [
      stop['category'],
      stop['place_type'],
      stop['type'],
      stop['meal_type'],
      _nestedValue(stop, 'place', 'place_type'),
    ].where((e) => e != null).map((e) => e.toString().toLowerCase()).join(' ');

    if (text.contains('breakfast') ||
        text.contains('lunch') ||
        text.contains('dinner') ||
        text.contains('food') ||
        text.contains('restaurant') ||
        text.contains('cafe') ||
        text.contains('hawker')) {
      return 'food';
    }
    return 'place';
  }

  String _resolveSourceType(Map<String, dynamic> stop) {
    final explicit = _firstNonEmptyString([
      stop['source_type'],
      stop['sourceType'],
    ]);
    if (explicit != null) return explicit.toLowerCase();

    final external = _firstNonEmptyString([
      stop['external_source'],
      stop['externalSource'],
      _nestedValue(stop, 'place', 'external_source'),
      _nestedValue(stop, 'raw', 'external_source'),
    ]);

    return external?.toLowerCase() ?? 'supabase';
  }

  String _normalizeTravelStyle(dynamic rawValue) {
    final value = rawValue?.toString().trim().toLowerCase() ?? '';
    if (value.contains('solo')) return 'solo';
    if (value.contains('couple')) return 'couple';
    if (value.contains('family')) return 'family';
    if (value.contains('friend')) return 'friends';
    return 'solo';
  }

  String _buildTripName(
      String destinationCity,
      Map<String, dynamic> preferences,
      ) {
    return _firstNonEmptyString([
      preferences['trip_name'],
      preferences['name'],
    ]) ??
        '$destinationCity Adventure';
  }

  String? _resolveDayDate({
    required Map<String, dynamic> day,
    required String? tripStartDate,
    required int dayIndex,
  }) {
    final explicit = _nullableDateString(
      day['itinerary_date'] ?? day['date'],
    );
    if (explicit != null) return explicit;
    if (tripStartDate == null) return null;

    final start = DateTime.tryParse(tripStartDate);
    if (start == null) return null;
    return _databaseDate(start.add(Duration(days: dayIndex)));
  }

  String? _calculateEndDate(String? startDate, int durationDays) {
    if (startDate == null) return null;
    final start = DateTime.tryParse(startDate);
    if (start == null) return null;
    return _databaseDate(
      start.add(Duration(days: durationDays > 0 ? durationDays - 1 : 0)),
    );
  }

  String? _nullableDateString(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return _databaseDate(value);
    final raw = value.toString().trim();
    if (raw.isEmpty || raw.toLowerCase() == 'null') return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return _databaseDate(parsed);
  }

  String _databaseDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String? _normalizeSqlTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) {
      return _formatTime(value.hour, value.minute, value.second);
    }

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    final twelve = RegExp(
      r'^(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(raw);

    if (twelve != null) {
      var hour = int.parse(twelve.group(1)!);
      final minute = int.parse(twelve.group(2)!);
      final second = int.tryParse(twelve.group(3) ?? '') ?? 0;
      final period = twelve.group(4)!.toUpperCase();
      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
      return _formatTime(hour, minute, second);
    }

    final twentyFour = RegExp(
      r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$',
    ).firstMatch(raw);

    if (twentyFour != null) {
      final hour = int.parse(twentyFour.group(1)!);
      final minute = int.parse(twentyFour.group(2)!);
      final second = int.tryParse(twentyFour.group(3) ?? '') ?? 0;
      if (hour <= 23 && minute <= 59 && second <= 59) {
        return _formatTime(hour, minute, second);
      }
    }

    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return _formatTime(parsed.hour, parsed.minute, parsed.second);
    }
    return null;
  }

  String _formatTime(int h, int m, int s) {
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> _extractStops(Map<String, dynamic> day) {
    final rawStops = day['stops'] ??
        day['items'] ??
        day['places'] ??
        day['itinerary_items'];
    if (rawStops is! List) return const [];
    return rawStops
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  double _calculateEstimatedTotalCost(List<Map<String, dynamic>> itinerary) {
    var total = 0.0;
    for (final day in itinerary) {
      total += _calculateStopsEstimatedCost(_extractStops(day));
    }
    return _round2(total);
  }

  double _calculateStopsEstimatedCost(List<Map<String, dynamic>> stops) {
    var total = 0.0;
    for (final stop in stops) {
      total += _firstDouble([
        stop['estimated_visit_cost'],
        stop['estimatedVisitCost'],
        stop['entry_fee'],
        stop['entryFee'],
        _nestedValue(stop, 'place', 'entry_fee'),
        _nestedValue(stop, 'raw', 'entry_fee'),
      ], fallback: 0);

      final transport = _firstNullableDouble([
        stop['estimated_transport_cost'],
        stop['estimatedTransportCost'],
      ]);
      if (transport != null) total += transport;

      final meal = _firstNullableDouble([
        stop['estimated_food_cost'],
        stop['estimatedFoodCost'],
        stop['estimated_meal_cost'],
        stop['estimatedMealCost'],
        stop['meal_cost'],
      ]);
      if (meal != null) total += meal;
    }
    return _round2(total);
  }

  double _calculateTotalDistanceKm(List<Map<String, dynamic>> itinerary) {
    var total = 0.0;
    for (final day in itinerary) {
      total += _calculateStopsDistanceKm(_extractStops(day));
    }
    return _round2(total);
  }

  double _calculateStopsDistanceKm(List<Map<String, dynamic>> stops) {
    var total = 0.0;
    for (final stop in stops) {
      total += _firstDouble([
        stop['distance_km'],
        stop['distanceKm'],
        stop['travel_distance_km'],
        stop['travelDistanceKm'],
      ], fallback: 0);
    }
    return _round2(total);
  }

  int _calculateTotalTravelMinutes(List<Map<String, dynamic>> itinerary) {
    var total = 0;
    for (final day in itinerary) {
      total += _calculateStopsTravelMinutes(_extractStops(day));
    }
    return total;
  }

  int _calculateStopsTravelMinutes(List<Map<String, dynamic>> stops) {
    var total = 0;
    for (final stop in stops) {
      total += _firstInt([
        stop['travel_minutes'],
        stop['travelMinutes'],
        stop['travel_time_minutes'],
        stop['travelTimeMinutes'],
        stop['transport_minutes'],
        stop['transportMinutes'],
      ], fallback: 0);
    }
    return total;
  }

  dynamic _nestedValue(
      Map<String, dynamic> source,
      String parentKey,
      String childKey,
      ) {
    final parent = source[parentKey];
    if (parent is Map) return parent[childKey];
    return null;
  }

  String? _firstNonEmptyString(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
    }
    return null;
  }

  int _positiveInt(dynamic value, {required int fallback}) {
    final parsed = _toInt(value);
    return parsed > 0 ? parsed : fallback;
  }

  int _firstInt(List<dynamic> values, {required int fallback}) {
    for (final value in values) {
      if (value == null) continue;
      if (value is num) return value.toInt();
      final parsed = int.tryParse(value.toString());
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _firstDouble(List<dynamic> values, {required double fallback}) {
    return _firstNullableDouble(values) ?? fallback;
  }

  double? _firstNullableDouble(List<dynamic> values) {
    for (final value in values) {
      final parsed = _nullableDouble(value);
      if (parsed != null) return parsed < 0 ? 0 : parsed;
    }
    return null;
  }

  double _nonNegativeDouble(dynamic value) {
    final parsed = _toDouble(value);
    return parsed < 0 ? 0 : parsed;
  }

  double? _nullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    final raw = value.toString().trim();
    if (raw.isEmpty || raw.toLowerCase() == 'null') return null;
    return double.tryParse(raw);
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _round2(double value) => (value * 100).round() / 100;

  bool _looksLikeUuid(String value) {
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(value.trim());
  }

}

