import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/audio_guide_item.dart';

class AudioGuideService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // =========================================================
  // STORAGE BUCKET
  // =========================================================

  static const String timelineImageBucket = 'heritage-timeline-images';

  // =========================================================
  // GET AUDIO GUIDE ITEMS
  //
  // historical_places.id
  //        ↓
  // heritage_timeline_events.historical_place_id
  //        ↓
  // AudioGuideItem list
  // =========================================================

  Future<List<AudioGuideItem>> getAudioGuideItems(
    String historicalPlaceId,
  ) async {
    try {
      final List<dynamic> response = await _supabase
          .from('heritage_timeline_events')
          .select('''
                id,
                historical_place_id,
                event_year,
                event_title,
                event_description,
                image_path,
                image_caption,
                display_order,
                is_active
                ''')
          .eq('historical_place_id', historicalPlaceId)
          .eq('is_active', true)
          .order('display_order', ascending: true)
          .order('event_year', ascending: true);

      final List<AudioGuideItem> items = response
          .map((row) => AudioGuideItem.fromMap(Map<String, dynamic>.from(row)))
          .where((item) => item.hasStory)
          .toList();

      return items;
    } catch (e) {
      throw Exception('Failed to load audio guide items: $e');
    }
  }

  // =========================================================
  // GET SINGLE AUDIO GUIDE ITEM
  // =========================================================

  Future<AudioGuideItem?> getAudioGuideItemById(String eventId) async {
    try {
      final Map<String, dynamic>? response = await _supabase
          .from('heritage_timeline_events')
          .select('''
                id,
                historical_place_id,
                event_year,
                event_title,
                event_description,
                image_path,
                image_caption,
                display_order,
                is_active
                ''')
          .eq('id', eventId)
          .eq('is_active', true)
          .maybeSingle();

      if (response == null) {
        return null;
      }

      final AudioGuideItem item = AudioGuideItem.fromMap(response);

      if (!item.hasStory) {
        return null;
      }

      return item;
    } catch (e) {
      throw Exception('Failed to load audio guide item: $e');
    }
  }

  // =========================================================
  // GET TIMELINE IMAGE URL
  // =========================================================

  String? getImageUrl(AudioGuideItem item) {
    final String? imagePath = item.imagePath;

    if (imagePath == null || imagePath.trim().isEmpty) {
      return null;
    }

    return _supabase.storage
        .from(timelineImageBucket)
        .getPublicUrl(imagePath.trim());
  }

  // =========================================================
  // BUILD FULL STORY
  //
  // Used when user taps "Play Full Story".
  //
  // Example:
  //
  // "1986. KOMTAR Completed.
  //  KOMTAR was completed...
  //
  //  1997. KOMTAR in the Late 1990s.
  //  By 1997..."
  // =========================================================

  String buildFullStory(List<AudioGuideItem> items) {
    if (items.isEmpty) {
      return '';
    }

    final StringBuffer buffer = StringBuffer();

    for (int index = 0; index < items.length; index++) {
      final AudioGuideItem item = items[index];

      buffer.write('${item.eventYear}. ');

      buffer.write('${item.eventTitle}. ');

      buffer.write(item.eventDescription);

      if (index != items.length - 1) {
        buffer.write('\n\n');
      }
    }

    return buffer.toString().trim();
  }
}
