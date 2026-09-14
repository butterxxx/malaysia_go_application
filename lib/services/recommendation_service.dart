import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/related_heritage_recommendation.dart';

class RecommendationService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Maximum distance allowed for recommendations.
  static const double maxRecommendationDistanceKm = 20.0;

  // Minimum distance allowed for recommendations.
  //
  // Places closer than 0.05 km (50 metres)
  // are treated as overlapping / duplicate locations
  // and will not be recommended.
  static const double minRecommendationDistanceKm = 0.05;

  // =========================================================
  // GET RELATED HERITAGE RECOMMENDATIONS
  // =========================================================

  Future<List<RelatedHeritageRecommendation>> getRecommendations({
    required String currentPlaceId,
    int limit = 5,
  }) async {
    // ---------------------------------------------------------
    // STEP 1: GET CURRENT PLACE
    // ---------------------------------------------------------

    final Map<String, dynamic>? currentPlace = await _getPlaceById(
      currentPlaceId,
    );

    if (currentPlace == null) {
      throw Exception('Current heritage place was not found.');
    }

    final double? currentLatitude = _toDouble(currentPlace['latitude']);

    final double? currentLongitude = _toDouble(currentPlace['longitude']);

    if (currentLatitude == null || currentLongitude == null) {
      throw Exception('Current heritage place does not have coordinates.');
    }

    final String currentCity = (currentPlace['city'] ?? '').toString().trim();

    final String currentState = (currentPlace['state'] ?? '').toString().trim();

    // ---------------------------------------------------------
    // STEP 2: GET CURRENT PLACE THEMES
    // ---------------------------------------------------------

    final List<int> currentThemeIds = await _getThemeIdsForPlace(
      currentPlaceId,
    );

    if (currentThemeIds.isEmpty) {
      return [];
    }

    // ---------------------------------------------------------
    // STEP 3: GET ALL PLACE-THEME RELATIONSHIPS
    // ---------------------------------------------------------

    final List<Map<String, dynamic>> allPlaceThemeRows =
        await _getAllPlaceThemeRows();

    // ---------------------------------------------------------
    // STEP 4: GROUP THEME IDS BY PLACE
    // ---------------------------------------------------------

    final Map<String, Set<int>> themesByPlace = {};

    for (final row in allPlaceThemeRows) {
      final String? placeId = row['place_id']?.toString();

      final int? themeId = _toInt(row['theme_id']);

      if (placeId == null || themeId == null) {
        continue;
      }

      themesByPlace.putIfAbsent(placeId, () => <int>{}).add(themeId);
    }

    // ---------------------------------------------------------
    // STEP 5:
    // FIND PLACES WITH AT LEAST ONE SHARED THEME
    // ---------------------------------------------------------

    final Set<int> currentThemeSet = currentThemeIds.toSet();

    final Set<String> candidatePlaceIds = <String>{};

    for (final entry in themesByPlace.entries) {
      final String candidatePlaceId = entry.key;

      // Do not recommend itself.
      if (candidatePlaceId == currentPlaceId) {
        continue;
      }

      final Set<int> candidateThemes = entry.value;

      final Set<int> sharedThemes = candidateThemes.intersection(
        currentThemeSet,
      );

      if (sharedThemes.isEmpty) {
        continue;
      }

      candidatePlaceIds.add(candidatePlaceId);
    }

    if (candidatePlaceIds.isEmpty) {
      return [];
    }

    // ---------------------------------------------------------
    // STEP 6: GET CANDIDATE PLACE RECORDS
    // ---------------------------------------------------------

    final List<Map<String, dynamic>> candidatePlaces = await _getPlacesByIds(
      candidatePlaceIds.toList(),
    );

    // ---------------------------------------------------------
    // STEP 7: GET HERITAGE THEME NAMES
    // ---------------------------------------------------------

    final Map<int, String> themeNames = await _getThemeNames();

    // ---------------------------------------------------------
    // STEP 8:
    // CALCULATE DISTANCE + RELEVANCE SCORE
    // ---------------------------------------------------------

    final List<RelatedHeritageRecommendation> recommendations = [];

    for (final place in candidatePlaces) {
      final String placeId = place['id'].toString();

      // Extra protection:
      // never recommend the current place itself.
      if (placeId == currentPlaceId) {
        continue;
      }

      final double? latitude = _toDouble(place['latitude']);

      final double? longitude = _toDouble(place['longitude']);

      if (latitude == null || longitude == null) {
        continue;
      }

      // -------------------------------------------------------
      // DISTANCE
      // -------------------------------------------------------

      final double distanceKm = _calculateDistanceKm(
        currentLatitude,
        currentLongitude,
        latitude,
        longitude,
      );

      // -------------------------------------------------------
      // FILTER OVERLAPPING / DUPLICATE LOCATIONS
      //
      // If another place has the same or almost the same
      // latitude / longitude as the current landmark,
      // the calculated distance will be extremely small.
      //
      // Example:
      //
      // Penang City Hall
      // Penang Town Hall
      //
      // If both database records use the same coordinates,
      // distance = 0.0 km.
      //
      // Anything below 0.05 km (50 metres) is treated
      // as overlapping and excluded from recommendations.
      // -------------------------------------------------------

      if (distanceKm < minRecommendationDistanceKm) {
        continue;
      }

      // -------------------------------------------------------
      // FILTER PLACES THAT ARE TOO FAR
      // -------------------------------------------------------

      if (distanceKm > maxRecommendationDistanceKm) {
        continue;
      }

      // -------------------------------------------------------
      // SHARED THEMES
      // -------------------------------------------------------

      final Set<int> candidateThemeIds = themesByPlace[placeId] ?? <int>{};

      final Set<int> sharedThemeIds = candidateThemeIds.intersection(
        currentThemeSet,
      );

      if (sharedThemeIds.isEmpty) {
        continue;
      }

      final List<String> sharedThemes = sharedThemeIds
          .map((themeId) => themeNames[themeId])
          .whereType<String>()
          .toList();

      sharedThemes.sort();

      // -------------------------------------------------------
      // THEME SCORE
      //
      // Every shared theme = +4
      // -------------------------------------------------------

      final int themeScore = sharedThemeIds.length * 4;

      // -------------------------------------------------------
      // DISTANCE SCORE
      // -------------------------------------------------------

      final int distanceScore = _calculateDistanceScore(distanceKm);

      // -------------------------------------------------------
      // LOCATION SCORE
      //
      // Same city  = +2
      // Same state = +1
      // -------------------------------------------------------

      final String candidateCity = (place['city'] ?? '').toString().trim();

      final String candidateState = (place['state'] ?? '').toString().trim();

      int locationScore = 0;

      if (currentCity.isNotEmpty &&
          candidateCity.isNotEmpty &&
          currentCity.toLowerCase() == candidateCity.toLowerCase()) {
        locationScore += 2;
      }

      if (currentState.isNotEmpty &&
          candidateState.isNotEmpty &&
          currentState.toLowerCase() == candidateState.toLowerCase()) {
        locationScore += 1;
      }

      // -------------------------------------------------------
      // FINAL SCORE
      // -------------------------------------------------------

      final int totalScore = themeScore + distanceScore + locationScore;

      // -------------------------------------------------------
      // IMAGE URL
      // -------------------------------------------------------

      final String? imageUrl = _getImageUrlFromPath(place['image_path']);

      // -------------------------------------------------------
      // ADD RECOMMENDATION
      // -------------------------------------------------------

      recommendations.add(
        RelatedHeritageRecommendation(
          placeId: placeId,

          name: (place['name'] ?? '').toString(),

          city: candidateCity,

          state: candidateState.isEmpty ? null : candidateState,

          imageUrl: imageUrl,

          latitude: latitude,

          longitude: longitude,

          distanceKm: distanceKm,

          sharedThemes: sharedThemes,

          themeScore: themeScore,

          distanceScore: distanceScore,

          locationScore: locationScore,

          totalScore: totalScore,
        ),
      );
    }

    // ---------------------------------------------------------
    // STEP 9: SORT
    //
    // Higher score first.
    //
    // If scores are equal,
    // nearer place comes first.
    // ---------------------------------------------------------

    recommendations.sort((a, b) {
      final int scoreComparison = b.totalScore.compareTo(a.totalScore);

      if (scoreComparison != 0) {
        return scoreComparison;
      }

      return a.distanceKm.compareTo(b.distanceKm);
    });

    // ---------------------------------------------------------
    // STEP 10: RETURN TOP RESULTS
    // ---------------------------------------------------------

    if (recommendations.length <= limit) {
      return recommendations;
    }

    return recommendations.take(limit).toList();
  }

  // =========================================================
  // GET SINGLE PLACE
  // =========================================================

  Future<Map<String, dynamic>?> _getPlaceById(String placeId) async {
    final List<dynamic> response = await _supabase
        .from('places')
        .select('id, name, city, state, latitude, longitude')
        .eq('id', placeId)
        .limit(1);

    if (response.isEmpty) {
      return null;
    }

    return Map<String, dynamic>.from(response.first);
  }

  // =========================================================
  // GET MULTIPLE PLACES
  // =========================================================

  Future<List<Map<String, dynamic>>> _getPlacesByIds(
    List<String> placeIds,
  ) async {
    if (placeIds.isEmpty) {
      return [];
    }

    final List<dynamic> response = await _supabase
        .from('places')
        .select('id, name, city, state, latitude, longitude, image_path')
        .inFilter('id', placeIds);

    return response.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  // =========================================================
  // GET THEME IDS FOR ONE PLACE
  // =========================================================

  Future<List<int>> _getThemeIdsForPlace(String placeId) async {
    final List<dynamic> response = await _supabase
        .from('place_heritage_themes')
        .select('theme_id')
        .eq('place_id', placeId);

    return response
        .map((row) => _toInt(row['theme_id']))
        .whereType<int>()
        .toList();
  }

  // =========================================================
  // GET ALL PLACE-THEME RELATIONSHIPS
  // =========================================================

  Future<List<Map<String, dynamic>>> _getAllPlaceThemeRows() async {
    final List<dynamic> response = await _supabase
        .from('place_heritage_themes')
        .select('place_id, theme_id');

    return response.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  // =========================================================
  // GET THEME ID → NAME MAP
  // =========================================================

  Future<Map<int, String>> _getThemeNames() async {
    final List<dynamic> response = await _supabase
        .from('heritage_themes')
        .select('id, theme_name');

    final Map<int, String> themeNames = {};

    for (final row in response) {
      final int? id = _toInt(row['id']);

      final String? name = row['theme_name']?.toString();

      if (id == null || name == null || name.trim().isEmpty) {
        continue;
      }

      themeNames[id] = name.trim();
    }

    return themeNames;
  }

  // =========================================================
  // GET PLACE IMAGE URL
  //
  // Uses the same Supabase Storage bucket as
  // HeritagePlaceService:
  //
  // places.image_path
  //        ↓
  // place-images bucket
  //        ↓
  // Public URL
  // =========================================================

  String? _getImageUrlFromPath(dynamic imagePath) {
    if (imagePath == null) {
      return null;
    }

    final String path = imagePath.toString().trim();

    if (path.isEmpty) {
      return null;
    }

    return _supabase.storage.from('place-images').getPublicUrl(path);
  }

  // =========================================================
  // DISTANCE SCORE
  // =========================================================

  int _calculateDistanceScore(double distanceKm) {
    if (distanceKm <= 2) {
      return 5;
    }

    if (distanceKm <= 5) {
      return 4;
    }

    if (distanceKm <= 10) {
      return 2;
    }

    if (distanceKm <= 20) {
      return 1;
    }

    return 0;
  }

  // =========================================================
  // HAVERSINE DISTANCE
  //
  // Calculates straight-line distance between
  // two latitude / longitude coordinates.
  //
  // No Google Maps API is required.
  // =========================================================

  double _calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadiusKm = 6371.0;

    final double dLat = _degreesToRadians(lat2 - lat1);

    final double dLon = _degreesToRadians(lon2 - lon1);

    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadiusKm * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  // =========================================================
  // SAFE TYPE CONVERSION
  // =========================================================

  double? _toDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is double) {
      return value;
    }

    if (value is int) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  int? _toInt(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    return int.tryParse(value.toString());
  }
}