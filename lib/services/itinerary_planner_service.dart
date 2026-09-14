import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_travel_geoapify_service.dart';
import 'crowd_service.dart';

/// Malaysia Go AI Planner V3.
///
/// Core rules:
/// - Area decides WHERE.
/// - Interests decide WHAT.
/// - Meals are practical day anchors even when Food is not selected.
/// - Selecting Food upgrades meal choices into tourism experiences.
/// - A single selected interest may intentionally dominate the day
///   (e.g. a Heritage-focused trip).
/// - Multiple interests receive coverage/diversity bonuses so one category
///   does not accidentally swallow the whole itinerary.
/// - Route calculation happens only after the day content is selected.
/// - Transportation facts/fare are owned by the Transportation module.
class ItineraryPlannerService {
  // ============================================================
  // SERVICES
  // ============================================================

  final SupabaseClient supabase;
  final AITravelGeoapifyService geoapifyService;
  final CrowdService crowdService;

  ItineraryPlannerService({
    SupabaseClient? supabaseClient,
    AITravelGeoapifyService? geoapify,
    CrowdService? crowd,
  })  : supabase = supabaseClient ?? Supabase.instance.client,
        geoapifyService = geoapify ?? AITravelGeoapifyService(),
        crowdService = crowd ?? CrowdService();

  // ============================================================
  // PLANNER SETTINGS
  // ============================================================

  static const int standardDayStartMinutes = 9 * 60; // 09:00
  static const int foodDayStartMinutes = 8 * 60; // 08:00
  static const int dayEndMinutes = 20 * 60 + 30; // 20:30

  static const int breakfastWindowStartMinutes = 7 * 60 + 30;
  static const int breakfastPreferredMinutes = 8 * 60;
  static const int breakfastWindowEndMinutes = 9 * 60 + 30;

  static const int lunchWindowStartMinutes = 11 * 60 + 30;
  static const int lunchPreferredMinutes = 12 * 60 + 30;
  static const int lunchWindowEndMinutes = 14 * 60;

  static const int dinnerWindowStartMinutes = 17 * 60 + 30;
  static const int dinnerPreferredMinutes = 18 * 60 + 30;
  static const int dinnerWindowEndMinutes = 20 * 60;

  static const int breakfastDurationMinutes = 45;
  static const int lunchDurationMinutes = 60;
  static const int dinnerDurationMinutes = 75;

  static const int defaultAttractionVisitMinutes = 90;
  static const int defaultFoodVisitMinutes = 60;

  // These are candidate-pool limits only. The actual number of
  // attractions in a day is decided by the available time.
  static const int maxAttractionsPerDayPool = 18;
  static const int maxFoodPerDayPool = 12;

  // Meals stay in the same locality whenever possible.
  static const double preferredFoodRadiusKm = 3.5;
  static const double expandedFoodRadiusKm = 6.0;

  // Locality is the primary hard day boundary.
  // This secondary geographic limit prevents opposite edges of a
  // very large locality from being combined into one day.
  static const double maxLocalityDayPairwiseSpreadKm = 6.5;
  static const int maxClusterAttractions = 10;

  // ============================================================
  // MAIN GENERATE
  // ============================================================

  Future<List<Map<String, dynamic>>> generate({
    required Map<String, dynamic> preferences,
  }) async {
    final String destination =
        preferences['destination']?.toString().trim() ?? '';

    final String city =
        preferences['city']?.toString().trim() ?? '';

    final String state =
        preferences['state']?.toString().trim() ?? '';

    final double latitude = _toDouble(
      preferences['latitude'],
    );

    final double longitude = _toDouble(
      preferences['longitude'],
    );

    final double budgetMax = _toDouble(
      preferences['budget_max'],
    );

    final List<String> selectedInterests =
    _toStringList(
      preferences['interests'],
    );

    final int durationDays = _toInt(
      preferences['duration_days'],
    );

    final String travelStyle =
        preferences['travel_style']
            ?.toString()
            .trim() ??
            '';

    final String transportPreference =
        preferences['transport_preference']
            ?.toString()
            .trim() ??
            'Smart / Recommended';

    final List<String> preferredAreas =
    _toStringList(
      preferences['preferred_areas'],
    );

    final String areaMode =
        preferences['area_mode']
            ?.toString()
            .trim()
            .toLowerCase() ??
            'ai';

    final String foodPreference =
        preferences['food_preference']
            ?.toString()
            .trim() ??
            'No Restriction';

    final String dayPlanningStyle =
        preferences['day_planning_style']
            ?.toString()
            .trim() ??
            'AI Decide';

    final bool preferLowCost =
        preferences['prefer_low_cost'] == true;

    if (destination.isEmpty) {
      throw Exception(
        'Destination is missing.',
      );
    }

    if (!_validCoordinate(
      latitude,
      longitude,
    )) {
      throw Exception(
        'Destination coordinates are missing or invalid.',
      );
    }

    if (selectedInterests.isEmpty) {
      throw Exception(
        'At least one interest is required.',
      );
    }

    if (durationDays <= 0) {
      throw Exception(
        'Trip duration is invalid.',
      );
    }

    final DateTime startDate =
    _resolveStartDate(
      preferences,
    );

    // ==========================================================
    // 1. RESOLVE SELECTED PARENT + CHILD CATEGORIES
    // ==========================================================

    final InterestCategoryResolution categoryResolution =
    await _resolveSelectedInterestCategories(
      selectedInterests,
    );

    final bool foodSelected =
        selectedInterests.any(_isFoodInterest) ||
            categoryResolution.selectedParentNames.any(_isFoodInterest);

    debugPrint(
      '[Planner] rawInterests=$selectedInterests '
          'resolvedParents=${categoryResolution.selectedParentNames} '
          'foodSelected=$foodSelected',
    );

    // ==========================================================
    // 2. LOAD CURATED DATABASE PLACES
    // ==========================================================

    final List<Map<String, dynamic>> databasePlaces =
    await _loadDatabasePlaces(
      city:
      city,
      state:
      state,
    );

    debugPrint(
      '[Planner] DB places=${databasePlaces.length}',
    );

    // Penang area selection is data-driven from places.area_name.
    // When the user explicitly selects areas, this becomes a hard
    // geographic scope for planner candidates. Empty selection means
    // AI may choose from the whole destination.
    final Set<String> preferredAreaKeys = preferredAreas
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet();

    final bool hasExplicitAreaScope =
        preferredAreaKeys.isNotEmpty &&
            (areaMode == 'selected' ||
                areaMode == 'manual' ||
                areaMode == 'preferred' ||
                areaMode == 'ai');

    // preferred_areas coming from Create Trip is authoritative.
    // This prevents a stale/mismatched area_mode string from silently
    // throwing away the user's Air Itam / George Town selections.

    final List<Map<String, dynamic>> scopedDatabasePlaces =
    hasExplicitAreaScope
        ? databasePlaces.where((place) {
      final String area =
      _placeAreaName(place).toLowerCase();
      return preferredAreaKeys.contains(area);
    }).toList()
        : databasePlaces;

    if (hasExplicitAreaScope && scopedDatabasePlaces.isEmpty) {
      throw Exception(
        'No active routable places were found in the selected Penang areas.',
      );
    }

    debugPrint(
      '[Planner] areaMode=$areaMode preferredAreas=$preferredAreas '
          'explicitAreaScope=$hasExplicitAreaScope '
          'scopedPlaces=${scopedDatabasePlaces.length}',
    );

    // ==========================================================
    // 3. STRICT INTEREST FILTER
    // ==========================================================

    final List<Map<String, dynamic>> strictDbMatches =
    scopedDatabasePlaces.where(
          (place) {
        if (_isFoodPlace(place)) {
          return foodSelected ||
              _matchesAllowedCategory(
                place,
                categoryResolution,
              );
        }

        return _matchesAllowedCategory(
          place,
          categoryResolution,
        );
      },
    ).toList();

    final List<Map<String, dynamic>> foodDbCandidates =
    scopedDatabasePlaces
        .where(
      _isFoodPlace,
    )
        .where(
          (place) => _foodPreferenceAllows(
        place,
        foodPreference,
      ),
    )
        .toList();

    if (foodSelected && foodDbCandidates.isEmpty) {
      for (final place in scopedDatabasePlaces) {
        final String categories =
        _toStringList(place['categories']).join(' ').toLowerCase();

        if (!categories.contains('food') &&
            !categories.contains('restaurant') &&
            !categories.contains('cafe') &&
            !categories.contains('hawker')) {
          continue;
        }

        if (!_foodPreferenceAllows(place, foodPreference)) {
          continue;
        }

        foodDbCandidates.add(place);
      }
    }

    debugPrint(
      '[Planner][FOOD-DB] selected=$foodSelected '
          'curatedFoodRows=${foodDbCandidates.length}',
    );

    debugPrint(
      '[Planner][DATA-V3] selectedAreas=$preferredAreas '
          'scoped=${scopedDatabasePlaces.length} '
          'strictMatches=${strictDbMatches.length} '
          'selectedInterests=$selectedInterests '
          'resolvedParents=${categoryResolution.selectedParentNames} '
          'allowedCategoryIds=${categoryResolution.allowedCategoryIds.length}',
    );

    // ==========================================================
    // 4. GEOAPIFY FALLBACK ONLY WHEN INTEREST COVERAGE IS THIN
    //
    // Dynamic threshold:
    // roughly 4 attraction candidates per requested day.
    // ==========================================================

    final int minimumRelevantCandidates =
    max(
      8,
      durationDays * 4,
    );

    final List<Map<String, dynamic>> apiPlaces =
    hasExplicitAreaScope
        ? <Map<String, dynamic>>[]
        : await _loadApiFallbackPlaces(
      latitude: latitude,
      longitude: longitude,
      interests: selectedInterests,
      relevantDatabaseCount: strictDbMatches.length,
      requiredMinimum: minimumRelevantCandidates,
    );

    final List<Map<String, dynamic>> strictApiMatches =
    apiPlaces.where(
          (place) =>
          _apiPlaceMatchesSelectedInterests(
            place,
            categoryResolution,
          ),
    ).toList();

    // ==========================================================
    // 5. BUILD ATTRACTION + FOOD POOLS
    // ==========================================================

    final List<Map<String, dynamic>> allStrictMatches =
    _removeDuplicatePlaces([
      ...strictDbMatches,
      ...strictApiMatches,
    ]);

    final List<Map<String, dynamic>> attractionCandidates =
    allStrictMatches
        .where(
          (place) =>
      !_isFoodPlace(
        place,
      ),
    )
        .toList();

    final List<Map<String, dynamic>> foodCandidates =
    _removeDuplicatePlaces([
      ...foodDbCandidates,
      ...strictApiMatches
          .where(_isFoodPlace)
          .where(
            (place) => _foodPreferenceAllows(
          place,
          foodPreference,
        ),
      ),
    ]);

    _sortFoodByPreference(
      foodCandidates,
      foodPreference,
    );

    final List<Map<String, dynamic>> coreCandidates =
    attractionCandidates.isNotEmpty
        ? attractionCandidates
        : foodSelected
        ? foodCandidates
        : <Map<String, dynamic>>[];

    if (coreCandidates.isEmpty) {
      throw Exception(
        'No places matched the selected interests in $destination.',
      );
    }

    // ==========================================================
    // 6. OPENING HOURS
    // ==========================================================

    final Map<String, List<Map<String, dynamic>>> openingHours =
    await _loadOpeningHours(
      scopedDatabasePlaces,
    );

    // ==========================================================
    // 7. RELEVANCE SCORE
    // ==========================================================

    coreCandidates.sort(
          (a, b) => _basePlaceScore(
        b,
        interests:
        selectedInterests,
        budgetMax:
        budgetMax,
        travelStyle:
        travelStyle,
      ).compareTo(
        _basePlaceScore(
          a,
          interests:
          selectedInterests,
          budgetMax:
          budgetMax,
          travelStyle:
          travelStyle,
        ),
      ),
    );

    // ==========================================================
    // 8. SMART DAY-ZONE ASSIGNMENT
    //
    // A day is NOT forced to equal one area_group.
    // Nearby compatible areas may share a day (e.g. George Town + Air Itam)
    // when the combined route remains coherent. Far zones such as
    // Batu Ferringhi are not auto-merged into a George Town day.
    //
    // area_group is a geographic signal, not a hard day boundary.
    // ==========================================================

    final List<DayCluster> dayClusters =
    _clusterPlacesByDay(
      places:
      coreCandidates,
      foodCandidates:
      foodCandidates,
      selectedInterests:
      selectedInterests,
      budgetMax:
      budgetMax,
      requestedDays:
      durationDays,
      originLatitude:
      latitude,
      originLongitude:
      longitude,
      allowCompatibleAreaMerge:
      true,
      travelStyle:
      travelStyle,
    );

    debugPrint(
      '[Planner] locality day clusters=${dayClusters.length}',
    );

    final Set<String> usedPlaceKeys = {};
    final List<Map<String, dynamic>> generatedDays = [];

    double remainingTripBudget =
    budgetMax > 0
        ? budgetMax
        : double.infinity;

    // Food is intentionally a cross-day layer. It is not consumed
    // as a separate day theme even when Food is selected.
    final List<String> nonFoodInterests = selectedInterests
        .where((value) => !_isFoodInterest(value))
        .toList();

    // ==========================================================
    // 9. BUILD EACH DAY
    // ==========================================================

    for (int dayIndex = 0;
    dayIndex < durationDays;
    dayIndex++) {
      final DateTime tripDate =
      startDate.add(
        Duration(
          days:
          dayIndex,
        ),
      );

      if (dayIndex >=
          dayClusters.length) {
        generatedDays.add({
          'day_number':
          dayIndex + 1,
          'title':
          _buildDayTitle(
            dayIndex:
            dayIndex,
            interests:
            selectedInterests,
            city:
            city,
            state:
            state,
          ),
          'date':
          _dateOnlyString(
            tripDate,
          ),
          'cluster_label':
          '',
          'locality':
          '',
          'stops':
          <Map<String, dynamic>>[],
        });

        continue;
      }

      final DayCluster baseCluster =
      dayClusters[
      dayIndex
      ];

      final List<String> dayThemeInterests =
      _interestsForDay(
        planningStyle: dayPlanningStyle,
        nonFoodInterests: nonFoodInterests,
        dayIndex: dayIndex,
      );

      final DayCluster cluster =
      _clusterForDayTheme(
        source: baseCluster,
        themeInterests: dayThemeInterests,
        planningStyle: dayPlanningStyle,
      );

      final List<Map<String, dynamic>> mealCandidates =
      await _ensureMealCandidatesForCluster(
        foodCandidates:
        foodCandidates,
        cluster:
        cluster,
        usedPlaceKeys:
        usedPlaceKeys,
        interests:
        selectedInterests,
        budgetMax:
        budgetMax,
        foodSelected:
        foodSelected,
      );

      debugPrint(
        '[Planner][FOOD] Day ${dayIndex + 1} '
            'zone=${cluster.locality} '
            'zoneKeys=${cluster.localityKeys.join(',')} '
            'foodSelected=$foodSelected '
            'rawInterests=$selectedInterests '
            'allFoodDb=${foodCandidates.length} '
            'mealCandidates=${mealCandidates.length} '
            'mealNames=${mealCandidates.take(8).map((p) => p['name']).join(' | ')}',
      );

      final List<Map<String, dynamic>> dayStops =
      await _buildClusterDay(
        cluster:
        cluster,
        nearbyFood:
        mealCandidates,
        openingHours:
        openingHours,
        interests:
        selectedInterests,
        budgetMax:
        remainingTripBudget,
        usedPlaceKeys:
        usedPlaceKeys,
        tripDate:
        tripDate,
        startingLatitude:
        latitude,
        startingLongitude:
        longitude,
        foodSelected:
        foodSelected,
        travelStyle:
        travelStyle,
        preferLowCost:
        preferLowCost,
        transportPreference:
        transportPreference,
      );

      final int actualFoodStops = dayStops.where((stop) {
        final String type =
            stop['item_type']?.toString().trim().toLowerCase() ?? '';
        return type == 'breakfast' ||
            type == 'lunch' ||
            type == 'dinner' ||
            type == 'meal' ||
            _isFoodPlace(stop);
      }).length;

      debugPrint(
        '[Planner][RESULT] Day ${dayIndex + 1} '
            'foodSelected=$foodSelected '
            'actualFoodStops=$actualFoodStops '
            'route=${dayStops.map((s) => "${_placeAreaName(s)}:${s['name']}").join(" -> ")}',
      );

      if (remainingTripBudget.isFinite) {
        double knownDayCost = 0;

        for (final stop in dayStops) {
          if (stop['entry_fee'] != null) {
            knownDayCost +=
                _toDouble(
                  stop['entry_fee'],
                );
          }
        }

        remainingTripBudget =
            max(
              0,
              remainingTripBudget -
                  knownDayCost,
            ).toDouble();
      }

      final String clusterLabel =
      _clusterLabel(
        cluster,
      );

      debugPrint(
        '[Planner] Day ${dayIndex + 1} '
            '$clusterLabel '
            '${_dateOnlyString(tripDate)} '
            'stops=${dayStops.length}',
      );

      generatedDays.add({
        'day_number':
        dayIndex + 1,
        // Title is generated from the ACTUAL itinerary result.
        // Theme/target interest affects scoring only; it no longer dictates
        // the identity/name of the entire day.
        'title':
        _buildResultBasedDayTitle(
          clusterLabel: clusterLabel,
          stops: dayStops,
          selectedInterests: selectedInterests,
          city: city,
          state: state,
        ),
        'generated_title':
        _buildResultBasedDayTitle(
          clusterLabel: clusterLabel,
          stops: dayStops,
          selectedInterests: selectedInterests,
          city: city,
          state: state,
        ),
        'custom_title': null,
        'date':
        _dateOnlyString(
          tripDate,
        ),
        'cluster_label':
        clusterLabel,
        'locality':
        cluster.locality,
        'stops':
        dayStops,
      });
    }

    return generatedDays;
  }

