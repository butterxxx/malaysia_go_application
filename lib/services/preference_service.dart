import '../database/database_link.dart';

/// One dynamic preference profile for the CURRENT logged-in user.
///
/// Nothing is permanently locked.
/// Every call recalculates the profile from successful Event History
/// + completed NFC Place History.
class UserPreferenceProfile {
  final Map<String, double> scores;
  final List<String> rankedCategories;

  const UserPreferenceProfile({
    required this.scores,
    required this.rankedCategories,
  });

  String? get primaryCategory =>
      rankedCategories.isEmpty
          ? null
          : rankedCategories.first;

  bool get hasHistory => rankedCategories.isNotEmpty;
}

class PreferenceService {
  PreferenceService._();

  // ============================================================
  // WEIGHTS
  //
  // An actual event attendance is a stronger signal than one
  // completed place checkpoint.
  // ============================================================

  static const double _eventVisitWeight = 3.0;
  static const double _placeVisitWeight = 2.0;

  // ============================================================
  // PUBLIC API
  // ============================================================

  static Future<UserPreferenceProfile>
  getCurrentUserPreference() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return const UserPreferenceProfile(
        scores: <String, double>{},
        rankedCategories: <String>[],
      );
    }

    final Map<String, double> scores =
    <String, double>{};

    await Future.wait([
      _addEventHistoryScores(
        user.id,
        scores,
      ),
      _addPlaceHistoryScores(
        user.id,
        scores,
      ),
    ]);

    final List<MapEntry<String, double>>
    sortedEntries =
    scores.entries.toList()
      ..sort(
            (a, b) =>
            b.value.compareTo(a.value),
      );

    return UserPreferenceProfile(
      scores: Map<String, double>.fromEntries(
        sortedEntries,
      ),
      rankedCategories: sortedEntries
          .map((entry) => entry.key)
          .toList(),
    );
  }

  /// Convenience method when the UI only needs the category order.
  static Future<List<String>>
  getRankedCategories() async {
    final profile =
    await getCurrentUserPreference();

    return profile.rankedCategories;
  }

  /// Gives a score to an Event category.
  ///
  /// You can use this when sorting Recommended For You:
  /// higher score = place nearer the front.
  static Future<double> scoreEventCategory(
      String eventCategory,
      ) async {
    final profile =
    await getCurrentUserPreference();

    final String key =
    normalizeEventCategory(
      eventCategory,
    );

    return profile.scores[key] ?? 0.0;
  }

  // ============================================================
  // EVENT HISTORY
  // ============================================================

  static Future<void> _addEventHistoryScores(
      String userId,
      Map<String, double> scores,
      ) async {
    final List<dynamic> rows =
    await DatabaseLink.client
        .from('event_attendance')
        .select('''
              checked_in_at,
              events (
                category
              )
            ''')
        .eq('user_id', userId)
        .eq('status', 'successful');

    for (final dynamic raw in rows) {
      if (raw is! Map) continue;

      final Map<String, dynamic> row =
      Map<String, dynamic>.from(raw);

      final dynamic rawEvent =
      row['events'];

      if (rawEvent is! Map) continue;

      final Map<String, dynamic> event =
      Map<String, dynamic>.from(
        rawEvent,
      );

      final String rawCategory =
          event['category']
              ?.toString()
              .trim() ??
              '';

      if (rawCategory.isEmpty) continue;

      final String category =
      normalizeEventCategory(
        rawCategory,
      );

      final double recency =
      _recencyMultiplier(
        row['checked_in_at'],
      );

      _addScore(
        scores,
        category,
        _eventVisitWeight * recency,
      );
    }
  }

  // ============================================================
  // PLACE / NFC HISTORY
  // ============================================================

  static Future<void> _addPlaceHistoryScores(
      String userId,
      Map<String, double> scores,
      ) async {
    final List<dynamic> rows =
    await DatabaseLink.client
        .from('user_nfc_progress')
        .select('''
              completed_at,
              nfc_checkpoints (
                id,
                place_id
              )
            ''')
        .eq('user_id', userId)
        .eq('completed', true);

    final Set<String> linkedPlaceIds =
    <String>{};

    final List<Map<String, dynamic>>
    progressRows =
    <Map<String, dynamic>>[];

    for (final dynamic raw in rows) {
      if (raw is! Map) continue;

      final Map<String, dynamic> row =
      Map<String, dynamic>.from(raw);

      progressRows.add(row);

      final dynamic rawCheckpoint =
      row['nfc_checkpoints'];

      if (rawCheckpoint is! Map) {
        continue;
      }

      final Map<String, dynamic> checkpoint =
      Map<String, dynamic>.from(
        rawCheckpoint,
      );

      final String? placeId =
      checkpoint['place_id']
          ?.toString();

      if (placeId != null &&
          placeId.trim().isNotEmpty) {
        linkedPlaceIds.add(placeId);
      }
    }

    final Map<String, String> placeTypes =
    <String, String>{};

    // Query public.places only for checkpoints that have been linked.
    if (linkedPlaceIds.isNotEmpty) {
      final List<dynamic> placeRows =
      await DatabaseLink.client
          .from('places')
          .select('id, place_type')
          .inFilter(
        'id',
        linkedPlaceIds.toList(),
      );

      for (final dynamic raw in placeRows) {
        if (raw is! Map) continue;

        final Map<String, dynamic> place =
        Map<String, dynamic>.from(raw);

        final String? id =
        place['id']?.toString();

        final String? type =
        place['place_type']
            ?.toString();

        if (id != null &&
            type != null &&
            type.trim().isNotEmpty) {
          placeTypes[id] = type;
        }
      }
    }

    for (final Map<String, dynamic> row
    in progressRows) {
      final dynamic rawCheckpoint =
      row['nfc_checkpoints'];

      String preferenceCategory =
          'Heritage';

      if (rawCheckpoint is Map) {
        final Map<String, dynamic> checkpoint =
        Map<String, dynamic>.from(
          rawCheckpoint,
        );

        final String? placeId =
        checkpoint['place_id']
            ?.toString();

        if (placeId != null) {
          final String? placeType =
          placeTypes[placeId];

          if (placeType != null) {
            preferenceCategory =
                normalizePlaceType(
                  placeType,
                );
          }
        }
      }

      // An unlinked NFC checkpoint is still a cultural/heritage
      // checkpoint in the current Malaysia Go NFC game, so the safe
      // fallback is Heritage rather than dropping the visit.
      final double recency =
      _recencyMultiplier(
        row['completed_at'],
      );

      _addScore(
        scores,
        preferenceCategory,
        _placeVisitWeight * recency,
      );
    }
  }

  // ============================================================
  // CATEGORY NORMALISATION
  //
  // Your current event dataset uses:
  // Heritage Activities
  // Festivals & Celebrations
  // Arts & Exhibitions
  // Workshops & Experiences
  // Performances & Shows
  // Sports & Activities
  //
  // We reduce them into six shared preference keys so Event History
  // and Place History can contribute to the same recommendation score.
  // ============================================================

  static String normalizeEventCategory(
      String rawCategory,
      ) {
    final String value =
    rawCategory.trim().toLowerCase();

    if (value.contains('heritage')) {
      return 'Heritage';
    }

    if (value.contains('festival') ||
        value.contains('celebration')) {
      return 'Festivals';
    }

    if (value.contains('art') ||
        value.contains('exhibition')) {
      return 'Arts';
    }

    if (value.contains('workshop') ||
        value.contains('experience')) {
      return 'Workshops';
    }

    if (value.contains('performance') ||
        value.contains('show') ||
        value.contains('music') ||
        value.contains('theatre') ||
        value.contains('theater')) {
      return 'Performances';
    }

    if (value.contains('sport') ||
        value.contains('activity')) {
      return 'Sports';
    }

    return 'Heritage';
  }

  /// Converts public.places.place_type into the same preference keys
  /// used by Event categories.
  static String normalizePlaceType(
      String rawPlaceType,
      ) {
    final String value =
    rawPlaceType.trim().toLowerCase();

    if (value.contains('heritage') ||
        value.contains('museum') ||
        value.contains('religious') ||
        value.contains('temple') ||
        value.contains('mosque') ||
        value.contains('church') ||
        value.contains('monument') ||
        value.contains('historic') ||
        value.contains('market') ||
        value.contains('attraction')) {
      return 'Heritage';
    }

    if (value.contains('art') ||
        value.contains('gallery')) {
      return 'Arts';
    }

    if (value.contains('adventure') ||
        value.contains('sport')) {
      return 'Sports';
    }

    // Current recommendation Event categories do not contain separate
    // Food/Nature groups. Unknown NFC place types therefore stay under
    // Heritage instead of creating a category that cannot match events.
    return 'Heritage';
  }

  // ============================================================
  // RECENCY
  //
  // This is what prevents preference from becoming permanently locked.
  // Recent behaviour counts more, but older history is still remembered.
  // ============================================================

  static double _recencyMultiplier(
      dynamic rawDate,
      ) {
    if (rawDate == null) {
      return 1.0;
    }

    try {
      final DateTime date =
      DateTime.parse(
        rawDate.toString(),
      ).toUtc();

      final int days =
          DateTime.now()
              .toUtc()
              .difference(date)
              .inDays;

      if (days <= 30) {
        return 1.0;
      }

      if (days <= 90) {
        return 0.80;
      }

      if (days <= 180) {
        return 0.60;
      }

      return 0.40;
    } catch (_) {
      return 1.0;
    }
  }

  static void _addScore(
      Map<String, double> scores,
      String category,
      double amount,
      ) {
    scores[category] =
        (scores[category] ?? 0.0) +
            amount;
  }
}
