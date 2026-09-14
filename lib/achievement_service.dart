import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AchievementService {
  AchievementService._();

  static final AchievementService instance =
  AchievementService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Checks all achievements for the current user
  /// and unlocks any achievement whose milestone has been reached.
  Future<void> checkAndUnlockAchievements() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      debugPrint('AchievementService: No logged-in user.');
      return;
    }

    final userId = user.id;

    try {
      // ------------------------------------------------------------
      // 1. Get all available achievements
      // ------------------------------------------------------------
      final achievementResponse = await _supabase
          .from('achievements')
          .select('''
            id,
            title,
            description,
            milestone,
            reward_xp
          ''')
          .order('created_at', ascending: true);

      final achievements =
      (achievementResponse as List)
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      if (achievements.isEmpty) {
        debugPrint('AchievementService: No achievements found.');
        return;
      }

      // ------------------------------------------------------------
      // 2. Get achievements already unlocked by this user
      // ------------------------------------------------------------
      final unlockedResponse = await _supabase
          .from('user_achievements')
          .select('achievement_id')
          .eq('user_id', userId);

      final unlockedIds = <String>{};

      for (final item in unlockedResponse) {
        final achievementId =
        item['achievement_id']?.toString();

        if (achievementId != null) {
          unlockedIds.add(achievementId);
        }
      }

      // ------------------------------------------------------------
      // 3. Calculate user's current activity counts
      // ------------------------------------------------------------

      final checkInCount = await _getCheckInCount(userId);

      final tripCount = await _getTripCount(userId);

      final eventCount = await _getEventAttendanceCount(userId);

      final nfcCount = await _getNfcCount(userId);

      final miniChallengeCount =
      await _getMiniChallengeCount(userId);

      final quizCount = await _getQuizCount(userId);

      // ------------------------------------------------------------
      // 4. Check every achievement
      // ------------------------------------------------------------
      for (final achievement in achievements) {
        final achievementId =
        achievement['id']?.toString();

        if (achievementId == null) {
          continue;
        }

        // Already unlocked → skip
        if (unlockedIds.contains(achievementId)) {
          continue;
        }

        final title =
            achievement['title']?.toString() ?? '';

        final milestone =
            achievement['milestone']?.toString() ?? '';

        final rewardXp =
            (achievement['reward_xp'] as num?)?.toInt() ?? 0;

        final requiredValue =
        _extractNumber(milestone);

        if (requiredValue == null) {
          debugPrint(
            'Achievement "$title" has no numeric milestone: $milestone',
          );
          continue;
        }

        final currentValue =
        _getAchievementProgress(
          title: title,
          milestone: milestone,
          checkIns: checkInCount,
          trips: tripCount,
          events: eventCount,
          nfc: nfcCount,
          miniChallenges: miniChallengeCount,
          quizzes: quizCount,
        );

        if (currentValue >= requiredValue) {
          await _unlockAchievement(
            userId: userId,
            achievementId: achievementId,
            title: title,
            rewardXp: rewardXp,
          );
        }
      }
    } catch (e, stackTrace) {
      debugPrint(
        'AchievementService ERROR: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );
    }
  }

  // ==============================================================
  // GET CHECK-IN COUNT
  // ==============================================================

  Future<int> _getCheckInCount(String userId) async {
    try {
      final response = await _supabase
          .from('xp_checkins')
          .select('id')
          .eq('user_id', userId);

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement check-in count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // GET TRIP COUNT
  // ==============================================================

  Future<int> _getTripCount(String userId) async {
    try {
      final response = await _supabase
          .from('trips')
          .select('id')
          .eq('user_id', userId)
          .eq('is_deleted', false);

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement trip count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // GET EVENT ATTENDANCE COUNT
  // ==============================================================

  Future<int> _getEventAttendanceCount(
      String userId,
      ) async {
    try {
      final response = await _supabase
          .from('event_attendance')
          .select('id')
          .eq('user_id', userId)
          .eq('status', 'successful');

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement event count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // GET NFC COUNT
  // ==============================================================

  Future<int> _getNfcCount(String userId) async {
    try {
      final response = await _supabase
          .from('user_nfc_progress')
          .select('id')
          .eq('user_id', userId)
          .eq('completed', true);

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement NFC count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // GET MINI CHALLENGE COUNT
  // ==============================================================

  Future<int> _getMiniChallengeCount(
      String userId,
      ) async {
    try {
      final response = await _supabase
          .from('mini_challenge_submissions')
          .select('id')
          .eq('user_id', userId)
          .eq('status', 'approved');

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement mini challenge count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // GET QUIZ COUNT
  // ==============================================================
  //
  // NOTE:
  // This uses quiz_daily_rewards as the quiz activity source.
  // Each row represents a user's quiz reward day.
  //
  // If your quiz has another completion table, we can change this
  // later.
  // ==============================================================

  Future<int> _getQuizCount(String userId) async {
    try {
      final response = await _supabase
          .from('quiz_daily_rewards')
          .select('reward_date')
          .eq('user_id', userId);

      return (response as List).length;
    } catch (e) {
      debugPrint(
        'Achievement quiz count error: $e',
      );

      return 0;
    }
  }

  // ==============================================================
  // DETERMINE WHICH ACTIVITY THE ACHIEVEMENT USES
  // ==============================================================

  int _getAchievementProgress({
    required String title,
    required String milestone,
    required int checkIns,
    required int trips,
    required int events,
    required int nfc,
    required int miniChallenges,
    required int quizzes,
  }) {
    final text =
    '$title $milestone'.toLowerCase();

    // Check-ins
    if (text.contains('check-in') ||
        text.contains('check in') ||
        text.contains('checkin') ||
        text.contains('visit') ||
        text.contains('place')) {
      return checkIns;
    }

    // Trips
    if (text.contains('trip') ||
        text.contains('travel')) {
      return trips;
    }

    // Events
    if (text.contains('event') ||
        text.contains('attendance')) {
      return events;
    }

    // NFC
    if (text.contains('nfc') ||
        text.contains('checkpoint')) {
      return nfc;
    }

    // Mini challenges
    if (text.contains('challenge')) {
      return miniChallenges;
    }

    // Quiz
    if (text.contains('quiz') ||
        text.contains('question')) {
      return quizzes;
    }

    debugPrint(
      'Achievement activity could not be determined for: $title',
    );

    return 0;
  }

  // ==============================================================
  // EXTRACT NUMBER FROM MILESTONE
  // ==============================================================

  int? _extractNumber(String text) {
    final match =
    RegExp(r'\d+').firstMatch(text);

    if (match == null) {
      return null;
    }

    return int.tryParse(
      match.group(0)!,
    );
  }

  // ==============================================================
  // UNLOCK ACHIEVEMENT
  // ==============================================================

  Future<void> _unlockAchievement({
    required String userId,
    required String achievementId,
    required String title,
    required int rewardXp,
  }) async {
    try {
      // ------------------------------------------------------------
      // Insert achievement ownership
      // ------------------------------------------------------------
      await _supabase
          .from('user_achievements')
          .upsert(
        {
          'user_id': userId,
          'achievement_id': achievementId,
        },
        onConflict: 'user_id,achievement_id',
      );

      // ------------------------------------------------------------
      // Award XP
      // ------------------------------------------------------------
      if (rewardXp > 0) {
        final profile = await _supabase
            .from('profiles')
            .select('xp')
            .eq('id', userId)
            .single();

        final currentXp =
            (profile['xp'] as num?)?.toInt() ?? 0;

        await _supabase
            .from('profiles')
            .update({
          'xp': currentXp + rewardXp,
        })
            .eq('id', userId);
      }

      debugPrint(
        'Achievement unlocked: $title (+$rewardXp XP)',
      );
    } catch (e) {
      debugPrint(
        'Achievement unlock error for "$title": $e',
      );
    }
  }
}