  // ============================================================
  // CATEGORY RESOLUTION
  // ============================================================

  Future<InterestCategoryResolution>
  _resolveSelectedInterestCategories(
      List<String> selectedInterests,
      ) async {
    final dynamic response = await supabase
        .from('interest_categories')
        .select(
      'id, name, code, parent_category_id, is_active',
    )
        .eq('is_active', true);

    final List<Map<String, dynamic>> rows =
    List<Map<String, dynamic>>.from(
      response,
    );

    final Set<String> wanted = selectedInterests
        .map(
          (e) => e.trim().toLowerCase(),
    )
        .toSet();

    final Set<int> selectedParentIds = {};
    final Set<String> selectedParentNames = {};

    final Map<int, Map<String, dynamic>> rowById = {
      for (final row in rows) _toInt(row['id']): row,
    };

    for (final row in rows) {
      final int id = _toInt(row['id']);

      final String name =
          row['name']?.toString().trim().toLowerCase() ?? '';

      final String code =
          row['code']?.toString().trim().toLowerCase() ?? '';

      final int parentId =
      _toInt(row['parent_category_id']);

      if (!wanted.contains(name) &&
          !wanted.contains(code)) {
        continue;
      }

      if (parentId <= 0) {
        selectedParentIds.add(id);

        if (name.isNotEmpty) {
          selectedParentNames.add(name);
        }

        continue;
      }

      final Map<String, dynamic>? parent =
      rowById[parentId];

      if (parent != null) {
        selectedParentIds.add(parentId);

        final String parentName =
            parent['name']?.toString().trim().toLowerCase() ?? '';

        if (parentName.isNotEmpty) {
          selectedParentNames.add(parentName);
        }
      }
    }

    final Set<int> allowedCategoryIds = {
      ...selectedParentIds,
    };

    for (final row in rows) {
      final int id = _toInt(row['id']);
      final int parentId =
      _toInt(row['parent_category_id']);

      if (selectedParentIds.contains(parentId)) {
        allowedCategoryIds.add(id);
      }
    }

    return InterestCategoryResolution(
      selectedParentIds: selectedParentIds,
      allowedCategoryIds: allowedCategoryIds,
      selectedParentNames: selectedParentNames,
    );
  }

  bool _matchesAllowedCategory(
      Map<String, dynamic> place,
      InterestCategoryResolution resolution,
      ) {
    final List<int> categoryIds =
    _toIntList(
      place['category_ids'],
    );

    if (categoryIds.any(
      resolution.allowedCategoryIds.contains,
    )) {
      return true;
    }

    // Fallback for incomplete mappings:
    // use place_type/category text only to avoid throwing away
    // a clearly matching place whose mapping is not filled yet.
    //
    // This fallback NEVER allows unrelated Adventure/Shopping
    // when Heritage/Food is selected.
    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''} '
        '${place['description'] ?? ''}'
        .toLowerCase();

    for (final parent
    in resolution.selectedParentNames) {
      if (_matchesParentSemantic(
        searchable,
        parent,
      )) {
        return true;
      }
    }

