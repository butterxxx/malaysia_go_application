import 'package:supabase_flutter/supabase_flutter.dart';

class TripLifecycleService {
  TripLifecycleService({
    SupabaseClient? client,
  }) : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  Future<void> markPreparing(
    String tripId,
  ) async {
    await _updateStatus(
      tripId,
      'preparing',
    );
  }

  Future<void> markReady(
    String tripId,
  ) async {
    await _updateStatus(
      tripId,
      'ready',
      extra: {
        'ready_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> startTrip(
    String tripId,
  ) async {
    final trip = await supabase
        .from('trips')
        .select('id, start_date, trip_status')
        .eq('id', tripId)
        .single();

    final status = (trip['trip_status'] ?? '').toString();
    if (status != 'ready') {
      throw StateError('Mark the trip ready before starting it.');
    }

    final rawStart = trip['start_date'];
    if (rawStart != null) {
      final start = DateTime.tryParse(rawStart.toString());
      if (start != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final startDay = DateTime(start.year, start.month, start.day);

        if (today.isBefore(startDay)) {
          throw StateError('This trip has not reached its start date yet.');
        }
      }
    }

    await _updateStatus(
      tripId,
      'ongoing',
      extra: {
        'started_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> completeTrip(
    String tripId,
  ) async {
    await _updateStatus(
      tripId,
      'completed',
      extra: {
        'completed_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> _updateStatus(
    String tripId,
    String status, {
    Map<String, dynamic>? extra,
  }) async {
    final payload = <String, dynamic>{
      'trip_status': status,
      ...?extra,
    };

    await supabase
        .from('trips')
        .update(payload)
        .eq('id', tripId);
  }
}
