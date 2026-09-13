import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/past_present_model.dart';

class HeritageComparisonService {
  final SupabaseClient _supabase =
      Supabase.instance.client;

  // ============================================================
  // GET COMPARISON POINTS BY HISTORICAL PLACE ID
  //
  // Data source:
  // heritage_comparison_points
  //
  // Used by:
  // Past vs Present -> "Changes Through Time"
  // ============================================================

  Future<List<PastPresentComparisonPoint>>
  getComparisonPoints(
      String historicalPlaceId,
      ) async {
    try {
      final List<dynamic> data =
      await _supabase
          .from('heritage_comparison_points')
          .select()
          .eq(
        'historical_place_id',
        historicalPlaceId,
      )
          .eq(
        'is_active',
        true,
      )
          .order(
        'display_order',
        ascending: true,
      );

      return data
          .map(
            (item) =>
            PastPresentComparisonPoint.fromMap(
              item as Map<String, dynamic>,
            ),
      )
          .toList();
    } catch (e) {
      throw Exception(
        'Failed to load heritage comparison points: $e',
      );
    }
  }
}