    return false;
  }

  bool _apiPlaceMatchesSelectedInterests(
      Map<String, dynamic> place,
      InterestCategoryResolution resolution,
      ) {
    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''}'
        .toLowerCase();

    for (final parent
    in resolution.selectedParentNames) {
      if (_matchesParentSemantic(
        searchable,
        parent,
      )) {
        return true;
      }
    }

    return false;
  }

  String _canonicalInterestKey(
      String raw,
      ) {
    final String value = raw.trim().toLowerCase();

    if (value.isEmpty) return '';

    // Data V3 parent labels. The UI/database may use the richer names,
    // while the planner keeps stable semantic keys internally.
    if (value == 'culture' ||
        value.contains('culture & arts') ||
        value.contains('culture and arts')) {
      return 'culture';
    }

    if (value == 'food' ||
        value.contains('food & drinks') ||
        value.contains('food and drinks') ||
        value.contains('restaurant') ||
        value.contains('cafe') ||
        value.contains('café') ||
        value.contains('hawker') ||
        value.contains('kopitiam') ||
        value.contains('dessert') ||
        value.contains('bakery') ||
        value.contains('breakfast') ||
        value.contains('brunch') ||
        value.contains('seafood') ||
        value.contains('night market') ||
        value.contains('food court') ||
        value.contains('local specialty')) {
      return 'food';
    }

    if (value == 'nature' ||
        value.contains('nature & scenic') ||
        value.contains('nature and scenic')) {
      return 'nature';
    }

    if (value == 'heritage' ||
        value.contains('heritage & history') ||
        value.contains('heritage and history')) {
      return 'heritage';
    }

    if (value == 'adventure' ||
        value.contains('adventure & fun') ||
        value.contains('adventure and fun')) {
      return 'adventure';
    }

    if (value == 'shopping' ||
        value.contains('shopping & lifestyle') ||
        value.contains('shopping and lifestyle')) {
      return 'shopping';
    }

    return value;
  }

  bool _isFoodInterest(
      String raw,
      ) {
    return _canonicalInterestKey(raw) == 'food';
  }

  bool _matchesParentSemantic(
      String text,
      String parent,
      ) {
    final String value =
    text.toLowerCase();

    final String canonicalParent =
    _canonicalInterestKey(parent);

    switch (canonicalParent) {
      case 'culture':
        return _matchesAny(
          value,
          [
            'culture',
            'museum',
            'gallery',
            'religious',
            'temple',
            'mosque',
            'church',
          ],
        );

      case 'food':
        return _matchesAny(
          value,
          [
            'food',
            'restaurant',
            'cafe',
            'café',
            'hawker',
            'food court',
            'food_court',
            'night market',
            'street food',
            'kopitiam',
            'dessert',
            'bakery',
            'breakfast',
            'brunch',
            'seafood',
            'local specialty',
            'ice cream',
            'drinks',
            'tea',
          ],
        );

      case 'nature':
        return _matchesAny(
          value,
          [
            'nature',
            'natural',
            'beach',
            'park',
            'viewpoint',
            'botanical',
            'garden',
            'wildlife',
          ],
        );

      case 'heritage':
        return _matchesAny(
          value,
          [
            'heritage',
            'historical',
            'historic',
            'monument',
            'fort',
            'heritage street',
            'temple',
            'mosque',
            'church',
            'religious',
            'clan',
            'jetty',
          ],
        );

      case 'adventure':
        return _matchesAny(
          value,
          [
            'adventure',
            'hiking',
            'hike',
            'theme park',
            'water sports',
            'trail',
            'escape',
          ],
        );

      case 'shopping':
        return _matchesAny(
          value,
          [
            'shopping',
            'mall',
            'marketplace',
            'shopping mall',
            'outlet',
          ],
        );

      default:
        return value.contains(
          parent.toLowerCase(),
        );
    }
  }

  // ============================================================
  // PREFERENCE HELPERS
  // ============================================================

  bool _foodPreferenceAllows(
      Map<String, dynamic> place,
      String preference,
      ) {
    final String pref = preference.trim().toLowerCase();

    if (pref.isEmpty ||
        pref == 'no restriction' ||
        pref.contains('no restriction')) {
      return true;
    }

    final String status =
        place['halal_status']?.toString().trim().toLowerCase() ?? '';

    final bool explicitlyNonHalal =
        status.contains('non-halal') ||
            status.contains('non halal') ||
            status == 'not halal';

    final bool explicitlyHalal =
        !explicitlyNonHalal &&
            (status == 'halal' ||
                status.startsWith('halal ') ||
                status.contains('halal certified') ||
                status.contains('muslim-friendly') ||
                status.contains('muslim friendly'));

    if (pref == 'halal only') {
      // Unknown status is not treated as halal. This avoids claiming
      // a venue is suitable when the database does not verify it.
      return explicitlyHalal;
    }

    if (pref == 'prefer halal') {
      // Preference, not a hard exclusion.
      return true;
    }

    return true;
  }

  void _sortFoodByPreference(
      List<Map<String, dynamic>> places,
      String preference,
      ) {
    if (preference.trim().toLowerCase() != 'prefer halal') {
      return;
    }

    int halalRank(Map<String, dynamic> place) {
      final String status =
          place['halal_status']?.toString().trim().toLowerCase() ?? '';

      if (status.contains('non-halal') || status.contains('non halal')) {
        return 2;
      }

      if (status == 'halal' ||
          status.contains('halal certified') ||
          status.contains('muslim-friendly') ||
          status.contains('muslim friendly')) {
        return 0;
      }

      return 1;
    }

    places.sort((a, b) {
      final int rankCompare = halalRank(a).compareTo(halalRank(b));
      if (rankCompare != 0) {
        return rankCompare;
      }

      return _basePlaceScore(
        b,
        interests: const ['Food'],
        budgetMax: double.infinity,
      ).compareTo(
        _basePlaceScore(
          a,
          interests: const ['Food'],
          budgetMax: double.infinity,
        ),
      );
    });
  }

  List<String> _interestsForDay({
    required String planningStyle,
    required List<String> nonFoodInterests,
    required int dayIndex,
  }) {
    if (nonFoodInterests.isEmpty) {
      return [];
    }

    final String style = planningStyle.trim().toLowerCase();

    if (style == 'theme each day') {
      return [nonFoodInterests[dayIndex % nonFoodInterests.length]];
    }

    // AI Decide and Mix Interests both keep all selected non-food
    // interests available. AI Decide may naturally concentrate them
    // based on area/category density; Mix Interests explicitly permits
    // multiple interests in the same day.
    return List<String>.from(nonFoodInterests);
  }

  DayCluster _clusterForDayTheme({
    required DayCluster source,
    required List<String> themeInterests,
    required String planningStyle,
  }) {
    // V3.3: "Theme Each Day" is a preference, not an exclusive filter.
    // Keep all candidates and only place theme matches earlier in the pool.
    if (planningStyle.trim().toLowerCase() != 'theme each day' ||
        themeInterests.isEmpty) {
      return source;
    }

    final List<Map<String, dynamic>> reordered =
    List<Map<String, dynamic>>.from(source.places);

    reordered.sort((a, b) {
      final bool aMatch = themeInterests.any(
            (interest) => _placeMatchesInterestName(a, interest),
      );
      final bool bMatch = themeInterests.any(
            (interest) => _placeMatchesInterestName(b, interest),
      );

      if (aMatch == bMatch) return 0;
      return aMatch ? -1 : 1;
    });

    final DayCluster result = DayCluster(
      places: reordered,
      locality: source.locality,
      localityKeys: source.localityKeys,
    );
    result.recalculateCentroid();
    return result;
  }


  bool _placeMatchesInterestName(
      Map<String, dynamic> place,
      String interest,
      ) {
    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''} '
        '${place['description'] ?? ''}'
        .toLowerCase();

    return _matchesParentSemantic(
      searchable,
      interest.trim().toLowerCase(),
    );
  }

  String _buildResultBasedDayTitle({
    required String clusterLabel,
    required List<Map<String, dynamic>> stops,
    required List<String> selectedInterests,
    required String city,
    required String state,
  }) {
    final String location = clusterLabel.trim().isNotEmpty
        ? clusterLabel.trim()
        : (city.trim().isNotEmpty
        ? city.trim()
        : (state.trim().isNotEmpty ? state.trim() : 'Penang'));

    final Map<String, int> counts = {};
    bool hasFood = false;

    for (final stop in stops) {
      final String itemType =
          stop['item_type']?.toString().trim().toLowerCase() ?? '';

      if (itemType == 'breakfast' ||
          itemType == 'lunch' ||
          itemType == 'dinner' ||
          itemType == 'meal') {
        hasFood = true;
      }

      final Map<String, dynamic> place =
      stop['place'] is Map
          ? Map<String, dynamic>.from(stop['place'] as Map)
          : stop;

      if (_isFoodPlace(place)) {
        hasFood = true;
      }

      for (final interest in selectedInterests) {
        final String clean = interest.trim();
        if (clean.isEmpty || _isFoodInterest(clean)) {
          continue;
        }
        if (_placeMatchesInterestName(place, clean)) {
          final String key = clean.toLowerCase();
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }
    }

    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    String? dominant;
    String? secondary;

    if (ranked.isNotEmpty && ranked.first.value > 0) {
      dominant = _plannerTitleCase(ranked.first.key);
    }
    if (ranked.length > 1 && ranked[1].value > 0) {
      secondary = _plannerTitleCase(ranked[1].key);
    }

    if (dominant == null) {
      return hasFood
          ? '$location Highlights & Local Flavours'
          : '$location Highlights';
    }

    switch (dominant.toLowerCase()) {
      case 'heritage':
        return hasFood
            ? '$location Stories & Local Flavours'
            : '$location Heritage Stories';
      case 'culture':
        return hasFood
            ? '$location Culture & Local Flavours'
            : '$location Cultural Highlights';
      case 'nature':
        return hasFood
            ? '$location Nature & Local Flavours'
            : '$location Nature Escape';
      case 'adventure':
        return hasFood
            ? '$location Adventure & Local Eats'
            : '$location Adventure';
      case 'shopping':
        return hasFood
            ? '$location Markets, Shopping & Bites'
            : '$location Shopping & Markets';
    }

    if (secondary != null &&
        secondary.toLowerCase() != dominant.toLowerCase()) {
      return hasFood
          ? '$location $dominant, $secondary & Flavours'
          : '$location $dominant & $secondary';
    }

    return hasFood
        ? '$location $dominant & Local Flavours'
        : '$location $dominant Highlights';
  }

  String _plannerTitleCase(String value) {
    return value
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) =>
    '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}')
        .join(' ');
  }

  String _buildPlannedDayTitle({
    required String clusterLabel,
    required int dayIndex,
    required List<String> dayThemeInterests,
    required String planningStyle,
    required List<String> allInterests,
    required String city,
    required String state,
  }) {
    final String areaTitle = clusterLabel.isEmpty
        ? (city.isNotEmpty ? city : state)
        : clusterLabel;

    final List<String> nonFood = dayThemeInterests
        .where((value) => !_isFoodInterest(value))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    final List<String> fallbackNonFood = allInterests
        .where((value) => !_isFoodInterest(value))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    final bool foodSelected = allInterests.any(
          (value) => _isFoodInterest(value),
    );

    final List<String> themes =
    List<String>.from(
      nonFood.isNotEmpty ? nonFood : fallbackNonFood,
    );

    // Food stays cross-day, but when the user selected it, do not
    // hide it completely from the itinerary identity.
    if (foodSelected &&
        !themes.any(_isFoodInterest)) {
      themes.add('Food');
    }

    final String themeText = themes.isEmpty
        ? (foodSelected ? 'Food & Highlights' : 'Highlights')
        : themes.take(foodSelected ? 3 : 2).join(' & ');

    final String locationText =
    areaTitle.trim().isEmpty ? 'Penang' : areaTitle.trim();

    return '$locationText $themeText Trail';
  }

  // ============================================================
  // LOAD DATABASE PLACES
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadDatabasePlaces({
    required String city,
    required String state,
  }) async {
    dynamic response;

    if (state.isNotEmpty) {
      response = await supabase
          .from('places')
          .select('''
            id,
            name,
            city,
            state,
            address,
            description,
            latitude,
            longitude,
            image_path,
            entry_fee,
            average_visit_minutes,
            rating,
            besttime_venue_id,
            place_type,
            price_tier,
            is_featured,
            popularity_score,
            planner_priority,
            is_food_destination,
            food_role,
            signature_dish,
            local_specialty,
            data_quality_score,
            external_source,
            external_place_id,
            locality,
            area_name,
            planning_zone,
            area_group,
            halal_status,
            coordinate_verified,
            locality_verified,
            data_quality_score,
            needs_review,
            routing_enabled,
            is_active
          ''')
          .eq('is_active', true)
          .eq('routing_enabled', true)
          .ilike('state', state);
    } else if (city.isNotEmpty) {
      response = await supabase
          .from('places')
          .select('''
            id,
            name,
            city,
            state,
            address,
            description,
            latitude,
            longitude,
            image_path,
            entry_fee,
            average_visit_minutes,
            rating,
            besttime_venue_id,
            place_type,
            price_tier,
            is_featured,
            popularity_score,
            planner_priority,
            is_food_destination,
            food_role,
            signature_dish,
            local_specialty,
            data_quality_score,
            external_source,
            external_place_id,
            locality,
            area_name,
            planning_zone,
            area_group,
            halal_status,
            coordinate_verified,
            locality_verified,
            data_quality_score,
            needs_review,
            routing_enabled,
            is_active
          ''')
          .eq('is_active', true)
          .eq('routing_enabled', true)
          .ilike('city', city);
    } else {
      return [];
    }

    final List<Map<String, dynamic>> places =
    List<Map<String, dynamic>>.from(
      response,
    );

    if (places.isEmpty) {
      return [];
    }

    await _attachCategories(places);

    for (final place in places) {
      place['source_type'] = 'database';
      place['external_source'] ??= 'curated';
      place['categories'] ??= <String>[];
      place['category_ids'] ??= <int>[];
    }

    return places;
  }

  // ============================================================
  // ATTACH CATEGORY IDS + NAMES
  // ============================================================

  Future<void> _attachCategories(
      List<Map<String, dynamic>> places,
      ) async {
    final List<String> placeIds = places
        .where(
          (place) => place['id'] != null,
    )
        .map(
          (place) => place['id'].toString(),
    )
        .toList();

    if (placeIds.isEmpty) {
      return;
    }

    try {
      final dynamic mappingResponse =
      await supabase
          .from('place_categories')
          .select(
        'place_id, category_id',
      )
          .inFilter(
        'place_id',
        placeIds,
      );

      final List<Map<String, dynamic>> mappings =
      List<Map<String, dynamic>>.from(
        mappingResponse,
      );

      final Set<int> categoryIds = mappings
          .map(
            (row) => _toInt(
          row['category_id'],
        ),
      )
          .where(
            (id) => id > 0,
      )
          .toSet();

      final Map<int, Map<String, dynamic>> categoryById = {};

      if (categoryIds.isNotEmpty) {
        final dynamic categoryResponse =
        await supabase
            .from('interest_categories')
            .select(
          'id, name, code, parent_category_id',
        )
            .inFilter(
          'id',
          categoryIds.toList(),
        );

        for (final dynamic raw
        in categoryResponse) {
          final Map<String, dynamic> row =
          Map<String, dynamic>.from(
            raw,
          );

          categoryById[
          _toInt(row['id'])
          ] = row;
        }
      }

      final Map<String, List<int>> idsByPlace = {};
      final Map<String, List<String>> namesByPlace = {};

      for (final mapping in mappings) {
        final String placeId =
        mapping['place_id'].toString();

        final int categoryId =
        _toInt(
          mapping['category_id'],
        );

        idsByPlace.putIfAbsent(
          placeId,
              () => [],
        );

        if (!idsByPlace[placeId]!.contains(categoryId)) {
          idsByPlace[placeId]!.add(categoryId);
        }

        final Map<String, dynamic>? category =
        categoryById[categoryId];

        if (category == null) {
          continue;
        }

        namesByPlace.putIfAbsent(
          placeId,
              () => [],
        );

        final String name =
            category['name']?.toString().trim() ?? '';

        final String code =
            category['code']?.toString().trim() ?? '';

        if (name.isNotEmpty &&
            !namesByPlace[placeId]!.contains(name)) {
          namesByPlace[placeId]!.add(name);
        }

        if (code.isNotEmpty &&
            !namesByPlace[placeId]!.contains(code)) {
          namesByPlace[placeId]!.add(code);
        }
      }

      for (final place in places) {
        final String id =
        place['id'].toString();

        place['category_ids'] =
            idsByPlace[id] ?? <int>[];

        place['categories'] =
            namesByPlace[id] ?? <String>[];
      }
    } catch (e) {
      debugPrint(
        '[Planner] category attach failed: $e',
      );

      for (final place in places) {
        place['category_ids'] ??= <int>[];
        place['categories'] ??= <String>[];
      }
    }
  }

  // ============================================================
  // OPTIONAL GEOAPIFY FALLBACK
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadApiFallbackPlaces({
    required double latitude,
    required double longitude,
    required List<String> interests,
    required int relevantDatabaseCount,
    required int requiredMinimum,
  }) async {
    if (relevantDatabaseCount >=
        requiredMinimum) {
      return [];
    }

    try {
      return await geoapifyService.searchPlaces(
        latitude:
        latitude,
        longitude:
        longitude,
        interests:
        interests,
        radiusMeters:
        20000,
        limit:
        30,
      );
    } catch (e) {
      debugPrint(
        '[Planner] Geoapify POI fallback failed: $e',
      );

      return [];
    }
  }

  // ============================================================
  // GEOGRAPHIC CLUSTERING
  // ============================================================

  List<DayCluster> _clusterPlacesByDay({
    required List<Map<String, dynamic>> places,
    required List<Map<String, dynamic>> foodCandidates,
    required List<String> selectedInterests,
    required double budgetMax,
    required int requestedDays,
    required double originLatitude,
    required double originLongitude,
    required bool allowCompatibleAreaMerge,
    required String travelStyle,
  }) {
    final List<Map<String, dynamic>> valid =
    places
        .where(
          (place) =>
          _validCoordinate(
            _toDouble(place['latitude']),
            _toDouble(place['longitude']),
          ),
    )
        .toList();

    if (valid.isEmpty || requestedDays <= 0) {
      return [];
    }

    final Map<String, List<Map<String, dynamic>>> byLocality = {};
    final Map<String, String> localityDisplay = {};

    for (final place in valid) {
      final String display = _placeLocality(place);
      final String key = _normalizeLocalityKey(display);

      if (key.isEmpty) {
        continue;
      }

      byLocality.putIfAbsent(key, () => []);
      byLocality[key]!.add(place);
      localityDisplay[key] = display;
    }

    if (byLocality.isEmpty) {
      return [];
    }

    // Food must influence AREA selection when Food is selected.
    // Before this fix, food was excluded from coreCandidates, so a
    // Heritage-heavy George Town area won almost every 1-day trip.
    final bool foodSelected = selectedInterests.any(
          (interest) => _isFoodInterest(interest),
    );

    final Map<String, List<Map<String, dynamic>>> foodByLocality = {};

    for (final food in foodCandidates) {
      final String key = _normalizeLocalityKey(
        _placeLocality(food),
      );

      if (key.isEmpty) {
        continue;
      }

      foodByLocality.putIfAbsent(key, () => []);
      foodByLocality[key]!.add(food);
    }

    double localityScore(String key) {
      final List<Map<String, dynamic>> attractionPool =
      List<Map<String, dynamic>>.from(byLocality[key] ?? const []);

      attractionPool.sort(
            (a, b) => _basePlaceScore(
          b,
          interests: selectedInterests,
          budgetMax: budgetMax,
          travelStyle: travelStyle,
        ).compareTo(
          _basePlaceScore(
            a,
            interests: selectedInterests,
            budgetMax: budgetMax,
            travelStyle: travelStyle,
          ),
        ),
      );

      // Do NOT reward an area simply because it has 40 mediocre POIs.
      // Only its best planner-usable POIs drive the score.
      final List<Map<String, dynamic>> bestAttractions =
      attractionPool.take(6).toList();

      double score = 0;

      for (int i = 0; i < bestAttractions.length; i++) {
        final double placeScore = _basePlaceScore(
          bestAttractions[i],
          interests: selectedInterests,
          budgetMax: budgetMax,
          travelStyle: travelStyle,
        );

        // Earlier top results matter more.
        score += placeScore * (1.0 - i * 0.08);
      }

      // Small saturation bonus only. This replaces the old
      // `aPlaces.length * 100`, which made George Town unbeatable.
      score += min(attractionPool.length, 8) * 4.0;

      // Reward interest BALANCE rather than raw count.
      final Set<String> normalizedInterests = selectedInterests
          .where((value) => !_isFoodInterest(value))
          .map((value) => value.trim().toLowerCase())
          .toSet();

      for (final interest in normalizedInterests) {
        final bool covered = attractionPool.any((place) {
          final List<String> categories = _toStringList(
            place['categories'],
          ).map((value) => value.trim().toLowerCase()).toList();

          return categories.contains(interest) ||
              categories.any((category) => category.contains(interest));
        });

        if (covered) {
          score += 35;
        }
      }

      if (foodSelected) {
        final List<Map<String, dynamic>> foods =
        List<Map<String, dynamic>>.from(
          foodByLocality[key] ?? const [],
        );

        foods.sort(
              (a, b) => _basePlaceScore(
            b,
            interests: const ['Food'],
            budgetMax: budgetMax,
          ).compareTo(
            _basePlaceScore(
              a,
              interests: const ['Food'],
              budgetMax: budgetMax,
            ),
          ),
        );

        for (int i = 0; i < min(3, foods.length); i++) {
          final Map<String, dynamic> food = foods[i];

          score += _basePlaceScore(
            food,
            interests: const ['Food'],
            budgetMax: budgetMax,
          ) *
              0.30;

          if (food['is_food_destination'] == true) {
            score += 18;
          }
        }

        if (foods.length >= 3) {
          score += 20;
        }
      }

      final _GeoCenter center = _centerOfPlaces(attractionPool);

      final double distance = _haversineDistanceKm(
        originLatitude,
        originLongitude,
        center.latitude,
        center.longitude,
      );

      // Distance is a tie-breaker, not a dominant factor.
      score -= distance * 1.2;

      return score;
    }

    final List<String> localityKeys = byLocality.keys.toList();

    localityKeys.sort(
          (a, b) => localityScore(b).compareTo(localityScore(a)),
    );

    for (final key in localityKeys) {
      debugPrint(
        '[Planner] AreaScore ${localityDisplay[key] ?? key} '
            '= ${localityScore(key).toStringAsFixed(1)} '
            'attractions=${byLocality[key]?.length ?? 0} '
            'food=${foodByLocality[key]?.length ?? 0}',
      );
    }

    final List<DayCluster> primaryClusters = [];
    final Map<String, List<Map<String, dynamic>>> leftovers = {};

    for (final key in localityKeys) {
      final List<Map<String, dynamic>> source =
      List<Map<String, dynamic>>.from(byLocality[key]!);

      source.sort(
            (a, b) => _basePlaceScore(
          b,
          interests: selectedInterests,
          budgetMax: budgetMax,
          travelStyle: travelStyle,
        ).compareTo(
          _basePlaceScore(
            a,
            interests: selectedInterests,
            budgetMax: budgetMax,
            travelStyle: travelStyle,
          ),
        ),
      );

      final List<Map<String, dynamic>> chosen =
      _takeCoherentLocalityChunk(
        source,
        maxCount: maxClusterAttractions,
      );

      final Set<String> chosenKeys =
      chosen.map(_placeUniqueKey).toSet();

      leftovers[key] = source
          .where(
            (place) => !chosenKeys.contains(_placeUniqueKey(place)),
      )
          .toList();

      final DayCluster cluster = DayCluster(
        places: chosen,
        locality: localityDisplay[key] ?? key,
        localityKeys: {key},
      );

      cluster.recalculateCentroid();
      primaryClusters.add(cluster);
    }

    // ==========================================================
    // SMART DAY-ZONE MERGING
    // ==========================================================
    // A single day may use two nearby areas. This is intentionally bounded:
    // George Town + Air Itam can make sense; George Town + Batu Ferringhi
    // should not be auto-combined.
    const double automaticDayZoneMergeKm = 8.5;

    if (allowCompatibleAreaMerge &&
        primaryClusters.length > requestedDays) {
      final List<DayCluster> unassigned =
      List<DayCluster>.from(primaryClusters);
      final List<DayCluster> grouped = [];

      while (unassigned.isNotEmpty && grouped.length < requestedDays) {
        final DayCluster seed = unassigned.removeAt(0);

        DayCluster? bestPartner;
        int? bestPartnerIndex;
        double bestUtility = -double.infinity;

        for (int i = 0; i < unassigned.length; i++) {
          final DayCluster candidate = unassigned[i];

          final double distanceKm = _haversineDistanceKm(
            seed.centroidLatitude,
            seed.centroidLongitude,
            candidate.centroidLatitude,
            candidate.centroidLongitude,
          );

          if (distanceKm > automaticDayZoneMergeKm) {
            continue;
          }

          double utility = -distanceKm * 6.0;

          // Prefer a nearby area that adds missing selected-interest coverage.
          for (final interest in selectedInterests) {
            final String normalized = interest.trim().toLowerCase();
            if (normalized.isEmpty || _isFoodInterest(normalized)) continue;

            final bool seedHas = seed.places.any(
                  (place) => _placeMatchesInterestName(place, interest),
            );
            final bool candidateHas = candidate.places.any(
                  (place) => _placeMatchesInterestName(place, interest),
            );

            if (!seedHas && candidateHas) {
              utility += 45;
            } else if (candidateHas) {
              utility += 10;
            }
          }

          if (foodSelected) {
            final bool candidateHasFood = foodCandidates.any((food) {
              final String foodKey =
              _normalizeLocalityKey(_placeLocality(food));
              return candidate.localityKeys.contains(foodKey);
            });
            if (candidateHasFood) utility += 20;
          }

          final String candidateKey =
          candidate.localityKeys.isNotEmpty
              ? candidate.localityKeys.first
              : _normalizeLocalityKey(candidate.locality);

          utility += localityScore(candidateKey) * 0.08;

          if (utility > bestUtility) {
            bestUtility = utility;
            bestPartner = candidate;
            bestPartnerIndex = i;
          }
        }

        if (bestPartner == null || bestPartnerIndex == null) {
          grouped.add(seed);
          continue;
        }

        unassigned.removeAt(bestPartnerIndex);

        final List<Map<String, dynamic>> merged =
        _removeDuplicatePlaces([
          ...seed.places.take(6),
          ...bestPartner.places.take(6),
        ]);

        final DayCluster combined = DayCluster(
          places: merged.take(maxClusterAttractions).toList(),
          locality: '${seed.locality} + ${bestPartner.locality}',
          localityKeys: {
            ...seed.localityKeys,
            ...bestPartner.localityKeys,
          },
        );

        combined.recalculateCentroid();

        debugPrint(
          '[Planner][ZONE] merged ${seed.locality} + '
              '${bestPartner.locality}',
        );

        grouped.add(combined);
      }

      if (grouped.length == requestedDays) {
        return grouped;
      }
    }


    final List<DayCluster> result = [];

    for (final cluster in primaryClusters) {
      if (result.length >= requestedDays) {
        break;
      }

      if (cluster.places.isNotEmpty) {
        result.add(cluster);
      }
    }

    while (result.length < requestedDays) {
      String? bestKey;
      int bestCount = 0;

      for (final entry in leftovers.entries) {
        if (entry.value.length > bestCount) {
          bestCount = entry.value.length;
          bestKey = entry.key;
        }
      }

      if (bestKey == null || bestCount == 0) {
        break;
      }

      final List<Map<String, dynamic>> source = leftovers[bestKey]!;

      final List<Map<String, dynamic>> chosen =
      _takeCoherentLocalityChunk(
        source,
        maxCount: maxClusterAttractions,
      );

      if (chosen.isEmpty) {
        leftovers[bestKey] = [];
        continue;
      }

      final Set<String> chosenKeys =
      chosen.map(_placeUniqueKey).toSet();

      leftovers[bestKey] = source
          .where(
            (place) => !chosenKeys.contains(_placeUniqueKey(place)),
      )
          .toList();

      final DayCluster cluster = DayCluster(
        places: chosen,
        locality: localityDisplay[bestKey] ?? bestKey,
        localityKeys: {bestKey},
      );

      cluster.recalculateCentroid();
      result.add(cluster);
    }

    // Keep score order. Do NOT re-sort by destination-centre distance:
    // on a 1-day trip that made the selected area choice feel ignored.
    for (int i = 0; i < result.length; i++) {
      debugPrint(
        '[Planner] DayCluster ${i + 1} '
            'locality=${result[i].locality} '
            'places=${result[i].places.map((p) => p['name']).join(' | ')}',
      );
    }

    return result;
  }

  List<Map<String, dynamic>> _takeCoherentLocalityChunk(
      List<Map<String, dynamic>> source, {
        required int maxCount,
      }) {
    if (source.isEmpty) {
      return [];
    }

    // Input is already relevance-sorted, so the first place is
    // the anchor.
    final List<Map<String, dynamic>> remaining =
    List<Map<String, dynamic>>.from(
      source,
    );

    final Map<String, dynamic> anchor =
    remaining.removeAt(
      0,
    );

    final List<Map<String, dynamic>> chosen = [
      anchor,
    ];

    while (remaining.isNotEmpty &&
        chosen.length < maxCount) {
      int? bestIndex;
      double bestCost =
          double.infinity;

      for (int i = 0;
      i < remaining.length;
      i++) {
        final Map<String, dynamic> candidate =
        remaining[i];

        bool spreadAllowed =
        true;

        double totalDistance =
        0;

        for (final existing
        in chosen) {
          final double d =
          _haversineDistanceKm(
            _toDouble(
              existing['latitude'],
            ),
            _toDouble(
              existing['longitude'],
            ),
            _toDouble(
              candidate['latitude'],
            ),
            _toDouble(
              candidate['longitude'],
            ),
          );

          if (d >
              maxLocalityDayPairwiseSpreadKm) {
            spreadAllowed =
            false;

            break;
          }

          totalDistance +=
              d;
        }

        if (!spreadAllowed) {
          continue;
        }

        final double averageDistance =
            totalDistance /
                chosen.length;

        // Geography dominates; existing relevance order is a
        // tiny tie-breaker.
        final double cost =
            averageDistance +
                i * 0.02;

        if (cost <
            bestCost) {
          bestCost =
              cost;

          bestIndex =
              i;
        }
      }

      if (bestIndex == null) {
        break;
      }

      chosen.add(
        remaining.removeAt(
          bestIndex,
        ),
      );
    }

    return chosen;
  }

  // ============================================================
  // LOCAL ATTRACTION TOP-UP
  //
  // Keep the existing planner ordering logic intact. This helper only
  // supplies more nearby candidates when the curated DB is too thin.
  // ============================================================

  Future<List<Map<String, dynamic>>> _ensureAttractionCandidatesForCluster({
    required DayCluster cluster,
    required List<Map<String, dynamic>> currentAttractions,
    required Set<String> usedPlaceKeys,
    required List<String> interests,
  }) async {
    final List<Map<String, dynamic>> result =
    List<Map<String, dynamic>>.from(currentAttractions);

    // Enough curated candidates already exist.
    const int desiredPoolSize = 10;

    if (result.length >= desiredPoolSize) {
      return result;
    }

    try {
      final List<Map<String, dynamic>> apiPlaces =
      await geoapifyService.searchPlaces(
        latitude: cluster.centroidLatitude,
        longitude: cluster.centroidLongitude,
        interests: interests,
        radiusMeters: 3200,
        limit: 24,
      );

      final Set<String> existingKeys = result
          .map(_placeUniqueKey)
          .toSet();

      for (final place in apiPlaces) {
        if (_isFoodPlace(place)) {
          continue;
        }

        if (!_validCoordinate(
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        )) {
          continue;
        }

        final double distanceKm = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );

        // Keep top-up genuinely local so the day route stays compact.
        if (distanceKm > 3.2) {
          continue;
        }

        final String key = _placeUniqueKey(place);

        if (existingKeys.contains(key) ||
            usedPlaceKeys.contains(key)) {
          continue;
        }

        // Keep only places that still match at least one selected non-food
        // interest. This avoids stuffing random nearby POIs into the day.
        final bool matchesSelectedInterest = interests
            .where((value) => !_isFoodInterest(value))
            .any(
              (interest) => _placeMatchesInterestName(place, interest),
        );

        if (!matchesSelectedInterest) {
          continue;
        }

        final Map<String, dynamic> copy =
        Map<String, dynamic>.from(place);

        copy['source_type'] ??= 'api';
        copy['external_source'] ??= 'geoapify';

        // Attach the local day-area identity so the existing zone/order
        // logic treats this fallback as part of the same compact day.
        copy['area_name'] ??= cluster.locality;
        copy['planning_zone'] ??= cluster.locality;
        copy['area_group'] ??= cluster.locality;
        copy['locality'] ??= cluster.locality;

        result.add(copy);
        existingKeys.add(key);

        if (result.length >= desiredPoolSize) {
          break;
        }
      }
    } catch (e) {
      debugPrint(
        '[Planner] local attraction top-up failed for '
            '${cluster.locality}: $e',
      );
    }

    return result;
  }

  // ============================================================
  // NEARBY FOOD
  // ============================================================

  Future<List<Map<String, dynamic>>> _ensureMealCandidatesForCluster({
    required List<Map<String, dynamic>> foodCandidates,
    required DayCluster cluster,
    required Set<String> usedPlaceKeys,
    required List<String> interests,
    required double budgetMax,
    required bool foodSelected,
  }) async {
    List<Map<String, dynamic>> result =
    _selectNearbyFoodForCluster(
      foodCandidates:
      foodCandidates,
      cluster:
      cluster,
      usedPlaceKeys:
      usedPlaceKeys,
      interests:
      interests,
      budgetMax:
      budgetMax,
    );

    // Meals are a practical requirement of a normal day, not only a
    // "Food interest" feature. When Food is selected we want more choices
    // because meals become part of the tourism experience. Otherwise two
    // good nearby meal candidates are enough.
    final int desiredMealCandidateCount = foodSelected ? 5 : 3;

    if (result.length >= desiredMealCandidateCount) {
      return result;
    }

    // If the curated DB does not contain enough meal choices for
    // this day area, ask Geoapify only for food around this
    // locality. This is a targeted fallback, not a global search.
    try {
      final List<Map<String, dynamic>> apiFood =
      await geoapifyService.searchPlaces(
        latitude:
        cluster.centroidLatitude,
        longitude:
        cluster.centroidLongitude,
        interests:
        const [
          'Food',
        ],
        radiusMeters:
        cluster.localityKeys.length > 1 ? 3800 : 2800,
        limit:
        20,
      );

      final List<Map<String, dynamic>> sameAreaApiFood = apiFood
          .where(_isFoodPlace)
          .where((place) {
        final double distanceKm = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );
        return distanceKm <= 3.0;
      })
          .map((place) {
        final Map<String, dynamic> copy =
        Map<String, dynamic>.from(place);
        // Geoapify fallback does not know our DB area_group.
        // Because this is a tightly bounded search around this
        // day's centroid, attach it to this day area only.
        copy['area_name'] = cluster.locality;
        copy['planning_zone'] = cluster.locality;
        copy['area_group'] = cluster.locality;
        copy['locality'] = cluster.locality;
        return copy;
      })
          .toList();

      result =
          _removeDuplicatePlaces([
            ...result,
            ...sameAreaApiFood,
          ]);

      result.sort(
            (a, b) {
          final double da =
          _haversineDistanceKm(
            cluster.centroidLatitude,
            cluster.centroidLongitude,
            _toDouble(
              a['latitude'],
            ),
            _toDouble(
              a['longitude'],
            ),
          );

          final double db =
          _haversineDistanceKm(
            cluster.centroidLatitude,
            cluster.centroidLongitude,
            _toDouble(
              b['latitude'],
            ),
            _toDouble(
              b['longitude'],
            ),
          );

          return da.compareTo(
            db,
          );
        },
      );
    } catch (e) {
      debugPrint(
        '[Planner] meal POI fallback failed: $e',
      );
    }

    // V3.2 safety net:
    // If Food was explicitly selected, do not let a strict locality label
    // eliminate all curated food from the day. Expand to the nearest curated
    // food places around the cluster centroid. This still comes from the
    // places table and remains geographically bounded.
    if (foodSelected && result.length < desiredMealCandidateCount) {
      final Set<String> existingKeys = result
          .map(_placeUniqueKey)
          .toSet();

      final List<Map<String, dynamic>> expandedCurated =
      foodCandidates
          .where((place) => !usedPlaceKeys.contains(_placeUniqueKey(place)))
          .where((place) => _validCoordinate(
        _toDouble(place['latitude']),
        _toDouble(place['longitude']),
      ))
          .where((place) {
        final double km = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );
        return km <= expandedFoodRadiusKm;
      })
          .where((place) => !existingKeys.contains(_placeUniqueKey(place)))
          .toList();

      expandedCurated.sort((a, b) {
        final double da = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(a['latitude']),
          _toDouble(a['longitude']),
        );
        final double db = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(b['latitude']),
          _toDouble(b['longitude']),
        );
        return da.compareTo(db);
      });

      result = _removeDuplicatePlaces([
        ...result,
        ...expandedCurated,
      ]);
    }

    return result
        .take(
      maxFoodPerDayPool,
    )
        .toList();
  }

  List<Map<String, dynamic>> _selectNearbyFoodForCluster({
    required List<Map<String, dynamic>> foodCandidates,
    required DayCluster cluster,
    required Set<String> usedPlaceKeys,
    required List<String> interests,
    required double budgetMax,
  }) {
    final Set<String> localityKeys =
    cluster.localityKeys.isNotEmpty
        ? cluster.localityKeys
        : {
      _normalizeLocalityKey(
        cluster.locality,
      ),
    };

    final List<Map<String, dynamic>> result =
    foodCandidates.where((food) {
      if (usedPlaceKeys.contains(_placeUniqueKey(food))) {
        return false;
      }

      if (!_validCoordinate(
        _toDouble(food['latitude']),
        _toDouble(food['longitude']),
      )) {
        return false;
      }

      final String foodKey =
      _normalizeLocalityKey(_placeLocality(food));

      // First choice: food directly inside one of this day's areas.
      if (localityKeys.contains(foodKey)) {
        return true;
      }

      // Second choice: still from Supabase places table, but nearby enough
      // to be sensible for a merged urban day zone.
      final double km = _haversineDistanceKm(
        cluster.centroidLatitude,
        cluster.centroidLongitude,
        _toDouble(food['latitude']),
        _toDouble(food['longitude']),
      );

      return km <= expandedFoodRadiusKm;
    }).toList();

    result.sort(
          (a, b) {
        final bool aSame = localityKeys.contains(
          _normalizeLocalityKey(
            _placeLocality(a),
          ),
        );

        final bool bSame = localityKeys.contains(
          _normalizeLocalityKey(
            _placeLocality(b),
          ),
        );

        if (aSame != bSame) {
          return aSame ? -1 : 1;
        }

        final double scoreA =
        _basePlaceScore(
          a,
          interests:
          interests,
          budgetMax:
          budgetMax,
        );

        final double scoreB =
        _basePlaceScore(
          b,
          interests:
          interests,
          budgetMax:
          budgetMax,
        );

        final double distA =
        _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(
            a['latitude'],
          ),
          _toDouble(
            a['longitude'],
          ),
        );

        final double distB =
        _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(
            b['latitude'],
          ),
          _toDouble(
            b['longitude'],
          ),
        );

        return (scoreB - distB * 3)
            .compareTo(
          scoreA - distA * 3,
        );
      },
    );

    return result
        .take(
      maxFoodPerDayPool,
    )
        .toList();
  }

  // ============================================================
  // BUILD ONE CLUSTER DAY
  // ============================================================

  Future<List<Map<String, dynamic>>> _buildClusterDay({
    required DayCluster cluster,
    required List<Map<String, dynamic>> nearbyFood,
    required Map<String, List<Map<String, dynamic>>> openingHours,
    required List<String> interests,
    required double budgetMax,
    required Set<String> usedPlaceKeys,
    required DateTime tripDate,
    required double startingLatitude,
    required double startingLongitude,
    required bool foodSelected,
    required String travelStyle,
    required bool preferLowCost,
    required String transportPreference,
  }) async {
    final List<Map<String, dynamic>> curatedAttractions =
    cluster.places
        .where(
          (p) =>
      !usedPlaceKeys.contains(
        _placeUniqueKey(
          p,
        ),
      ),
    )
        .take(
      maxAttractionsPerDayPool,
    )
        .toList();

    final List<Map<String, dynamic>> attractions =
    (await _ensureAttractionCandidatesForCluster(
      cluster: cluster,
      currentAttractions: curatedAttractions,
      usedPlaceKeys: usedPlaceKeys,
      interests: interests,
    ))
        .take(maxAttractionsPerDayPool)
        .toList();

    final List<Map<String, dynamic>> food =
    nearbyFood
        .where(
          (p) =>
      !usedPlaceKeys.contains(
        _placeUniqueKey(
          p,
        ),
      ),
    )
        .take(
      maxFoodPerDayPool,
    )
        .toList();

    final List<Map<String, dynamic>> dayPool =
    _removeDuplicatePlaces([
      ...attractions,
      ...food,
    ]);

    if (dayPool.isEmpty) {
      return [];
    }

    // ==========================================================
    // ROUTE MATRIX FOR FAST SCHEDULING
    //
    // Only real places are used. No centroid routing point.
    // ==========================================================

    final RouteMatrixResult matrix =
    await _loadRouteMatrixWithFallback(
      places:
      dayPool,
    );

    final Map<String, int> matrixIndexByKey = {};

    for (int i = 0;
    i < dayPool.length;
    i++) {
      matrixIndexByKey[
      _placeUniqueKey(
        dayPool[i],
      )
      ] = i;
    }

    final List<Map<String, dynamic>> stops = [];
    final Set<String> usedToday = {};

    // V3 interest coverage:
    // With one non-food interest we deliberately allow a focused day
    // (e.g. pure Heritage). With multiple interests, underrepresented
    // interests receive a bonus so one category does not dominate by
    // accident.
    final List<String> attractionInterests = interests
        .where((value) => !_isFoodInterest(value))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    final Map<String, int> interestUseCount = {
      for (final value in attractionInterests)
        value.toLowerCase(): 0,
    };

    int? currentMatrixIndex;

    String zoneKeyFor(
        Map<String, dynamic> place,
        ) {
      // IMPORTANT:
      // DayCluster.localityKeys are INTERNAL planning-zone keys.
      // Therefore active-zone scheduling must compare against planning_zone
      // (_placeLocality), NOT the user-facing area_name.
      //
      // Example:
      //   area_name     = George Town
      //   planning_zone = George Town Heritage Core
      //
      // Comparing "george town" against "george town heritage core"
      // makes every place fail isInActiveZone() and produces 0 stops.
      final String planningZone =
      _placeLocality(place);

      if (planningZone.isNotEmpty) {
        return _normalizeLocalityKey(planningZone);
      }

      // Legacy fallback only.
      return _normalizeLocalityKey(_placeAreaName(place));
    }

    final List<String> zoneOrder =
    cluster.localityKeys
        .map(_normalizeLocalityKey)
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();

    zoneOrder.sort((a, b) {
      double da = double.infinity;
      double db = double.infinity;

      for (final place in dayPool) {
        final String key = zoneKeyFor(place);

        final double km = _haversineDistanceKm(
          startingLatitude,
          startingLongitude,
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );

        if (key == a && km < da) da = km;
        if (key == b && km < db) db = km;
      }

      return da.compareTo(db);
    });

    debugPrint(
      '[Planner][ZONE-KEYS] cluster=${cluster.localityKeys.join(',')} '
          'activeOrder=${zoneOrder.join(',')} '
          'sample=${dayPool.take(8).map((p) => "${p['name']}=>${zoneKeyFor(p)}").join(" | ")}',
    );

    int activeZoneIndex = 0;

    String? activeZoneKey() {
      if (zoneOrder.isEmpty ||
          activeZoneIndex < 0 ||
          activeZoneIndex >= zoneOrder.length) {
        return null;
      }

      return zoneOrder[activeZoneIndex];
    }

    bool isInActiveZone(
        Map<String, dynamic> place,
        ) {
      final String? active = activeZoneKey();

      if (active == null) {
        return true;
      }

      return zoneKeyFor(place) == active;
    }

    bool switchToNextZone() {
      if (activeZoneIndex + 1 >= zoneOrder.length) {
        return false;
      }

      activeZoneIndex++;

      debugPrint(
        '[Planner][ZONE] move forward to ${zoneOrder[activeZoneIndex]}',
      );

      return true;
    }

    int currentMinutes =
    foodSelected
        ? foodDayStartMinutes
        : standardDayStartMinutes;

    final int maxAttractionsForStyle =
    _travelStyleAttractionCap(travelStyle);

    final int styleBufferMinutes =
    _travelStyleMinimumBufferMinutes(travelStyle);

    int attractionCountToday = 0;

    double currentDayCost = 0;

    // ==========================================================
    // LOCAL HELPERS
    // ==========================================================

    int travelMinutesTo(
        int matrixIndex,
        ) {
      if (currentMatrixIndex == null) {
        return 0;
      }

      return matrix.timeBetween(
        currentMatrixIndex!,
        matrixIndex,
      );
    }

    double distanceKmTo(
        int matrixIndex,
        ) {
      if (currentMatrixIndex == null) {
        return 0;
      }

      return matrix.distanceBetween(
        currentMatrixIndex!,
        matrixIndex,
      );
    }

    bool routeReachable(
        int matrixIndex,
        ) {
      if (currentMatrixIndex == null) {
        return true;
      }

      return travelMinutesTo(
        matrixIndex,
      ) <
          RouteMatrixResult.unreachableMinutes &&
          distanceKmTo(
            matrixIndex,
          ) <
              RouteMatrixResult.unreachableDistanceKm;
    }

    void commitChoice(
        _ScheduledChoice choice, {
          required String itemType,
          required int visitDuration,
        }) {
      final Map<String, dynamic> stop =
      Map<String, dynamic>.from(
        choice.place,
      );

      stop['distance_km'] =
          choice.distanceKm;

      stop['travel_minutes'] =
          choice.travelMinutes;

      stop['route_geometry'] =
      null;

      stop['routing_source'] =
      currentMatrixIndex == null
          ? 'start'
          : 'geoapify_matrix';

      stop['transport_mode'] =
      currentMatrixIndex == null
          ? 'start'
          : 'drive';

      stop['arrival_time'] =
          _formatMinutes(
            choice.arrivalMinutes,
          );

      stop['start_time'] =
          _formatMinutes(
            choice.startMinutes,
          );

      stop['end_time'] =
          _formatMinutes(
            choice.endMinutes,
          );

      stop['visit_duration_minutes'] =
          visitDuration;

      stop['item_type'] =
          itemType;

      stop['predicted_crowd_score'] =
      null;

      stop['predicted_crowd_level'] =
      null;

      stops.add(
        stop,
      );

      if (itemType == 'attraction') {
        attractionCountToday++;
      }

      if (itemType == 'attraction' && attractionInterests.length > 1) {
        for (final interest in attractionInterests) {
          if (_placeMatchesInterestName(choice.place, interest)) {
            final String key = interest.toLowerCase();
            interestUseCount[key] = (interestUseCount[key] ?? 0) + 1;
          }
        }
      }

      final String key =
      _placeUniqueKey(
        choice.place,
      );

      usedToday.add(
        key,
      );

      usedPlaceKeys.add(
        key,
      );

      if (choice.place['entry_fee'] !=
          null) {
        currentDayCost +=
            _toDouble(
              choice.place['entry_fee'],
            );
      }

      currentMinutes =
          choice.endMinutes +
              (itemType == 'attraction' ? styleBufferMinutes : 0);

      currentMatrixIndex =
          choice.matrixIndex;
    }

    _ScheduledChoice? chooseAttraction({
      required int latestEndMinutes,
    }) {
      if (attractionCountToday >= maxAttractionsForStyle) {
        return null;
      }

      _ScheduledChoice? best;
      double bestScore =
      -double.infinity;

      for (final place
      in attractions) {
        if (!isInActiveZone(place)) {
          continue;
        }
        final String key =
        _placeUniqueKey(
          place,
        );

        if (usedToday.contains(
          key,
        ) ||
            usedPlaceKeys.contains(
              key,
            )) {
          continue;
        }

        final int? matrixIndex =
        matrixIndexByKey[
        key
        ];

        if (matrixIndex == null ||
            !routeReachable(
              matrixIndex,
            )) {
          continue;
        }

        final int travelMinutes =
        travelMinutesTo(
          matrixIndex,
        );

        final double distanceKm =
        distanceKmTo(
          matrixIndex,
        );

        final int arrivalMinutes =
            currentMinutes +
                travelMinutes;

        final int visitMinutes =
        _travelStyleAdjustedVisitDuration(
          place,
          _visitDuration(place),
          travelStyle,
        );

        final OpeningCheckResult openingCheck =
        _checkOpeningHours(
          place:
          place,
          date:
          tripDate,
          arrivalMinutes:
          arrivalMinutes,
          visitMinutes:
          visitMinutes,
          openingHours:
          openingHours,
          maxWaitingMinutes:
          stops.isEmpty
              ? 180
              : 45,
        );

        if (!openingCheck.allowed) {
          continue;
        }

        final int startMinutes =
            openingCheck.adjustedStartMinutes ??
                arrivalMinutes;

        final int endMinutes =
            startMinutes +
                visitMinutes;

        // Dynamic stop count:
        // if the next attraction no longer fits before the next
        // meal/day boundary, simply stop this phase.
        if (endMinutes >
            latestEndMinutes) {
          continue;
        }

        final dynamic rawFee =
        place['entry_fee'];

        final double fee =
        rawFee == null
            ? 0
            : _toDouble(
          rawFee,
        );

        if (rawFee != null &&
            currentDayCost + fee >
                budgetMax) {
          continue;
        }

        double score =
        _basePlaceScore(
          place,
          interests:
          interests,
          budgetMax:
          budgetMax,
          travelStyle:
          travelStyle,
        );

        // V3: diversity is conditional, not forced.
        // - One selected interest: no diversity penalty, so a Heritage-only
        //   user can receive a deeply Heritage-focused itinerary.
        // - Multiple interests: reward first/second coverage and gradually
        //   reduce the value of repeatedly choosing the same interest.
        if (attractionInterests.length > 1) {
          int matchedInterestCount = 0;

          for (final interest in attractionInterests) {
            if (!_placeMatchesInterestName(place, interest)) {
              continue;
            }

            matchedInterestCount++;
            final int alreadyUsed =
                interestUseCount[interest.toLowerCase()] ?? 0;

            if (alreadyUsed == 0) {
              score += 34;
            } else if (alreadyUsed == 1) {
              score += 14;
            } else {
              score -= (alreadyUsed - 1) * 9;
            }
          }

          // A place matching none of the selected day interests should not
          // beat a relevant place merely because it is popular.
          if (matchedInterestCount == 0) {
            score -= 28;
          }
        }

        score -=
            travelMinutes *
                0.9;

        score -=
            distanceKm *
                1.3;

        score -=
            openingCheck.waitingMinutes *
                0.5;

        if (openingCheck.openingHoursKnown) {
          score +=
          8;
        }

        // Strong same-locality bonus.
        if (cluster.containsLocality(
          _placeLocality(place),
        )) {
          score +=
          35;
        }

        if (score >
            bestScore) {
          bestScore =
              score;

          best =
              _ScheduledChoice(
                place:
                place,
                matrixIndex:
                matrixIndex,
                travelMinutes:
                travelMinutes,
                distanceKm:
                distanceKm,
                arrivalMinutes:
                arrivalMinutes,
                startMinutes:
                startMinutes,
                endMinutes:
                endMinutes,
              );
        }
      }

      return best;
    }

    _ScheduledChoice? chooseMeal({
      required String mealType,
      required int windowStart,
      required int preferredStart,
      required int windowEnd,
      required int durationMinutes,
    }) {
      _ScheduledChoice? best;
      double bestScore =
      -double.infinity;

      for (final place
      in food) {
        if (!isInActiveZone(place)) {
          continue;
        }
        final String key =
        _placeUniqueKey(
          place,
        );

        if (usedToday.contains(
          key,
        ) ||
            usedPlaceKeys.contains(
              key,
            )) {
          continue;
        }

        final int? matrixIndex =
        matrixIndexByKey[
        key
        ];

        if (matrixIndex == null) {
          continue;
        }

        int travelMinutes;
        double distanceKm;

        if (routeReachable(matrixIndex)) {
          travelMinutes = travelMinutesTo(matrixIndex);
          distanceKm = distanceKmTo(matrixIndex);
        } else {
          // V3.2: a transient matrix failure must not delete breakfast/lunch/
          // dinner from an itinerary. Use a conservative straight-line
          // scheduling estimate only for feasibility; final transport is
          // still resolved by the Transportation module.
          final Map<String, dynamic>? currentPlace =
          currentMatrixIndex == null
              ? null
              : dayPool[currentMatrixIndex!];

          final double fromLat = currentPlace == null
              ? cluster.centroidLatitude
              : _toDouble(currentPlace['latitude']);

          final double fromLng = currentPlace == null
              ? cluster.centroidLongitude
              : _toDouble(currentPlace['longitude']);

          distanceKm = _haversineDistanceKm(
            fromLat,
            fromLng,
            _toDouble(place['latitude']),
            _toDouble(place['longitude']),
          );

          // Conservative urban scheduling estimate, with a floor so even a
          // very short transfer still gets realistic transition time.
          travelMinutes = max(
            8,
            (distanceKm / 18.0 * 60).ceil(),
          );
        }

        final int arrivalMinutes =
            currentMinutes +
                travelMinutes;

        int desiredArrival =
        max(
          arrivalMinutes,
          windowStart,
        );

        final OpeningCheckResult openingCheck =
        _checkOpeningHours(
          place:
          place,
          date:
          tripDate,
          arrivalMinutes:
          desiredArrival,
          visitMinutes:
          durationMinutes,
          openingHours:
          openingHours,
          maxWaitingMinutes:
          120,
        );

        if (!openingCheck.allowed) {
          continue;
        }

        int startMinutes =
            openingCheck.adjustedStartMinutes ??
                desiredArrival;

        // Do not force a meal too early when the day is ahead of
        // schedule. Prefer the centre of the meal window.
        if (startMinutes <
            preferredStart &&
            currentMinutes <
                preferredStart) {
          startMinutes =
              max(
                startMinutes,
                min(
                  preferredStart,
                  windowEnd -
                      durationMinutes,
                ),
              );
        }

        final int endMinutes =
            startMinutes +
                durationMinutes;

        if (startMinutes <
            windowStart ||
            endMinutes >
                windowEnd ||
            endMinutes >
                dayEndMinutes) {
          continue;
        }

        final List<String> mealScoringInterests = {
          ...interests,
          'Food',
        }.toList();

        double score =
        _basePlaceScore(
          place,
          interests:
          mealScoringInterests,
          budgetMax:
          budgetMax,
          travelStyle:
          travelStyle,
        );

        if (place['is_food_destination'] == true) {
          score += 30;
        }

        score +=
            _mealPreferenceScore(
              place,
              mealType,
            );

        score -=
            travelMinutes *
                1.0;

        score -=
            distanceKm *
                2.0;

        score -=
            (startMinutes -
                preferredStart)
                .abs() *
                0.12;

        if (cluster.containsLocality(
          _placeLocality(place),
        )) {
          score +=
          50;
        }

        if (score >
            bestScore) {
          bestScore =
              score;

          best =
              _ScheduledChoice(
                place:
                place,
                matrixIndex:
                matrixIndex,
                travelMinutes:
                travelMinutes,
                distanceKm:
                distanceKm,
                arrivalMinutes:
                arrivalMinutes,
                startMinutes:
                startMinutes,
                endMinutes:
                endMinutes,
              );
        }
      }

      return best;
    }

    _ScheduledChoice? chooseMealFallback({
      required String mealType,
      required int windowStart,
      required int preferredStart,
      required int windowEnd,
      required int durationMinutes,
    }) {
      _ScheduledChoice? best;
      double bestScore = -double.infinity;

      for (final place in food) {
        if (!isInActiveZone(place)) {
          continue;
        }
        final String key = _placeUniqueKey(place);

        if (usedToday.contains(key) || usedPlaceKeys.contains(key)) {
          continue;
        }

        final int? matrixIndex = matrixIndexByKey[key];
        if (matrixIndex == null) continue;

        final double distanceKm = _haversineDistanceKm(
          cluster.centroidLatitude,
          cluster.centroidLongitude,
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );

        if (distanceKm > expandedFoodRadiusKm + 2.0) {
          continue;
        }

        final OpeningCheckResult openingCheck = _checkOpeningHours(
          place: place,
          date: tripDate,
          arrivalMinutes: preferredStart,
          visitMinutes: durationMinutes,
          openingHours: openingHours,
          maxWaitingMinutes: 120,
        );

        if (!openingCheck.allowed) continue;

        final int startMinutes =
            openingCheck.adjustedStartMinutes ?? preferredStart;
        final int endMinutes = startMinutes + durationMinutes;

        if (startMinutes < windowStart ||
            endMinutes > windowEnd ||
            endMinutes > dayEndMinutes) {
          continue;
        }

        double score = _basePlaceScore(
          place,
          interests: const ['Food'],
          budgetMax: budgetMax,
          travelStyle: travelStyle,
        );

        if (place['is_food_destination'] == true) {
          score += 45;
        }

        score += _mealPreferenceScore(place, mealType);
        score -= distanceKm * 3.0;

        if (score > bestScore) {
          bestScore = score;
          best = _ScheduledChoice(
            place: place,
            matrixIndex: matrixIndex,
            travelMinutes: 10,
            distanceKm: distanceKm,
            arrivalMinutes: startMinutes,
            startMinutes: startMinutes,
            endMinutes: endMinutes,
          );
        }
      }

      return best;
    }

    void fillAttractionsUntil(
        int latestEndMinutes, {
          int? maxAdds,
        }) {
      int safety = 0;
      int added = 0;

      while (currentMinutes <
          latestEndMinutes &&
          safety < 20 &&
          (maxAdds == null || added < maxAdds)) {
        safety++;

        final _ScheduledChoice? choice =
        chooseAttraction(
          latestEndMinutes:
          latestEndMinutes,
        );

        if (choice == null) {
          break;
        }

        commitChoice(
          choice,
          itemType:
          'attraction',
          visitDuration:
          _travelStyleAdjustedVisitDuration(
            choice.place,
            _visitDuration(choice.place),
            travelStyle,
          ),
        );

        added++;
      }
    }

    void addMeal({
      required String mealType,
      required int windowStart,
      required int preferredStart,
      required int windowEnd,
      required int durationMinutes,
    }) {
      _ScheduledChoice? meal =
      chooseMeal(
        mealType:
        mealType,
        windowStart:
        windowStart,
        preferredStart:
        preferredStart,
        windowEnd:
        windowEnd,
        durationMinutes:
        durationMinutes,
      );

      meal ??= chooseMealFallback(
        mealType: mealType,
        windowStart: windowStart,
        preferredStart: preferredStart,
        windowEnd: windowEnd,
        durationMinutes: durationMinutes,
      );

      if (meal == null && switchToNextZone()) {
        meal = chooseMeal(
          mealType: mealType,
          windowStart: windowStart,
          preferredStart: preferredStart,
          windowEnd: windowEnd,
          durationMinutes: durationMinutes,
        );

        meal ??= chooseMealFallback(
          mealType: mealType,
          windowStart: windowStart,
          preferredStart: preferredStart,
          windowEnd: windowEnd,
          durationMinutes: durationMinutes,
        );
      }

      if (meal == null) {
        debugPrint(
          '[Planner][FOOD] No feasible $mealType found '
              'for ${cluster.locality} on ${_dateOnlyString(tripDate)}. '
              'foodPool=${food.length} '
              'foodNames=${food.take(8).map((p) => p['name']).join(' | ')}',
        );

        return;
      }

      commitChoice(
        meal,
        itemType:
        mealType,
        visitDuration:
        durationMinutes,
      );
    }

    // ==========================================================
    // V3 DAY SKELETON
    //
    // Food interest affects WHICH meal destination we prefer, not WHETHER
    // the traveller eats. Lunch and dinner remain practical anchors for
    // every normal full-day itinerary. Breakfast is added when Food is
    // selected because it is then part of the experience.
    //
    // The route optimizer never moves attractions across these meal
    // boundaries during initial planning.
    // ==========================================================

    if (foodSelected) {
      addMeal(
        mealType:
        'breakfast',
        windowStart:
        breakfastWindowStartMinutes,
        preferredStart:
        breakfastPreferredMinutes,
        windowEnd:
        breakfastWindowEndMinutes,
        durationMinutes:
        breakfastDurationMinutes,
      );
    }

    // Morning content. The count is still time/pace driven; maxAdds is only
    // a guard against ridiculous attraction stacking before lunch.
    fillAttractionsUntil(
      lunchPreferredMinutes - 15,
    );

    addMeal(
      mealType:
      'lunch',
      windowStart:
      lunchWindowStartMinutes,
      preferredStart:
      lunchPreferredMinutes,
      windowEnd:
      lunchWindowEndMinutes,
      durationMinutes:
      lunchDurationMinutes,
    );

    if (zoneOrder.length > 1 &&
        activeZoneIndex == 0) {
      switchToNextZone();
    }

    // Afternoon content.
    fillAttractionsUntil(
      dinnerPreferredMinutes - 15,
    );

    addMeal(
      mealType:
      'dinner',
      windowStart:
      dinnerWindowStartMinutes,
      preferredStart:
      dinnerPreferredMinutes,
      windowEnd:
      dinnerWindowEndMinutes,
      durationMinutes:
      dinnerDurationMinutes,
    );

    // Optional evening stop only if it genuinely fits.
    fillAttractionsUntil(
      dayEndMinutes,
    );

    if (stops.isEmpty) {
      return [];
    }

    if (foodSelected) {
      final Set<String> mealTypes = stops
          .map((stop) => stop['item_type']?.toString().toLowerCase() ?? '')
          .where((type) =>
      type == 'breakfast' ||
          type == 'lunch' ||
          type == 'dinner')
          .toSet();

      if (mealTypes.length < 3) {
        debugPrint(
          '[Planner][FOOD-HARD] Food was selected but only '
              '${mealTypes.length}/3 meals were scheduled. '
              'mealTypes=$mealTypes',
        );
      }
    }

    // ==========================================================
    // FINAL REAL ROUTES + TRANSPORT MODE
    //
    // Route ordering was planned quickly using the matrix.
    // Only the final selected legs now call routing APIs.
    // ==========================================================

    await _finalizeRoutesAndTransport(
      stops:
      stops,
      travelStyle:
      travelStyle,
      preferLowCost:
      preferLowCost,
      transportPreference:
      transportPreference,
    );

    // ==========================================================
    // CROWD ENRICHMENT ONLY FOR FINAL SELECTED STOPS
    // ==========================================================

    await Future.wait(
      stops.map(
            (stop) async {
          final String venueId =
              stop['besttime_venue_id']
                  ?.toString()
                  .trim() ??
                  '';

          if (venueId.isEmpty) {
            return;
          }

          final int startMinutes =
              _appTimeToMinutes(
                stop['start_time'],
              ) ??
                  standardDayStartMinutes;

          try {
            final CrowdResult? crowd =
            await crowdService.getCrowdForecast(
              venueId:
              venueId,
              dateTime:
              DateTime(
                tripDate.year,
                tripDate.month,
                tripDate.day,
                startMinutes ~/ 60,
                startMinutes % 60,
              ),
            );

            stop['predicted_crowd_score'] =
                crowd?.crowdScore;

            stop['predicted_crowd_level'] =
                crowd?.crowdLevel;
          } catch (e) {
            debugPrint(
              '[Planner] crowd enrichment failed for '
                  '${stop['name']}: $e',
            );
          }
        },
      ),
    );

    return stops;
  }

  // ============================================================
  // FINAL ROUTING / TRANSPORT
  // ============================================================

  Future<void> _finalizeRoutesAndTransport({
    required List<Map<String, dynamic>> stops,
    required String travelStyle,
    required bool preferLowCost,
    required String transportPreference,
  }) async {
    if (stops.isEmpty) {
      return;
    }

    stops.first['distance_km'] =
    0.0;

    stops.first['travel_minutes'] =
    0;

    stops.first['route_geometry'] =
    null;

    stops.first['routing_source'] =
    'start';

    stops.first['transport_mode'] =
    'start';

    for (int index = 1;
    index < stops.length;
    index++) {
      final Map<String, dynamic> from =
      stops[index - 1];

      final Map<String, dynamic> to =
      stops[index];

      final double fromLat =
      _toDouble(
        from['latitude'],
      );

      final double fromLng =
      _toDouble(
        from['longitude'],
      );

      final double toLat =
      _toDouble(
        to['latitude'],
      );

      final double toLng =
      _toDouble(
        to['longitude'],
      );

      final double straightDistance =
      _haversineDistanceKm(
        fromLat,
        fromLng,
        toLat,
        toLng,
      );

      final String preferredMode =
      _recommendedTransportMode(
        distanceKm:
        straightDistance,
        travelStyle:
        travelStyle,
        preferLowCost:
        preferLowCost,
        transportPreference:
        transportPreference,
      );

      RouteResult? route;

      try {
        route =
        await geoapifyService.getRoute(
          fromLatitude:
          fromLat,
          fromLongitude:
          fromLng,
          toLatitude:
          toLat,
          toLongitude:
          toLng,
          mode:
          preferredMode,
        );
      } catch (_) {
        if (preferredMode !=
            'drive') {
          try {
            route =
            await geoapifyService.getRoute(
              fromLatitude:
              fromLat,
              fromLongitude:
              fromLng,
              toLatitude:
              toLat,
              toLongitude:
              toLng,
              mode:
              'drive',
            );
          } catch (_) {
            route =
            null;
          }
        }
      }

      if (route != null) {
        to['distance_km'] =
            route.distanceKm;

        to['travel_minutes'] =
            route.travelMinutes;

        to['route_geometry'] =
            route.geometry;

        to['routing_source'] =
            route.routingSource;

        to['transport_mode'] =
            route.mode;

        // Lightweight Geoapify routing does not own Rapid Penang fares.
        // Walking is safely RM0. Public-transport fare stays pending until
        // AITransportBridgeService receives a real recommendation from the
        // Transportation module.
        final String normalizedMode = route.mode.toString().toLowerCase();
        if (normalizedMode == 'walk' || normalizedMode == 'walking') {
          to['estimated_transport_cost'] = 0.0;
          to['transport_cost_status'] = 'known';
        } else if (normalizedMode == 'transit' ||
            normalizedMode == 'public_transport' ||
            normalizedMode == 'bus' ||
            normalizedMode == 'ferry') {
          to['estimated_transport_cost'] = null;
          to['transport_cost_status'] = 'pending_transportation_module';
        } else {
          to['estimated_transport_cost'] = null;
          to['transport_cost_status'] = 'not_provided';
        }
      } else {
        to['distance_km'] =
            straightDistance;

        to['travel_minutes'] =
            _fallbackTravelMinutes(
              straightDistance,
            );

        to['route_geometry'] =
        null;

        to['routing_source'] =
        'fallback';

        to['transport_mode'] =
            preferredMode;

        if (preferredMode == 'walk' || preferredMode == 'walking') {
          to['estimated_transport_cost'] = 0.0;
          to['transport_cost_status'] = 'known';
        } else if (preferredMode == 'transit' ||
            preferredMode == 'public_transport' ||
            preferredMode == 'bus' ||
            preferredMode == 'ferry') {
          to['estimated_transport_cost'] = null;
          to['transport_cost_status'] = 'pending_transportation_module';
        } else {
          to['estimated_transport_cost'] = null;
          to['transport_cost_status'] = 'not_provided';
        }
      }
    }
  }

  String _recommendedTransportMode({
    required double distanceKm,
    required String travelStyle,
    required bool preferLowCost,
    required String transportPreference,
  }) {
    final String preference =
    transportPreference
        .trim()
        .toLowerCase();

    if (distanceKm <= 0.9) {
      return 'walk';
    }

    if (preference == 'prefer walking') {
      return distanceKm <= 3.0 ? 'walk' : 'transit';
    }

    if (preference == 'prefer public transport') {
      return 'transit';
    }

    if (preference == 'prefer driving') {
      return 'drive';
    }

    if (preference == 'lowest cost') {
      return distanceKm <= 1.8 ? 'walk' : 'transit';
    }

    if (distanceKm <=
        1.2) {
      return 'walk';
    }

    if (preferLowCost &&
        distanceKm >=
            2.0) {
      return 'transit';
    }

    if (distanceKm >=
        4.0) {
      return 'transit';
    }

    if (distanceKm <=
        1.8) {
      return 'walk';
    }

    return 'drive';
  }

  double _mealPreferenceScore(
      Map<String, dynamic> place,
      String mealType,
      ) {
    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''}'
        .toLowerCase();

    switch (mealType) {
      case 'breakfast':
        if (_matchesAny(
          searchable,
          [
            'cafe',
            'café',
            'restaurant',
            'hawker',
          ],
        )) {
          return 20;
        }

        return 0;

      case 'lunch':
        if (_matchesAny(
          searchable,
          [
            'hawker',
            'restaurant',
            'food court',
            'food_court',
          ],
        )) {
          return 20;
        }

        return 0;

      case 'dinner':
        if (_matchesAny(
          searchable,
          [
            'night market',
            'restaurant',
            'hawker',
            'street food',
            'kopitiam',
            'dessert',
            'bakery',
            'breakfast',
            'brunch',
            'seafood',
            'local specialty',
            'ice cream',
            'drinks',
            'tea',
          ],
        )) {
          return 25;
        }

        return 0;

      default:
        return 0;
    }
  }

  // ============================================================
  // ROUTE MATRIX WITH SAFE FALLBACK
  // ============================================================

  Future<RouteMatrixResult> _loadRouteMatrixWithFallback({
    required List<Map<String, dynamic>> places,
  }) async {
    try {
      final RouteMatrixResult matrix =
      await geoapifyService.getRouteMatrix(
        places: places,
        mode: 'drive',
      );

      debugPrint(
        '[Planner] route matrix loaded for '
            '${places.length} points',
      );

      return matrix;
    } catch (e) {
      debugPrint(
        '[Planner] route matrix failed, fallback used: $e',
      );

      return _buildFallbackMatrix(
        places,
      );
    }
  }

  RouteMatrixResult _buildFallbackMatrix(
      List<Map<String, dynamic>> places,
      ) {
    final List<List<int>> times = [];
    final List<List<double>> distances = [];

    for (int from = 0;
    from < places.length;
    from++) {
      final List<int> timeRow = [];
      final List<double> distanceRow = [];

      for (int to = 0;
      to < places.length;
      to++) {
        if (from == to) {
          timeRow.add(0);
          distanceRow.add(0);
          continue;
        }

        final double fromLat =
        _toDouble(
          places[from]['latitude'],
        );

        final double fromLng =
        _toDouble(
          places[from]['longitude'],
        );

        final double toLat =
        _toDouble(
          places[to]['latitude'],
        );

        final double toLng =
        _toDouble(
          places[to]['longitude'],
        );

        if (!_validCoordinate(fromLat, fromLng) ||
            !_validCoordinate(toLat, toLng)) {
          timeRow.add(
            RouteMatrixResult.unreachableMinutes,
          );

          distanceRow.add(
            RouteMatrixResult.unreachableDistanceKm,
          );

          continue;
        }

        final double d =
        _haversineDistanceKm(
          fromLat,
          fromLng,
          toLat,
          toLng,
        );

        distanceRow.add(d);

        timeRow.add(
          _fallbackTravelMinutes(d),
        );
      }

      times.add(timeRow);
      distances.add(distanceRow);
    }

    return RouteMatrixResult(
      travelMinutes: times,
      distanceKm: distances,
    );
  }

  // ============================================================
  // OPENING HOURS
  // ============================================================

  Future<Map<String, List<Map<String, dynamic>>>> _loadOpeningHours(
      List<Map<String, dynamic>> databasePlaces,
      ) async {
    final List<String> placeIds = databasePlaces
        .where(
          (place) => place['id'] != null,
    )
        .map(
          (place) => place['id'].toString(),
    )
        .toList();

    if (placeIds.isEmpty) {
      return {};
    }

    try {
      final dynamic response =
      await supabase
          .from('place_opening_hours')
          .select('''
                place_id,
                day_of_week,
                open_time,
                close_time,
                is_closed,
                closes_next_day
              ''')
          .inFilter(
        'place_id',
        placeIds,
      );

      final List<Map<String, dynamic>> rows =
      List<Map<String, dynamic>>.from(
        response,
      );

      final Map<String, List<Map<String, dynamic>>> result = {};

      for (final row in rows) {
        final String placeId =
        row['place_id'].toString();

        result.putIfAbsent(
          placeId,
              () => [],
        );

        result[placeId]!.add(row);
      }

      return result;
    } catch (e) {
      debugPrint(
        '[Planner] opening-hours load failed: $e',
      );

      return {};
    }
  }

  OpeningCheckResult _checkOpeningHours({
    required Map<String, dynamic> place,
    required DateTime date,
    required int arrivalMinutes,
    required int visitMinutes,
    required Map<String, List<Map<String, dynamic>>> openingHours,
    int maxWaitingMinutes = 45,
  }) {
    final dynamic rawId =
    place['id'];

    if (rawId == null) {
      return const OpeningCheckResult(
        allowed: true,
        openingHoursKnown: false,
        waitingMinutes: 0,
      );
    }

    final String placeId =
    rawId.toString();

    final List<Map<String, dynamic>> rows =
        openingHours[placeId] ?? [];

    if (rows.isEmpty) {
      return const OpeningCheckResult(
        allowed: true,
        openingHoursKnown: false,
        waitingMinutes: 0,
      );
    }

    final int weekday =
        date.weekday;

    final List<Map<String, dynamic>> tripDayRows =
    rows.where(
          (row) =>
      _toInt(
        row['day_of_week'],
      ) ==
          weekday,
    ).toList();

    // Missing weekday row = unknown, NOT closed.
    if (tripDayRows.isEmpty) {
      return const OpeningCheckResult(
        allowed: true,
        openingHoursKnown: false,
        waitingMinutes: 0,
      );
    }

    final List<Map<String, dynamic>> openSlots =
    tripDayRows.where(
          (row) =>
      row['is_closed'] != true,
    ).toList();

    // Explicitly closed on the trip weekday.
    if (openSlots.isEmpty) {
      return const OpeningCheckResult(
        allowed: false,
        openingHoursKnown: true,
        waitingMinutes: 0,
      );
    }

    for (final slot in openSlots) {
      final int? open =
      _timeStringToMinutes(
        slot['open_time'],
      );

      final int? close =
      _timeStringToMinutes(
        slot['close_time'],
      );

      if (open == null ||
          close == null) {
        continue;
      }

      int closeMinutes = close;

      final bool closesNextDay =
          slot['closes_next_day'] == true;

      if (closesNextDay ||
          closeMinutes <= open) {
        closeMinutes += 24 * 60;
      }

      int effectiveArrival =
          arrivalMinutes;

      if (effectiveArrival < open) {
        final int waiting =
            open - effectiveArrival;

        if (waiting > maxWaitingMinutes) {
          continue;
        }

        effectiveArrival = open;

        final int finish =
            effectiveArrival + visitMinutes;

        if (finish <= closeMinutes) {
          return OpeningCheckResult(
            allowed: true,
            openingHoursKnown: true,
            adjustedStartMinutes:
            effectiveArrival,
            waitingMinutes: waiting,
          );
        }
      } else {
        final int finish =
            effectiveArrival + visitMinutes;

        if (finish <= closeMinutes) {
          return const OpeningCheckResult(
            allowed: true,
            openingHoursKnown: true,
            waitingMinutes: 0,
          );
        }
      }
    }

    return const OpeningCheckResult(
      allowed: false,
      openingHoursKnown: true,
      waitingMinutes: 0,
    );
  }

  // ============================================================
  // BASE SCORE
  // ============================================================

  double _basePlaceScore(
      Map<String, dynamic> place, {
        required List<String> interests,
        required double budgetMax,
        String travelStyle = '',
      }) {
    double score = 0;

    final String placeType =
        place['place_type']
            ?.toString()
            .toLowerCase() ??
            '';

    final String categories =
    _toStringList(
      place['categories'],
    ).join(' ').toLowerCase();

    final String searchable =
    '$placeType $categories '
        '${place['name'] ?? ''} '
        '${place['description'] ?? ''}'
        .toLowerCase();

    for (final interest in interests) {
      final String value =
      interest.toLowerCase();

      if (searchable.contains(value)) {
        score += 25;
      }

      if (_matchesParentSemantic(
        searchable,
        value,
      )) {
        score += 30;
      }
    }

    if (place['is_featured'] == true) {
      score += 20;
    }

    // Data V2.3: researched / tourism-worthy POIs should beat
    // generic nearby POIs even when both are geographically valid.
    score += _toInt(place['planner_priority']) * 0.35;
    score += _toInt(place['data_quality_score']) * 0.12;

    if (place['is_food_destination'] == true && _isFoodPlace(place)) {
      score += 22;
    }

    score +=
        _toInt(
          place['popularity_score'],
        ) *
            0.2;

    final double rating =
    _toDouble(
      place['rating'],
    );

    if (rating > 0) {
      score += rating * 5;
    }

    final dynamic rawFee =
    place['entry_fee'];

    if (rawFee != null) {
      final double fee =
      _toDouble(rawFee);

      if (fee <= budgetMax) {
        score += 10;
      } else {
        score -= 25;
      }
    }

    if (place['source_type'] == 'database') {
      score += 10;
    }

    score += _travelStylePlaceScore(
      place,
      travelStyle,
    );

    return score;
  }

  // ============================================================
  // TRAVEL STYLE
  // ============================================================

  String _normalizedTravelStyle(String value) {
    return value.trim().toLowerCase();
  }

  double _travelStylePlaceScore(
      Map<String, dynamic> place,
      String travelStyle,
      ) {
    final String style = _normalizedTravelStyle(travelStyle);

    if (style.isEmpty) {
      return 0;
    }

    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''} '
        '${place['description'] ?? ''} '
        '${place['food_role'] ?? ''} '
        '${place['signature_dish'] ?? ''}'
        .toLowerCase();

    double score = 0;

    if (style == 'solo') {
      if (_matchesAny(searchable, [
        'museum',
        'gallery',
        'heritage',
        'historic',
        'viewpoint',
        'market',
        'cafe',
        'café',
        'street food',
        'walking',
        'trail',
      ])) {
        score += 10;
      }

      if (_matchesAny(searchable, [
        'theme park',
        'family park',
        'kids',
        'children',
      ])) {
        score -= 4;
      }
    }

    if (style == 'couple') {
      if (_matchesAny(searchable, [
        'viewpoint',
        'scenic',
        'sunset',
        'beach',
        'garden',
        'botanical',
        'cafe',
        'café',
        'dessert',
        'fine dining',
        'heritage',
        'art',
        'gallery',
        'night market',
      ])) {
        score += 14;
      }

      if (_matchesAny(searchable, [
        'industrial',
        'business park',
      ])) {
        score -= 6;
      }
    }

    if (style == 'family') {
      if (_matchesAny(searchable, [
        'family',
        'kids',
        'children',
        'aquarium',
        'zoo',
        'park',
        'garden',
        'museum',
        'interactive',
        'theme park',
        'shopping mall',
      ])) {
        score += 16;
      }

      if (_matchesAny(searchable, [
        'bar',
        'club',
        'nightlife',
        'hiking',
        'trail',
        'extreme',
      ])) {
        score -= 12;
      }
    }

    if (style == 'friends') {
      if (_matchesAny(searchable, [
        'adventure',
        'escape',
        'theme park',
        'water sports',
        'night market',
        'street food',
        'shopping',
        'mall',
        'market',
        'cafe',
        'café',
        'viewpoint',
        'beach',
        'activity',
      ])) {
        score += 14;
      }

      if (_matchesAny(searchable, [
        'quiet memorial',
        'administrative office',
      ])) {
        score -= 4;
      }
    }

    return score;
  }

  int _travelStyleAdjustedVisitDuration(
      Map<String, dynamic> place,
      int baseMinutes,
      String travelStyle,
      ) {
    final String style = _normalizedTravelStyle(travelStyle);

    if (baseMinutes <= 0 || style.isEmpty) {
      return baseMinutes;
    }

    if (_isFoodPlace(place)) {
      switch (style) {
        case 'solo':
          return max(40, (baseMinutes * 0.90).round());
        case 'couple':
          return min(120, (baseMinutes * 1.10).round());
        case 'family':
          return min(120, (baseMinutes * 1.15).round());
        case 'friends':
          return min(120, (baseMinutes * 1.05).round());
      }
    }

    switch (style) {
      case 'solo':
        return max(45, (baseMinutes * 0.90).round());
      case 'couple':
        return min(180, (baseMinutes * 1.08).round());
      case 'family':
        return min(180, (baseMinutes * 1.18).round());
      case 'friends':
        return min(180, baseMinutes);
      default:
        return baseMinutes;
    }
  }

  int _travelStyleAttractionCap(String travelStyle) {
    switch (_normalizedTravelStyle(travelStyle)) {
      case 'family':
        return 5;
      case 'couple':
        return 6;
      case 'friends':
        return 7;
      case 'solo':
        return 8;
      default:
        return 7;
    }
  }

  int _travelStyleMinimumBufferMinutes(String travelStyle) {
    switch (_normalizedTravelStyle(travelStyle)) {
      case 'family':
        return 20;
      case 'couple':
        return 12;
      case 'friends':
        return 10;
      case 'solo':
        return 5;
      default:
        return 8;
    }
  }

  // ============================================================
  // FOOD / VISIT
  // ============================================================

  bool _isFoodPlace(
      Map<String, dynamic> place,
      ) {
    if (place['is_food_destination'] == true) {
      return true;
    }

    final String type =
        place['place_type']
            ?.toString()
            .toLowerCase() ??
            '';

    final String categories =
    _toStringList(
      place['categories'],
    ).join(' ').toLowerCase();

    final String foodRole =
        place['food_role']
            ?.toString()
            .toLowerCase() ??
            '';

    final String signatureDish =
        place['signature_dish']
            ?.toString()
            .toLowerCase() ??
            '';

    final String localSpecialty =
        place['local_specialty']
            ?.toString()
            .toLowerCase() ??
            '';

    final String name =
        place['name']
            ?.toString()
            .toLowerCase() ??
            '';

    final String value =
        '$type $categories $foodRole '
        '$signatureDish $localSpecialty $name';

    if (_matchesAny(
      value,
      [
        'food',
        'restaurant',
        'cafe',
        'café',
        'kopitiam',
        'hawker',
        'food_court',
        'food court',
        'night market',
        'street food',
        'nasi kandar',
        'laksa',
        'curry mee',
        'coffee shop',
        'bakery',
        'dessert',
        'breakfast',
        'brunch',
        'seafood',
        'dim sum',
        'char koay teow',
        'hokkien mee',
        'mee goreng',
        'pasembur',
      ],
    )) {
      return true;
    }

    // A market is considered a meal candidate only if the database
    // also links it to Food. This avoids treating every shopping
    // market as breakfast/lunch/dinner.
    if (type.contains('market') &&
        categories.contains('food')) {
      return true;
    }

    return false;
  }

  int _visitDuration(
      Map<String, dynamic> place,
      ) {
    final int minutes =
    _toInt(
      place['average_visit_minutes'],
    );

    if (minutes > 0) {
      return minutes;
    }

    if (_isFoodPlace(place)) {
      return defaultFoodVisitMinutes;
    }

    return defaultAttractionVisitMinutes;
  }

  // ============================================================
  // CLUSTER LABEL
  // ============================================================

  String _clusterLabel(
      DayCluster cluster,
      ) {
    return cluster.locality.trim();
  }

  String _placeAreaName(
      Map<String, dynamic> place,
      ) {
    final String areaName =
        place['area_name']?.toString().trim() ?? '';

    if (areaName.isNotEmpty) {
      return areaName;
    }

    // Backward compatibility for older curated rows.
    final String legacyArea =
        place['area_group']?.toString().trim() ?? '';

    if (legacyArea.isNotEmpty) {
      return legacyArea;
    }

    final String locality =
        place['locality']?.toString().trim() ?? '';

    if (locality.isNotEmpty) {
      return locality;
    }

    return place['city']?.toString().trim() ?? '';
  }

  String _placeLocality(
      Map<String, dynamic> place,
      ) {
    // Data V3:
    // planning_zone is INTERNAL and controls route coherence.
    // area_name is USER-FACING and controls preference filtering.
    // Keep area_group only as a fallback for older rows.
    final String planningZone =
        place['planning_zone']?.toString().trim() ?? '';

    if (planningZone.isNotEmpty) {
      return planningZone;
    }

    final String areaName = _placeAreaName(place);
    if (areaName.isNotEmpty) {
      return areaName;
    }

    final String locality =
        place['locality']?.toString().trim() ?? '';

    if (locality.isNotEmpty) {
      return locality;
    }

    final String city =
        place['city']?.toString().trim() ?? '';

    if (city.isNotEmpty) {
      return city;
    }

    return place['state']?.toString().trim() ?? '';
  }

  String _normalizeLocalityKey(
      String value,
      ) {
    String key =
    value
        .trim()
        .toLowerCase();

    if (key ==
        'georgetown') {
      key =
      'george town';
    }

    return key;
  }

  _GeoCenter _centerOfPlaces(
      List<Map<String, dynamic>> places,
      ) {
    if (places.isEmpty) {
      return const _GeoCenter(
        latitude:
        0,
        longitude:
        0,
      );
    }

    double latTotal =
    0;

    double lngTotal =
    0;

    int count =
    0;

    for (final place
    in places) {
      final double lat =
      _toDouble(
        place['latitude'],
      );

      final double lng =
      _toDouble(
        place['longitude'],
      );

      if (!_validCoordinate(
        lat,
        lng,
      )) {
        continue;
      }

      latTotal +=
          lat;

      lngTotal +=
          lng;

      count++;
    }

    if (count ==
        0) {
      return const _GeoCenter(
        latitude:
        0,
        longitude:
        0,
      );
    }

    return _GeoCenter(
      latitude:
      latTotal /
          count,
      longitude:
      lngTotal /
          count,
    );
  }

  // ============================================================
  // FALLBACK DISTANCE / TIME
  // ============================================================

  double _haversineDistanceKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    const double earthRadiusKm = 6371;

    final double dLat =
    _degreesToRadians(
      lat2 - lat1,
    );

    final double dLon =
    _degreesToRadians(
      lon2 - lon1,
    );

    final double a =
        sin(dLat / 2) *
            sin(dLat / 2) +
            cos(
              _degreesToRadians(lat1),
            ) *
                cos(
                  _degreesToRadians(lat2),
                ) *
                sin(dLon / 2) *
                sin(dLon / 2);

    final double c =
        2 *
            atan2(
              sqrt(a),
              sqrt(1 - a),
            );

    return earthRadiusKm * c;
  }

  double _degreesToRadians(
      double degrees,
      ) {
    return degrees * pi / 180;
  }

  int _fallbackTravelMinutes(
      double distanceKm,
      ) {
    if (distanceKm <= 0) {
      return 0;
    }

    const double fallbackSpeedKmH = 30;

    final int minutes =
    (distanceKm /
        fallbackSpeedKmH *
        60)
        .round();

    return minutes < 5 ? 5 : minutes;
  }

  // ============================================================
  // DUPLICATE / KEYS
  // ============================================================

  List<Map<String, dynamic>> _removeDuplicatePlaces(
      List<Map<String, dynamic>> places,
      ) {
    final Map<String, Map<String, dynamic>> unique = {};

    for (final place in places) {
      final String key =
      _placeUniqueKey(place);

      if (!unique.containsKey(key)) {
        unique[key] = place;
        continue;
      }

      if (place['source_type'] == 'database') {
        unique[key] = place;
      }
    }

    return unique.values.toList();
  }

  String _placeUniqueKey(
      Map<String, dynamic> place,
      ) {
    final dynamic id =
    place['id'];

    if (id != null &&
        id.toString().isNotEmpty) {
      return 'db:${id.toString()}';
    }

    final String externalId =
        place['external_place_id']
            ?.toString()
            .trim() ??
            '';

    if (externalId.isNotEmpty) {
      return 'api:$externalId';
    }

    final String name =
        place['name']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    final double lat =
    _toDouble(
      place['latitude'],
    );

    final double lng =
    _toDouble(
      place['longitude'],
    );

    return '$name-'
        '${lat.toStringAsFixed(5)}-'
        '${lng.toStringAsFixed(5)}';
  }

  // ============================================================
  // DATE / TITLE
  // ============================================================

  String _buildDayTitle({
    required int dayIndex,
    required List<String> interests,
    required String city,
    required String state,
  }) {
    final String location =
    city.isNotEmpty
        ? city
        : state;

    final String interest =
    interests[
    dayIndex % interests.length
    ];

    return location.isEmpty
        ? '$interest Highlights'
        : '$interest in $location';
  }

  DateTime _resolveStartDate(
      Map<String, dynamic> preferences,
      ) {
    final dynamic raw =
    preferences['start_date'];

    if (raw != null) {
      final DateTime? parsed =
      DateTime.tryParse(
        raw.toString(),
      );

      if (parsed != null) {
        return DateTime(
          parsed.year,
          parsed.month,
          parsed.day,
        );
      }
    }

    final DateTime now =
    DateTime.now();

    return DateTime(
      now.year,
      now.month,
      now.day,
    );
  }

  String _dateOnlyString(
      DateTime date,
      ) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // TIME
  // ============================================================

  int? _timeStringToMinutes(
      dynamic raw,
      ) {
    if (raw == null) {
      return null;
    }

    final String value =
    raw.toString().trim();

    if (value.isEmpty) {
      return null;
    }

    final List<String> parts =
    value.split(':');

    if (parts.length < 2) {
      return null;
    }

    final int? hour =
    int.tryParse(parts[0]);

    final int? minute =
    int.tryParse(parts[1]);

    if (hour == null ||
        minute == null) {
      return null;
    }

    return hour * 60 + minute;
  }

  int? _appTimeToMinutes(
      dynamic raw,
      ) {
    if (raw == null) {
      return null;
    }

    final String value =
    raw.toString().trim();

    final RegExp regex = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    );

    final RegExpMatch? match =
    regex.firstMatch(value);

    if (match == null) {
      return _timeStringToMinutes(value);
    }

    int hour =
    int.parse(
      match.group(1)!,
    );

    final int minute =
    int.parse(
      match.group(2)!,
    );

    final String period =
    match.group(3)!.toUpperCase();

    if (period == 'AM') {
      if (hour == 12) {
        hour = 0;
      }
    } else {
      if (hour != 12) {
        hour += 12;
      }
    }

    return hour * 60 + minute;
  }

  String _formatMinutes(
      int totalMinutes,
      ) {
    final int normalized =
        totalMinutes %
            (24 * 60);

    final int hour24 =
        normalized ~/ 60;

    final int minute =
        normalized % 60;

    final String period =
    hour24 >= 12 ? 'PM' : 'AM';

    int hour12 =
        hour24 % 12;

    if (hour12 == 0) {
      hour12 = 12;
    }

    return '$hour12:'
        '${minute.toString().padLeft(2, '0')} '
        '$period';
  }

  // ============================================================
  // GENERIC HELPERS
  // ============================================================

  bool _validCoordinate(
      double latitude,
      double longitude,
      ) {
    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return false;
    }

    if (latitude == 0 &&
        longitude == 0) {
      return false;
    }

    return true;
  }

  bool _matchesAny(
      String text,
      List<String> values,
      ) {
    final String lower =
    text.toLowerCase();

    for (final value in values) {
      if (lower.contains(
        value.toLowerCase(),
      )) {
        return true;
      }
    }

    return false;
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

  int _toInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  List<int> _toIntList(
      dynamic value,
      ) {
    if (value is! List) {
      return [];
    }

    return value
        .map(_toInt)
        .where(
          (e) => e > 0,
    )
        .toList();
  }

  List<String> _toStringList(
      dynamic value,
      ) {
    if (value is! List) {
      return [];
    }

    return value
        .map(
          (e) => e.toString(),
    )
        .where(
          (e) => e.trim().isNotEmpty,
    )
        .toList();
  }
}

