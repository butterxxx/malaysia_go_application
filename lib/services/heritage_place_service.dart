import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/heritage_place.dart';

class HeritagePlaceService {
  final SupabaseClient _supabase =
      Supabase.instance.client;

  // ============================================================
  // GET HERITAGE PLACE BY RECOGNITION LABEL
  //
  // TFLite recognition label
  //        ↓
  // historical_places.recognition_label
  //        ↓
  // historical_places.place_id
  //        ↓
  // places.id
  // ============================================================

  Future<HeritagePlace?> getPlaceByRecognitionLabel(
      String recognitionLabel,
      ) async {
    try {
      // --------------------------------------------------------
      // STEP 1:
      // Find place_id from historical_places
      // --------------------------------------------------------

      final Map<String, dynamic>? historicalData =
      await _supabase
          .from('historical_places')
          .select('place_id')
          .eq(
        'recognition_label',
        recognitionLabel,
      )
          .eq(
        'is_active',
        true,
      )
          .maybeSingle();

      if (historicalData == null) {
        return null;
      }

      final String? placeId =
      historicalData['place_id']?.toString();

      if (placeId == null ||
          placeId.trim().isEmpty) {
        return null;
      }

      // --------------------------------------------------------
      // STEP 2:
      // Use place_id to retrieve the actual place
      // --------------------------------------------------------

      final Map<String, dynamic>? placeData =
      await _supabase
          .from('places')
          .select()
          .eq(
        'id',
        placeId,
      )
          .eq(
        'is_active',
        true,
      )
          .maybeSingle();

      if (placeData == null) {
        return null;
      }

      return HeritagePlace.fromMap(
        placeData,
      );
    } catch (e) {
      throw Exception(
        'Failed to load heritage place from Supabase: $e',
      );
    }
  }

  // ============================================================
  // GET PLACE IMAGE URL
  // ============================================================

  String? getPlaceImageUrl(
      HeritagePlace place,
      ) {
    final String? imagePath =
        place.imagePath;

    if (imagePath == null ||
        imagePath.trim().isEmpty) {
      return null;
    }

    return _supabase.storage
        .from('place-images')
        .getPublicUrl(
      imagePath.trim(),
    );
  }
}