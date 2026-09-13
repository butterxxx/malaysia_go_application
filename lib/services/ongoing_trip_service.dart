import 'package:supabase_flutter/supabase_flutter.dart';

class OngoingTripService {
  OngoingTripService({SupabaseClient? client})
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  Future<List<Map<String, dynamic>>> loadTripsByStatus(
    String status,
  ) async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      throw StateError('Please login first.');
    }

    final owned = await supabase
        .from('trips')
        .select()
        .eq('user_id', user.id)
        .eq('trip_status', status);

    List<dynamic> memberRows = const [];
    try {
      memberRows = await supabase
          .from('trip_members')
          .select('trip_id, role')
          .eq('user_id', user.id);
    } catch (_) {
      memberRows = const [];
    }

    final ownedIds = <String>{
      for (final raw in owned)
        (raw as Map)['id'].toString(),
    };

    final joinedIds = <String>[];
    final roleByTrip = <String, String>{};

    for (final raw in memberRows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['trip_id']?.toString() ?? '';
      if (id.isEmpty) continue;
      roleByTrip[id] = row['role']?.toString() ?? 'editor';
      if (!ownedIds.contains(id)) joinedIds.add(id);
    }

    List<dynamic> joined = const [];
    if (joinedIds.isNotEmpty) {
      joined = await supabase
          .from('trips')
          .select()
          .inFilter('id', joinedIds)
          .eq('trip_status', status);
    }

    final merged = <String, Map<String, dynamic>>{};

    for (final raw in owned) {
      final row = Map<String, dynamic>.from(raw as Map);
      row['_membership_role'] = 'owner';
      merged[row['id'].toString()] = row;
    }

    for (final raw in joined) {
      final row = Map<String, dynamic>.from(raw as Map);
      row['_membership_role'] =
          roleByTrip[row['id'].toString()] ?? 'editor';
      merged[row['id'].toString()] = row;
    }

    final result = merged.values.toList();
    result.sort((a, b) {
      final ad = DateTime.tryParse(
        (a['start_date'] ?? a['started_at'] ?? '').toString(),
      );
      final bd = DateTime.tryParse(
        (b['start_date'] ?? b['started_at'] ?? '').toString(),
      );
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return ad.compareTo(bd);
    });

    return result;
  }

  Future<List<Map<String, dynamic>>> loadItinerary(
    String tripId,
  ) async {
    final daysRaw = await supabase
        .from('itinerary_days')
        .select()
        .eq('trip_id', tripId);

    final days = (daysRaw as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    days.sort((a, b) =>
        _dayNumber(a).compareTo(_dayNumber(b)));

    for (final day in days) {
      final dayId = day['id']?.toString() ?? '';
      if (dayId.isEmpty) {
        day['stops'] = <Map<String, dynamic>>[];
        continue;
      }

      List<dynamic> itemsRaw;
      try {
        itemsRaw = await supabase
            .from('itinerary_items')
            .select()
            .eq('itinerary_day_id', dayId);
      } catch (_) {
        itemsRaw = await supabase
            .from('itinerary_items')
            .select()
            .eq('day_id', dayId);
      }

      final items = itemsRaw
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      items.sort((a, b) =>
          _itemOrder(a).compareTo(_itemOrder(b)));

      for (final item in items) {
        final placeId = _firstString(item, const [
          'place_id',
          'destination_place_id',
        ]);

        if (placeId.isNotEmpty) {
          try {
            final place = await supabase
                .from('places')
                .select()
                .eq('id', placeId)
                .maybeSingle();

            if (place != null) {
              item['place'] =
                  Map<String, dynamic>.from(place);
            }
          } catch (_) {}
        }
      }

      day['stops'] = items;
    }

    return days;
  }

  Future<List<Map<String, dynamic>>> loadCheckIns(
    String tripId,
  ) async {
    try {
      final rows = await supabase
          .from('trip_checkins')
          .select()
          .eq('trip_id', tripId);

      return (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> checkIn({
    required String tripId,
    required String placeId,
    String? itineraryItemId,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      throw StateError('Please login first.');
    }

    final existing = await loadCheckIns(tripId);

    final duplicate = existing.any((row) {
      final rowPlace = _firstString(row, const [
        'place_id',
        'destination_place_id',
      ]);
      final rowItem = _firstString(row, const [
        'itinerary_item_id',
        'item_id',
      ]);
      return (placeId.isNotEmpty && rowPlace == placeId) ||
          (itineraryItemId != null &&
              itineraryItemId.isNotEmpty &&
              rowItem == itineraryItemId);
    });

    if (duplicate) return;

    final basePayload = <String, dynamic>{
      'trip_id': tripId,
      'user_id': user.id,
      if (placeId.isNotEmpty) 'place_id': placeId,
    };

    if (itineraryItemId != null &&
        itineraryItemId.isNotEmpty) {
      try {
        await supabase.from('trip_checkins').insert({
          ...basePayload,
          'itinerary_item_id': itineraryItemId,
          'checked_in_at':
              DateTime.now().toUtc().toIso8601String(),
        });
        return;
      } catch (_) {}
    }

    try {
      await supabase.from('trip_checkins').insert({
        ...basePayload,
        'checked_in_at':
            DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Support schemas where checked_in_at has a DB default
      // or where the timestamp column has a different name.
      await supabase
          .from('trip_checkins')
          .insert(basePayload);
    }
  }

  Future<void> completeTrip(
    String tripId,
  ) async {
    await supabase
        .from('trips')
        .update({
          'trip_status': 'completed',
          'completed_at':
              DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', tripId);
  }

  Future<Map<String, dynamic>?> loadCrowd(
    String placeId,
  ) async {
    if (placeId.isEmpty) return null;

    try {
      final rows = await supabase
          .from('place_crowd_forecasts')
          .select()
          .eq('place_id', placeId)
          .limit(1);

      if ((rows as List).isEmpty) return null;
      return Map<String, dynamic>.from(
        rows.first as Map,
      );
    } catch (_) {
      return null;
    }
  }

  static int _dayNumber(
    Map<String, dynamic> row,
  ) {
    for (final key in const [
      'day_number',
      'day_index',
      'sequence',
      'sort_order',
    ]) {
      final value = row[key];
      if (value is num) return value.toInt();
      final parsed = int.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  static int _itemOrder(
    Map<String, dynamic> row,
  ) {
    for (final key in const [
      'stop_order',
      'sort_order',
      'sequence',
      'item_order',
      'position',
    ]) {
      final value = row[key];
      if (value is num) return value.toInt();
      final parsed = int.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  static String _firstString(
    Map<String, dynamic> row,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = row[key];
      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }
}