// ============================================================
// CATEGORY RESOLUTION
// ============================================================

class InterestCategoryResolution {
  final Set<int> selectedParentIds;
  final Set<int> allowedCategoryIds;
  final Set<String> selectedParentNames;

  const InterestCategoryResolution({
    required this.selectedParentIds,
    required this.allowedCategoryIds,
    required this.selectedParentNames,
  });
}

// ============================================================
// DAY CLUSTER
// ============================================================

class DayCluster {
  final List<Map<String, dynamic>> places;
  final String locality;
  final Set<String> localityKeys;

  double centroidLatitude = 0;
  double centroidLongitude = 0;

  DayCluster({
    required this.places,
    required this.locality,
    Set<String>? localityKeys,
  }) : localityKeys = localityKeys ??
      {
        locality.trim().toLowerCase(),
      };

  bool containsLocality(String value) {
    final String key = value.trim().toLowerCase();
    return localityKeys.contains(key);
  }

  void recalculateCentroid() {
    if (places.isEmpty) {
      centroidLatitude = 0;
      centroidLongitude = 0;
      return;
    }

    double latTotal = 0;
    double lngTotal = 0;
    int count = 0;

    for (final place in places) {
      final dynamic latRaw =
      place['latitude'];

      final dynamic lngRaw =
      place['longitude'];

      final double? lat =
      latRaw is num
          ? latRaw.toDouble()
          : double.tryParse(
        latRaw?.toString() ?? '',
      );

      final double? lng =
      lngRaw is num
          ? lngRaw.toDouble()
          : double.tryParse(
        lngRaw?.toString() ?? '',
      );

      if (lat == null ||
          lng == null) {
        continue;
      }

      latTotal += lat;
      lngTotal += lng;
      count++;
    }

    if (count == 0) {
      centroidLatitude = 0;
      centroidLongitude = 0;
      return;
    }

    centroidLatitude =
        latTotal / count;

    centroidLongitude =
        lngTotal / count;
  }
}

// ============================================================
// SCHEDULED CHOICE
// ============================================================

class _ScheduledChoice {
  final Map<String, dynamic> place;
  final int matrixIndex;
  final int travelMinutes;
  final double distanceKm;
  final int arrivalMinutes;
  final int startMinutes;
  final int endMinutes;

  const _ScheduledChoice({
    required this.place,
    required this.matrixIndex,
    required this.travelMinutes,
    required this.distanceKm,
    required this.arrivalMinutes,
    required this.startMinutes,
    required this.endMinutes,
  });
}

// ============================================================
// GEO CENTER
// ============================================================

class _GeoCenter {
  final double latitude;
  final double longitude;

  const _GeoCenter({
    required this.latitude,
    required this.longitude,
  });
}

// ============================================================
// OPENING HOURS RESULT
// ============================================================

class OpeningCheckResult {
  final bool allowed;
  final bool openingHoursKnown;
  final int? adjustedStartMinutes;
  final int waitingMinutes;

  const OpeningCheckResult({
    required this.allowed,
    required this.openingHoursKnown,
    this.adjustedStartMinutes,
    required this.waitingMinutes,
  });
}