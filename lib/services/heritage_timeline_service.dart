import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/heritage_timeline_event.dart';

class HeritageTimelineService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ============================================================
  // GET ALL TIMELINE EVENTS
  // ============================================================

  Future<List<HeritageTimelineEvent>> getTimelineEvents(
    String historicalPlaceId,
  ) async {
    try {
      final List<dynamic> data = await _supabase
          .from('heritage_timeline_events')
          .select()
          .eq('historical_place_id', historicalPlaceId)
          .eq('is_active', true)
          .order('event_year', ascending: true)
          .order('display_order', ascending: true);

      return data
          .map(
            (item) =>
                HeritageTimelineEvent.fromMap(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      throw Exception('Failed to load heritage timeline: $e');
    }
  }

  // ============================================================
  // GET TIMELINE IMAGE URL
  // ============================================================

  String? getTimelineImageUrl(HeritageTimelineEvent event) {
    final String? imagePath = event.imagePath;

    if (imagePath == null || imagePath.trim().isEmpty) {
      return null;
    }

    return _supabase.storage
        .from('heritage-timeline-images')
        .getPublicUrl(imagePath.trim());
  }
}
