import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/historical_place.dart';

class HistoricalPlaceService {
  final SupabaseClient _supabase =
      Supabase.instance.client;

  // ============================================================
  // GET HISTORICAL PLACE BY PLACE ID
  // ============================================================

  Future<HistoricalPlace?>
  getHistoricalPlaceByPlaceId(
      String placeId,
      ) async {
    try {
      debugPrint(
        'Searching historical_places '
            'for place_id: $placeId',
      );

      final Map<String, dynamic>? data =
      await _supabase
          .from('historical_places')
          .select()
          .eq(
        'place_id',
        placeId,
      )
          .eq(
        'is_active',
        true,
      )
          .maybeSingle();

      if (data == null) {
        debugPrint(
          'No historical place found '
              'for place_id: $placeId',
        );

        return null;
      }

      final HistoricalPlace historicalPlace =
      HistoricalPlace.fromMap(
        data,
      );

      debugPrint(
        'Historical place found: '
            '${historicalPlace.heritageTitle}',
      );

      return historicalPlace;
    } catch (e) {
      debugPrint(
        'Error loading historical place: $e',
      );

      rethrow;
    }
  }
}