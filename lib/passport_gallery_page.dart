import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'all_badges_page.dart';
import 'digital_passport.dart';
import 'app_theme.dart';
import 'achievement_service.dart';

class MalaysiaGoColors {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color yellow = Color(0xFFFFB51B);

  static const Color softBlue = Color(0xFFF3F8FF);
  static const Color greyText = Color(0xFF7A8499);
  static const Color cardBorder = Color(0xFFE5EAF1);

  static const Color green = Color(0xFF168A5B);
  static const Color greenSoft = Color(0xFFEAF8F1);

  static const Color goldSoft = Color(0xFFFFF5D9);
  static const Color goldDark = Color(0xFFD08A00);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [
      deepBlue,
      primaryBlue,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class PassportGalleryPage extends StatefulWidget {
  const PassportGalleryPage({super.key});

  @override
  State<PassportGalleryPage> createState() =>
      _PassportGalleryPageState();
}

class _PassportGalleryPageState
    extends State<PassportGalleryPage> {
  final SupabaseClient _supabase =
      Supabase.instance.client;

  // ================================================================
  // SUPABASE STORAGE BUCKETS
  // ================================================================

  static const String _badgeBucket = 'Badges';

  // ALL postcard images are stored in this bucket.
  static const String _postcardBucket =
      'postcard-collection';

  bool _loading = true;
  String? _error;

  String _userName = 'Traveller';
  String _userRole = 'Explorer';
  String? _avatarUrl;

  int _xp = 0;

  int _visitedAttractions = 0;
  int _completedTrails = 0;
  int _visitedStates = 0;
  int _unlockedBadges = 0;

  List<Map<String, dynamic>> _allCheckins = [];
  List<Map<String, dynamic>> _recentVisits = [];

  List<Map<String, dynamic>> _badges = [];
  List<Map<String, dynamic>> _achievements = [];

  /*
   * POSTCARDS
   *
   * The postcards table is the catalogue.
   *
   * There is NO user_postcards table.
   *
   * A postcard is unlocked automatically based on
   * the user's verified xp_checkins.
   */
  List<Map<String, dynamic>> _postcards = [];

  @override
  void initState() {
    super.initState();
    _loadPassport();
  }

  // ==================================================================
  // LOAD PASSPORT
  // ==================================================================

  Future<void> _loadPassport() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception(
          'No logged-in user found.',
        );
      }

      final userId = user.id;

      // ==============================================================
      // 1. PROFILE
      // ==============================================================

      final profileResponse = await _supabase
          .from('profiles')
          .select(
        'full_name, email, role, avatar_url, xp',
      )
          .eq('id', userId)
          .maybeSingle();

      if (profileResponse == null) {
        throw Exception(
          'Your profile could not be found.',
        );
      }

      final fullName =
      profileResponse['full_name']
          ?.toString()
          .trim();

      final role =
      profileResponse['role']
          ?.toString()
          .trim();

      _userName =
      fullName != null && fullName.isNotEmpty
          ? fullName
          : 'Traveller';

      _userRole =
      role != null && role.isNotEmpty
          ? _formatRole(role)
          : 'Explorer';

      final avatar =
      profileResponse['avatar_url']
          ?.toString()
          .trim();

      _avatarUrl =
      avatar != null && avatar.isNotEmpty
          ? _imageUrl(
        avatar,
        bucket: null,
      )
          : null;

      _xp = _toInt(
        profileResponse['xp'],
      );

      // ==============================================================
      // 2. XP CHECK-INS
      // ==============================================================

      try {
        final checkinResponse = await _supabase
            .from('xp_checkins')
            .select('''
              id,
              checked_in_at,
              xp_awarded,
              distance_from_place_m,
              place_id,
              places (
                id,
                name,
                city,
                state,
                address,
                image_path,
                image_url,
                latitude,
                longitude
              )
            ''')
            .eq(
          'user_id',
          userId,
        )
            .order(
          'checked_in_at',
          ascending: false,
        );

        final rawCheckins =
        checkinResponse as List;

        _allCheckins = rawCheckins
            .whereType<Map>()
            .map(
              (item) =>
          Map<String, dynamic>.from(
            item,
          ),
        )
            .toList();

        _recentVisits =
            _allCheckins.take(6).toList();

        final Set<String> visitedPlaceIds = {};
        final Set<String> states = {};

        for (final checkin in _allCheckins) {
          final place =
          _asMap(
            checkin['places'],
          );

          if (place == null) {
            continue;
          }

          final placeId =
              place['id']
                  ?.toString()
                  .trim() ??
                  '';

          if (placeId.isNotEmpty) {
            visitedPlaceIds.add(
              placeId,
            );
          }

          final state =
          place['state']
              ?.toString()
              .trim();

          if (state != null &&
              state.isNotEmpty) {
            states.add(
              _normalize(state),
            );
          }
        }

        _visitedAttractions =
            visitedPlaceIds.length;

        _visitedStates =
            states.length;
      } catch (e) {
        debugPrint(
          'XP CHECKINS ERROR: $e',
        );

        _allCheckins = [];
        _recentVisits = [];
        _visitedAttractions = 0;
        _visitedStates = 0;
      }

      // ==============================================================
      // 3. BADGES
      // ==============================================================

      try {
        final badgeResponse =
        await _supabase
            .from('badges')
            .select('''
                  id,
                  name,
                  description,
                  icon_name,
                  image_url,
                  xp_required,
                  created_at
                ''')
            .order(
          'xp_required',
          ascending: true,
        );

        final allBadges =
        (badgeResponse as List)
            .whereType<Map>()
            .map(
              (item) =>
          Map<String, dynamic>.from(
            item,
          ),
        )
            .toList();

        _badges =
            allBadges.where((badge) {
              final requiredXp =
              _toInt(
                badge['xp_required'],
              );

              return _xp >= requiredXp;
            }).toList();

        _unlockedBadges =
            _badges.length;
      } catch (e) {
        debugPrint(
          'BADGES ERROR: $e',
        );

        _badges = [];
        _unlockedBadges = 0;
      }
      debugPrint('');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
      debugPrint('PASSPORT REACHED ACHIEVEMENT SECTION');
      debugPrint('USER ID: $userId');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
      // ==============================================================
// 4. ACHIEVEMENTS
// ==============================================================

      debugPrint('');
      debugPrint('==============================================');
      debugPrint('LOADING ACHIEVEMENTS');
      debugPrint('==============================================');
      debugPrint('AUTH USER ID: $userId');

      try {
        final achievementResponse = await _supabase
            .from('user_achievements')
            .select('''
        id,
        unlocked_at,
        achievement_id,
        achievements (
          id,
          title,
          description,
          milestone,
          reward_xp
        )
      ''')
            .eq(
          'user_id',
          userId,
        )
            .order(
          'unlocked_at',
          ascending: false,
        );

        debugPrint(
          'RAW ACHIEVEMENT RESPONSE: $achievementResponse',
        );

        _achievements = (achievementResponse as List)
            .whereType<Map>()
            .map(
              (item) => Map<String, dynamic>.from(item),
        )
            .toList();

        debugPrint(
          'TOTAL ACHIEVEMENTS LOADED: ${_achievements.length}',
        );

        for (final achievementRecord in _achievements) {
          debugPrint(
            'ACHIEVEMENT RECORD: $achievementRecord',
          );
        }
      } catch (e, stackTrace) {
        debugPrint(
          'ACHIEVEMENTS ERROR: $e',
        );

        debugPrint(
          stackTrace.toString(),
        );

        _achievements = [];
      }

      // ==============================================================
      // 5. POSTCARDS
      // ==============================================================
      //
      // The postcards table contains:
      //
      // id
      // title
      // location
      // image_url
      // points_required
      // created_at
      // place_id
      //
      // image_url stores the FILE NAME inside:
      //
      // postcard-collection
      //
      // Example:
      //
      // image_url = Pulau_Pinang.jpeg
      //
      // Storage:
      //
      // postcard-collection/
      //      Pulau_Pinang.jpeg
      //
      // ==============================================================

      try {
        final postcardResponse =
        await _supabase
            .from('postcards')
            .select('''
                  id,
                  title,
                  location,
                  image_url,
                  points_required,
                  created_at,
                  place_id
                ''')
            .order(
          'created_at',
          ascending: false,
        );

        _postcards =
            (postcardResponse as List)
                .whereType<Map>()
                .map(
                  (item) =>
              Map<String, dynamic>.from(
                item,
              ),
            )
                .toList();

        debugPrint(
          '================================================',
        );

        debugPrint(
          'POSTCARD CATALOGUE',
        );

        debugPrint(
          'Total postcards: ${_postcards.length}',
        );

        for (final postcard in _postcards) {
          final imagePath =
              postcard['image_url']
                  ?.toString()
                  .trim() ??
                  '';

          final imageUrl =
          _postcardImageUrl(
            imagePath,
          );

          debugPrint(
            'POSTCARD: '
                '${postcard['title']} | '
                'location=${postcard['location']} | '
                'image=$imagePath',
          );

          debugPrint(
            'POSTCARD STORAGE URL: '
                '$imageUrl',
          );
        }

        debugPrint(
          '================================================',
        );
      } catch (e) {
        debugPrint(
          'POSTCARDS ERROR: $e',
        );

        _postcards = [];
      }

      // ==============================================================
      // 6. COMPLETED TRAILS
      // ==============================================================

      // ==============================================================
// 6. COMPLETED TOURISM TRAILS
// ==============================================================
//
// Tourism Trails are COMPLETELY INDEPENDENT from My Trips.
//
// Completion is calculated from:
//
// tourism_trails
//      ↓
// tourism_trail_events
//      ↓
// event_id
//      ↓
// event_attendance
//      ↓
// current authenticated user
//      ↓
// status = successful
//
// IMPORTANT:
// - My Trips / trips is NOT used here.
// - Rejected attendance does NOT count.
// - Duplicate attendance for the same event counts only once.
// - A trail is completed ONLY when every unique linked event
//   has at least one successful attendance for the current user.
// - A trail with zero linked events is NOT completed.
// ==============================================================

      try {
        debugPrint('');
        debugPrint('================================================');
        debugPrint('CALCULATING COMPLETED TOURISM TRAILS');
        debugPrint('================================================');

        // --------------------------------------------------------------
        // 1. Get the CURRENT authenticated Supabase user.
        // --------------------------------------------------------------

        final currentUser = _supabase.auth.currentUser;

        if (currentUser == null) {
          debugPrint(
            'TOURISM TRAILS: No authenticated user found.',
          );

          _completedTrails = 0;
        } else {
          final String currentUserId = currentUser.id;

          debugPrint(
            'AUTH UID: $currentUserId',
          );

          // ------------------------------------------------------------
          // 2. Get all ACTIVE tourism trails.
          //
          // IMPORTANT:
          // No trips table is used.
          // Tourism Trails are independent from My Trips.
          // ------------------------------------------------------------

          final trailResponse = await _supabase
              .from('tourism_trails')
              .select('''
          id,
          title,
          is_active
        ''')
              .eq('is_active', true)
              .order('created_at', ascending: false);

          final List<Map<String, dynamic>> trailRows =
          (trailResponse as List)
              .whereType<Map>()
              .map(
                (item) =>
            Map<String, dynamic>.from(item),
          )
              .toList();

          debugPrint(
            'Active tourism trails found: ${trailRows.length}',
          );

          int completedTrailCount = 0;

          // ------------------------------------------------------------
          // 3. Process EVERY active tourism trail.
          // ------------------------------------------------------------

          for (final trail in trailRows) {
            final String trailId =
                trail['id']?.toString().trim() ?? '';

            final String trailTitle =
                trail['title']?.toString().trim() ??
                    'Tourism Trail';

            if (trailId.isEmpty) {
              debugPrint(
                'Skipping trail because trail ID is empty.',
              );

              continue;
            }

            debugPrint('');
            debugPrint('------------------------------------------------');
            debugPrint('TRAIL: $trailTitle');
            debugPrint('TRAIL ID: $trailId');
            debugPrint('------------------------------------------------');

            // ----------------------------------------------------------
            // 4. Get ALL events linked to this tourism trail.
            // ----------------------------------------------------------

            final trailEventResponse = await _supabase
                .from('tourism_trail_events')
                .select('''
            id,
            tourism_trail_id,
            event_id
          ''')
                .eq(
              'tourism_trail_id',
              trailId,
            );

            final List<Map<String, dynamic>> trailEventRows =
            (trailEventResponse as List)
                .whereType<Map>()
                .map(
                  (item) =>
              Map<String, dynamic>.from(item),
            )
                .toList();

            debugPrint(
              'Trail-event linking rows: '
                  '${trailEventRows.length}',
            );

            // ----------------------------------------------------------
            // 5. Extract UNIQUE event IDs.
            //
            // Using Set prevents duplicate linking rows from causing
            // the same event to be counted multiple times.
            // ----------------------------------------------------------

            final Set<String> eventIds = {};

            for (final trailEvent in trailEventRows) {
              final String eventId =
                  trailEvent['event_id']
                      ?.toString()
                      .trim() ??
                      '';

              if (eventId.isNotEmpty) {
                eventIds.add(eventId);
              }
            }

            debugPrint(
              'Linked unique event IDs: '
                  '${eventIds.toList()}',
            );

            // ----------------------------------------------------------
            // 6. A trail with ZERO events cannot be completed.
            // ----------------------------------------------------------

            if (eventIds.isEmpty) {
              debugPrint(
                'No linked events -> NOT COMPLETED',
              );

              continue;
            }

            // ----------------------------------------------------------
            // 7. Get attendance belonging ONLY to the current user
            //    and ONLY for events belonging to this trail.
            // ----------------------------------------------------------

            debugPrint(
              'Checking attendance for user: '
                  '$currentUserId',
            );

            debugPrint(
              'Checking event IDs: '
                  '${eventIds.toList()}',
            );

            final attendanceResponse = await _supabase
                .from('event_attendance')
                .select('''
            id,
            user_id,
            event_id,
            status,
            checked_in_at
          ''')
                .eq(
              'user_id',
              currentUserId,
            )
                .inFilter(
              'event_id',
              eventIds.toList(),
            );

            final List<Map<String, dynamic>> attendanceRows =
            (attendanceResponse as List)
                .whereType<Map>()
                .map(
                  (item) =>
              Map<String, dynamic>.from(item),
            )
                .toList();

            debugPrint(
              'Attendance rows found: '
                  '${attendanceRows.length}',
            );

            // ----------------------------------------------------------
            // 8. Find UNIQUE events with successful attendance.
            //
            // Example:
            //
            // Event A -> rejected
            // Event A -> rejected
            // Event A -> successful
            //
            // Event A counts as COMPLETED only once.
            // ----------------------------------------------------------

            final Set<String> successfulEventIds = {};

            for (final attendance in attendanceRows) {
              final String attendanceUserId =
                  attendance['user_id']
                      ?.toString()
                      .trim() ??
                      '';

              final String eventId =
                  attendance['event_id']
                      ?.toString()
                      .trim() ??
                      '';

              final String status =
                  attendance['status']
                      ?.toString()
                      .trim()
                      .toLowerCase() ??
                      '';

              debugPrint(
                'ATTENDANCE: '
                    'user=$attendanceUserId | '
                    'event=$eventId | '
                    'status=$status | '
                    'checked_in_at=${attendance['checked_in_at']}',
              );

              // --------------------------------------------------------
              // Only count:
              //
              // 1. Correct user
              // 2. Event belongs to this trail
              // 3. Status is successful
              // --------------------------------------------------------

              if (attendanceUserId == currentUserId &&
                  eventId.isNotEmpty &&
                  eventIds.contains(eventId) &&
                  status == 'successful') {
                successfulEventIds.add(eventId);
              }
            }

            // ----------------------------------------------------------
            // 9. Calculate completion.
            // ----------------------------------------------------------

            final int totalEvents = eventIds.length;

            final int completedEvents =
                successfulEventIds.length;

            final double progress =
            totalEvents == 0
                ? 0.0
                : completedEvents / totalEvents;

            final bool isTrailCompleted =
                totalEvents > 0 &&
                    completedEvents == totalEvents;

            debugPrint(
              'Successful event IDs: '
                  '${successfulEventIds.toList()}',
            );

            debugPrint(
              'Completed events: '
                  '$completedEvents / $totalEvents',
            );

            debugPrint(
              'Progress: '
                  '${(progress * 100).toStringAsFixed(0)}%',
            );

            if (isTrailCompleted) {
              completedTrailCount++;

              debugPrint(
                'RESULT: COMPLETED',
              );
            } else {
              debugPrint(
                'RESULT: INCOMPLETE',
              );
            }
          }

          // ------------------------------------------------------------
          // 10. Save final completed Tourism Trail count.
          // ------------------------------------------------------------

          _completedTrails = completedTrailCount;

          debugPrint('');
          debugPrint('================================================');
          debugPrint(
            'TOTAL COMPLETED TOURISM TRAILS: '
                '$_completedTrails',
          );
          debugPrint('================================================');
          debugPrint('');
        }
      } catch (e, stackTrace) {
        debugPrint('');
        debugPrint('================================================');
        debugPrint('TOURISM TRAILS ERROR');
        debugPrint('================================================');

        debugPrint(
          'Error: $e',
        );

        debugPrint(
          'Stack trace: $stackTrace',
        );

        _completedTrails = 0;
      }


      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error = null;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'PASSPORT ERROR: $e',
      );

      debugPrint(
        'PASSPORT STACK TRACE: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  // ==================================================================
  // POSTCARD UNLOCK LOGIC
  // ==================================================================

  bool _isPostcardUnlocked(
      Map<String, dynamic> postcard,
      ) {
    final postcardPlaceId =
        postcard['place_id']
            ?.toString()
            .trim() ??
            '';

    final postcardLocation =
    _normalize(
      postcard['location'],
    );

    for (final checkin in _allCheckins) {
      final place =
      _asMap(
        checkin['places'],
      );

      if (place == null) {
        continue;
      }

      final checkedPlaceId =
          place['id']
              ?.toString()
              .trim() ??
              '';

      final state =
      _normalize(
        place['state'],
      );

      final city =
      _normalize(
        place['city'],
      );

      // ============================================================
      // OPTION 1: Specific place postcard
      // ============================================================

      if (postcardPlaceId.isNotEmpty &&
          checkedPlaceId.isNotEmpty &&
          postcardPlaceId ==
              checkedPlaceId) {
        return true;
      }

      // ============================================================
      // OPTION 2: State postcard
      //
      // Penang check-in:
      //
      // place.state = Penang
      //
      // postcard.location = Penang
      //
      // => unlocked
      // ============================================================

      if (postcardPlaceId.isEmpty &&
          postcardLocation.isNotEmpty &&
          postcardLocation == state) {
        return true;
      }

      // ============================================================
      // OPTION 3: City postcard
      // ============================================================

      if (postcardPlaceId.isEmpty &&
          postcardLocation.isNotEmpty &&
          postcardLocation == city) {
        return true;
      }
    }

    return false;
  }

  // ==================================================================
  // UNLOCKED POSTCARDS
  // ==================================================================

  List<Map<String, dynamic>>
  get _unlockedPostcards {
    return _postcards
        .where(
      _isPostcardUnlocked,
    )
        .toList();
  }

  // ==================================================================
  // NORMALIZE
  // ==================================================================

  String _normalize(dynamic value) {
    return value
        ?.toString()
        .trim()
        .toLowerCase() ??
        '';
  }

  // ==================================================================
  // SAFE HELPERS
  // ==================================================================

  String _formatRole(dynamic role) {
    final value =
        role?.toString().trim() ??
            'user';

    if (value.isEmpty) {
      return 'Explorer';
    }

    return value[0].toUpperCase() +
        value.substring(1);
  }

  Map<String, dynamic>? _asMap(
      dynamic value,
      ) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(
        value,
      );
    }

    return null;
  }

  int _toInt(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value.toString(),
    ) ??
        0;
  }

  double? _toDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is double) {
      return value;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString().trim(),
    );
  }

  // ==================================================================
  // IMAGE URL HELPERS
  // ==================================================================

  String _imageUrl(
      dynamic image, {
        String? bucket,
      }) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '';
    }

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    if (bucket == null ||
        bucket.isEmpty) {
      return '';
    }

    try {
      var storagePath = value;

      final bucketPrefix =
          '$bucket/';

      if (storagePath.startsWith(
        bucketPrefix,
      )) {
        storagePath =
            storagePath.substring(
              bucketPrefix.length,
            );
      }

      return _supabase.storage
          .from(bucket)
          .getPublicUrl(
        storagePath,
      );
    } catch (e) {
      debugPrint(
        'IMAGE URL ERROR: $e',
      );

      return '';
    }
  }

  // ==================================================================
  // BADGE IMAGE URL
  // ==================================================================

  String _badgeImageUrl(
      dynamic image,
      ) {
    return _imageUrl(
      image,
      bucket: _badgeBucket,
    );
  }

  // ==================================================================
  // POSTCARD IMAGE URL
  // ==================================================================
  //
  // IMPORTANT:
  //
  // All postcard images come from:
  //
  // postcard-collection
  //
  // Database example:
  //
  // image_url = Pulau_Pinang.jpeg
  //
  // becomes:
  //
  // https://dqzjtmlnpzlamctqwdew.supabase.co/
  // storage/v1/object/public/
  // postcard-collection/Pulau_Pinang.jpeg
  //
  // ==================================================================

  String _postcardImageUrl(
      dynamic image,
      ) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      debugPrint(
        'POSTCARD IMAGE ERROR: image_url is empty.',
      );

      return '';
    }

    // ---------------------------------------------------------------
    // Already a complete URL
    // ---------------------------------------------------------------

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      debugPrint(
        'POSTCARD IMAGE URL: $value',
      );

      return value;
    }

    try {
      var storagePath = value;

      // -------------------------------------------------------------
      // Remove bucket prefix if accidentally stored.
      //
      // postcard-collection/Pulau_Pinang.jpeg
      //
      // becomes:
      //
      // Pulau_Pinang.jpeg
      // -------------------------------------------------------------

      final bucketPrefix =
          '$_postcardBucket/';

      if (storagePath.startsWith(
        bucketPrefix,
      )) {
        storagePath =
            storagePath.substring(
              bucketPrefix.length,
            );
      }

      // -------------------------------------------------------------
      // Compatibility fix for the OLD database value.
      //
      // Old:
      // penang_postcard.jpeg
      //
      // Actual Storage:
      // Pulau_Pinang.jpeg
      //
      // -------------------------------------------------------------

      if (_normalize(storagePath) ==
          'penang_postcard.jpeg') {
        storagePath =
        'Pulau_Pinang.jpeg';

        debugPrint(
          'POSTCARD IMAGE: '
              'Converted old Penang filename '
              'to Pulau_Pinang.jpeg',
        );
      }

      final publicUrl =
      _supabase.storage
          .from(_postcardBucket)
          .getPublicUrl(
        storagePath,
      );

      debugPrint(
        'POSTCARD IMAGE PATH: '
            '$storagePath',
      );

      debugPrint(
        'POSTCARD IMAGE URL: '
            '$publicUrl',
      );

      return publicUrl;
    } catch (e) {
      debugPrint(
        'POSTCARD IMAGE URL ERROR: $e',
      );

      return '';
    }
  }

  // ==================================================================
  // LEVEL
  // ==================================================================

  int get _level {
    return (_xp ~/ 500) + 1;
  }

  int get _xpIntoLevel {
    return _xp % 500;
  }

  double get _levelProgress {
    final value =
        _xpIntoLevel / 500;

    if (value < 0) {
      return 0;
    }

    if (value > 1) {
      return 1;
    }

    return value;
  }

  // ==================================================================
  // STAMPS
  // ==================================================================

  List<Map<String, dynamic>>
  get _uniqueStampPlaces {
    final Map<String,
        Map<String, dynamic>>
    byPlace = {};

    for (final checkin
    in _allCheckins.reversed) {
      final place =
      _asMap(
        checkin['places'],
      );

      if (place == null) {
        continue;
      }

      final placeId =
          place['id']
              ?.toString()
              .trim() ??
              '';

      if (placeId.isEmpty) {
        continue;
      }

      byPlace[placeId] =
          checkin;
    }

    final list =
    byPlace.values.toList();

    list.sort((a, b) {
      final aDate =
          a['checked_in_at']
              ?.toString() ??
              '';

      final bDate =
          b['checked_in_at']
              ?.toString() ??
              '';

      return bDate.compareTo(
        aDate,
      );
    });

    return list;
  }

  // ==================================================================
  // BUILD
  // ==================================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    if (_loading) {
      return Scaffold(
        backgroundColor:
        MalaysiaGoColors.softBlue,
        appBar: AppBar(
          title: const Text(
            'My Travel Passport',
            style: TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 18,
              color:
              MalaysiaGoColors.navy,
            ),
          ),
          backgroundColor:
          MalaysiaGoColors.softBlue,
          foregroundColor:
          MalaysiaGoColors.navy,
          elevation: 0,
        ),
        body: const Center(
          child:
          CircularProgressIndicator(
            color:
            MalaysiaGoColors
                .primaryBlue,
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor:
        MalaysiaGoColors.softBlue,
        appBar: AppBar(
          title: const Text(
            'My Travel Passport',
            style: TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 18,
              color:
              MalaysiaGoColors.navy,
            ),
          ),
          backgroundColor:
          MalaysiaGoColors.softBlue,
          foregroundColor:
          MalaysiaGoColors.navy,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding:
            const EdgeInsets.all(
              24,
            ),
            child: Column(
              mainAxisAlignment:
              MainAxisAlignment
                  .center,
              children: [
                const Icon(
                  Icons
                      .travel_explore_rounded,
                  size: 54,
                  color:
                  MalaysiaGoColors
                      .greyText,
                ),
                const SizedBox(
                  height: 16,
                ),
                const Text(
                  'Unable to load your passport',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 17,
                    color:
                    MalaysiaGoColors
                        .navy,
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                Text(
                  _error!,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    MalaysiaGoColors
                        .greyText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                ElevatedButton(
                  onPressed:
                  _loadPassport,
                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    MalaysiaGoColors
                        .primaryBlue,
                    foregroundColor:
                    Colors.white,
                  ),
                  child:
                  const Text(
                    'Try Again',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor:
      MalaysiaGoColors.softBlue,
      appBar: AppBar(
        title: const Text(
          'My Travel Passport',
          style: TextStyle(
            fontWeight:
            FontWeight.w800,
            fontSize: 18,
            color:
            MalaysiaGoColors.navy,
          ),
        ),
        backgroundColor:
        MalaysiaGoColors.softBlue,
        foregroundColor:
        MalaysiaGoColors.navy,
        elevation: 0,
        centerTitle: false,
      ),
      body: RefreshIndicator(
        color:
        MalaysiaGoColors
            .primaryBlue,
        onRefresh:
        _loadPassport,
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            20,
            4,
            20,
            30,
          ),
          children: [
            _buildProfileCard(),

            const SizedBox(
              height: 16,
            ),

            _buildStats(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Recently Visited',
              'Your verified tourism check-ins',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildRecentlyVisited(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Travel Stamps',
              'One stamp per place you\'ve checked into',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildPassportStamps(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Travel Map',
              'Where you\'ve recently checked in',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildTravelMap(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Achievements',
              'Your tourism milestones',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildAchievements(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Badges',
              'Badges you have unlocked',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildBadges(),

            const SizedBox(
              height: 22,
            ),

            _buildSectionTitle(
              'Collected Postcards',
              'Postcards automatically collected from your travels',
            ),

            const SizedBox(
              height: 10,
            ),

            _buildPostcards(),

            const SizedBox(
              height: 30,
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================================
  // PROFILE CARD
  // ==================================================================

  Widget _buildProfileCard() {
    return SoftCard(
      padding:
      const EdgeInsets.all(16),
      child: Row(
        children: [
          ClipRRect(
            borderRadius:
            BorderRadius.circular(
              30,
            ),
            child:
            _avatarUrl != null &&
                _avatarUrl!.isNotEmpty
                ? Image.network(
              _avatarUrl!,
              width: 58,
              height: 58,
              fit: BoxFit.cover,
              errorBuilder:
                  (_, __, ___) {
                return const MascotAvatar(
                  radius: 29,
                );
              },
            )
                : const MascotAvatar(
              radius: 29,
            ),
          ),
          const SizedBox(
            width: 14,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  _userName,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 16,
                    color:
                    MalaysiaGoColors
                        .navy,
                  ),
                ),
                const SizedBox(
                  height: 2,
                ),
                Text(
                  _userRole,
                  style:
                  const TextStyle(
                    color:
                    MalaysiaGoColors
                        .greyText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color:
                      MalaysiaGoColors
                          .goldDark,
                      size: 15,
                    ),
                    const SizedBox(
                      width: 4,
                    ),
                    Text(
                      '$_xp XP',
                      style:
                      const TextStyle(
                        color:
                        MalaysiaGoColors
                            .goldDark,
                        fontWeight:
                        FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Text(
                      'Level $_level',
                      style:
                      const TextStyle(
                        color:
                        MalaysiaGoColors
                            .primaryBlue,
                        fontWeight:
                        FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 7,
                ),
                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                  child:
                  LinearProgressIndicator(
                    value:
                    _levelProgress,
                    minHeight: 5,
                    backgroundColor:
                    MalaysiaGoColors
                        .cardBorder,
                    color:
                    MalaysiaGoColors
                        .primaryBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  const DigitalTravelPassportPage(),
                ),
              );

              if (mounted) {
                await _loadPassport();
              }
            },
            child: Container(
              width: 58,
              height: 76,
              decoration:
              BoxDecoration(
                gradient:
                MalaysiaGoColors
                    .heroGradient,
                borderRadius:
                BorderRadius.circular(
                  10,
                ),
                border: Border.all(
                  color:
                  MalaysiaGoColors
                      .yellow,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                    MalaysiaGoColors
                        .deepBlue
                        .withOpacity(
                      0.25,
                    ),
                    blurRadius: 10,
                    offset:
                    const Offset(
                      3,
                      4,
                    ),
                  ),
                ],
              ),
              child: Stack(
                alignment:
                Alignment.center,
                children: [
                  Positioned(
                    top: 13,
                    child: Container(
                      width: 27,
                      height: 27,
                      decoration:
                      BoxDecoration(
                        shape:
                        BoxShape.circle,
                        border:
                        Border.all(
                          color:
                          MalaysiaGoColors
                              .yellow,
                          width: 1.5,
                        ),
                      ),
                      child:
                      const Icon(
                        Icons
                            .language_rounded,
                        color:
                        MalaysiaGoColors
                            .yellow,
                        size: 16,
                      ),
                    ),
                  ),
                  const Positioned(
                    bottom: 12,
                    child: Text(
                      'MY',
                      style:
                      TextStyle(
                        color:
                        Colors.white,
                        fontSize: 10,
                        fontWeight:
                        FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================================
  // STATISTICS
  // ==================================================================

  Widget _buildStats() {
    return Row(
      children: [
        Expanded(
          child:
          _buildPassportStat(
            'Attractions',
            '$_visitedAttractions',
            'Visited',
            MalaysiaGoColors
                .primaryBlue,
          ),
        ),
        const SizedBox(
          width: 7,
        ),
        Expanded(
          child:
          _buildPassportStat(
            'Trails',
            '$_completedTrails',
            'Completed',
            MalaysiaGoColors.green,
          ),
        ),
        const SizedBox(
          width: 7,
        ),
        Expanded(
          child:
          _buildPassportStat(
            'States',
            '$_visitedStates',
            'Visited',
            MalaysiaGoColors.yellow,
          ),
        ),
        const SizedBox(
          width: 7,
        ),
        Expanded(
          child:
          _buildPassportStat(
            'Badges',
            '$_unlockedBadges',
            'Unlocked',
            MalaysiaGoColors.deepBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildPassportStat(
      String topLabel,
      String value,
      String bottomLabel,
      Color accent,
      ) {
    return SoftCard(
      padding:
      const EdgeInsets.symmetric(
        vertical: 12,
        horizontal: 2,
      ),
      child: Column(
        children: [
          Text(
            topLabel,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              fontSize: 9,
              color:
              MalaysiaGoColors
                  .greyText,
            ),
          ),
          const SizedBox(
            height: 4,
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 18,
              color: accent,
            ),
          ),
          const SizedBox(
            height: 2,
          ),
          Text(
            bottomLabel,
            style:
            const TextStyle(
              fontSize: 9,
              color:
              MalaysiaGoColors
                  .greyText,
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================================
  // SECTION TITLE
  // ==================================================================

  Widget _buildSectionTitle(
      String title,
      String subtitle,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style:
          const TextStyle(
            fontWeight:
            FontWeight.w800,
            fontSize: 15,
            color:
            MalaysiaGoColors.navy,
          ),
        ),
        const SizedBox(
          height: 2,
        ),
        Text(
          subtitle,
          style:
          const TextStyle(
            fontSize: 11,
            color:
            MalaysiaGoColors
                .greyText,
          ),
        ),
      ],
    );
  }

  // ==================================================================
  // RECENTLY VISITED
  // ==================================================================

  Widget _buildRecentlyVisited() {
    if (_recentVisits.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.location_off_rounded,
        title:
        'No verified visits yet',
        message:
        'Your completed check-ins will appear here.',
      );
    }

    return SizedBox(
      height: 170,
      child: ListView.builder(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        _recentVisits.length,
        itemBuilder:
            (context, index) {
          final checkin =
          _recentVisits[index];

          final place =
          _asMap(
            checkin['places'],
          );

          final title =
              place?['name']
                  ?.toString() ??
                  'Unknown Place';

          final city =
              place?['city']
                  ?.toString() ??
                  '';

          final state =
              place?['state']
                  ?.toString() ??
                  '';

          final rawImage =
              place?['image_path'] ??
                  place?['image_url'];

          final image =
          _placeImageUrl(
            rawImage,
          );

          final xpAwarded =
          _toInt(
            checkin['xp_awarded'],
          );

          return Container(
            width: 145,
            margin: EdgeInsets.only(
              right:
              index ==
                  _recentVisits
                      .length -
                      1
                  ? 0
                  : 10,
            ),
            decoration:
            BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(
                16,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black
                      .withOpacity(
                    0.04,
                  ),
                  blurRadius: 10,
                  offset:
                  const Offset(
                    0,
                    4,
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius:
                  const BorderRadius
                      .vertical(
                    top:
                    Radius.circular(
                      16,
                    ),
                  ),
                  child: SizedBox(
                    height: 88,
                    width:
                    double.infinity,
                    child:
                    image.isNotEmpty
                        ? Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (_, __, ___) {
                        return _placePlaceholder();
                      },
                    )
                        : _placePlaceholder(),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding:
                    const EdgeInsets
                        .all(
                      9,
                    ),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            fontWeight:
                            FontWeight
                                .w800,
                            fontSize: 11,
                            color:
                            MalaysiaGoColors
                                .navy,
                          ),
                        ),
                        const SizedBox(
                          height: 2,
                        ),
                        Text(
                          '$city${state.isNotEmpty ? ', $state' : ''}',
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            fontSize: 9,
                            color:
                            MalaysiaGoColors
                                .greyText,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            const Icon(
                              Icons
                                  .verified_rounded,
                              size: 12,
                              color:
                              MalaysiaGoColors
                                  .green,
                            ),
                            const SizedBox(
                              width: 3,
                            ),
                            const Text(
                              'Verified',
                              style:
                              TextStyle(
                                fontSize: 9,
                                fontWeight:
                                FontWeight
                                    .w700,
                                color:
                                MalaysiaGoColors
                                    .green,
                              ),
                            ),
                            const Spacer(),
                            if (xpAwarded >
                                0)
                              Text(
                                '+$xpAwarded XP',
                                style:
                                const TextStyle(
                                  fontSize:
                                  8,
                                  fontWeight:
                                  FontWeight
                                      .w800,
                                  color:
                                  MalaysiaGoColors
                                      .goldDark,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==================================================================
  // PLACE IMAGE
  // ==================================================================

  String _placeImageUrl(
      dynamic image,
      ) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '';
    }

    if (value.startsWith(
      'http://',
    ) ||
        value.startsWith(
          'https://',
        )) {
      return value;
    }

    return value;
  }

  Widget _placePlaceholder() {
    return Container(
      color:
      MalaysiaGoColors.softBlue,
      child: const Center(
        child: Icon(
          Icons.photo_rounded,
          color:
          MalaysiaGoColors
              .primaryBlue,
          size: 28,
        ),
      ),
    );
  }

  // ==================================================================
  // TRAVEL STAMPS
  // ==================================================================

  Widget _buildPassportStamps() {
    final stamps =
        _uniqueStampPlaces;

    if (stamps.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.local_activity_outlined,
        title:
        'No stamps yet',
        message:
        'Check in at a place to unlock your first passport stamp.',
      );
    }

    return SizedBox(
      height: 128,
      child: ListView.builder(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        stamps.length,
        itemBuilder:
            (context, index) {
          final checkin =
          stamps[index];

          final place =
          _asMap(
            checkin['places'],
          );

          final name =
              place?['name']
                  ?.toString() ??
                  'Visited Place';

          final rawDate =
          checkin['checked_in_at']
              ?.toString();

          final dateLabel =
          _formatStampDate(
            rawDate,
          );

          return Container(
            width: 108,
            margin: EdgeInsets.only(
              right:
              index ==
                  stamps.length -
                      1
                  ? 0
                  : 10,
            ),
            child: Transform.rotate(
              angle:
              (index.isEven
                  ? -1
                  : 1) *
                  0.05,
              child: Container(
                padding:
                const EdgeInsets
                    .all(
                  10,
                ),
                decoration:
                BoxDecoration(
                  color:
                  MalaysiaGoColors
                      .greenSoft,
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                  border:
                  Border.all(
                    color:
                    MalaysiaGoColors
                        .green
                        .withOpacity(
                      0.55,
                    ),
                    width: 1.6,
                  ),
                ),
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    const Icon(
                      Icons
                          .travel_explore_rounded,
                      color:
                      MalaysiaGoColors
                          .green,
                      size: 26,
                    ),
                    const SizedBox(
                      height: 6,
                    ),
                    Text(
                      name,
                      maxLines: 2,
                      textAlign:
                      TextAlign.center,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        fontWeight:
                        FontWeight.w800,
                        fontSize: 10.5,
                        color:
                        MalaysiaGoColors
                            .green,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      dateLabel,
                      style:
                      const TextStyle(
                        fontSize: 8.5,
                        fontWeight:
                        FontWeight.w700,
                        color:
                        MalaysiaGoColors
                            .green,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatStampDate(
      String? raw,
      ) {
    if (raw == null ||
        raw.isEmpty) {
      return '';
    }

    final parsed =
    DateTime.tryParse(raw);

    if (parsed == null) {
      return '';
    }

    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];

    return '${months[parsed.month - 1]} ${parsed.day}';
  }

  // ==================================================================
  // TRAVEL MAP
  // ==================================================================

  Widget _buildTravelMap() {
    final List<Marker> markers =
    [];

    final Set<String>
    addedPlaceIds = {};

    for (final checkin
    in _allCheckins) {
      try {
        final place =
        _asMap(
          checkin['places'],
        );

        if (place == null) {
          continue;
        }

        final placeId =
            place['id']
                ?.toString()
                .trim() ??
                '';

        if (placeId.isNotEmpty &&
            addedPlaceIds.contains(
              placeId,
            )) {
          continue;
        }

        final latitude =
        _toDouble(
          place['latitude'],
        );

        final longitude =
        _toDouble(
          place['longitude'],
        );

        if (latitude == null ||
            longitude == null) {
          continue;
        }

        if (latitude < -90 ||
            latitude > 90 ||
            longitude < -180 ||
            longitude > 180) {
          continue;
        }

        final placeName =
        place['name']
            ?.toString()
            .trim();

        final safePlaceName =
        placeName != null &&
            placeName.isNotEmpty
            ? placeName
            : 'Visited Place';

        if (placeId.isNotEmpty) {
          addedPlaceIds.add(
            placeId,
          );
        }

        markers.add(
          Marker(
            point: LatLng(
              latitude,
              longitude,
            ),
            width: 55,
            height: 70,
            child:
            GestureDetector(
              onTap: () {
                _showPlaceNavigation(
                  placeName:
                  safePlaceName,
                  latitude:
                  latitude,
                  longitude:
                  longitude,
                );
              },
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration:
                    BoxDecoration(
                      color:
                      MalaysiaGoColors
                          .primaryBlue,
                      shape:
                      BoxShape.circle,
                      border:
                      Border.all(
                        color:
                        Colors.white,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors
                              .black
                              .withOpacity(
                            0.22,
                          ),
                          blurRadius: 6,
                          offset:
                          const Offset(
                            0,
                            3,
                          ),
                        ),
                      ],
                    ),
                    child:
                    const Icon(
                      Icons
                          .location_on_rounded,
                      color:
                      Colors.white,
                      size: 23,
                    ),
                  ),
                  Container(
                    width: 3,
                    height: 8,
                    color:
                    MalaysiaGoColors
                        .primaryBlue,
                  ),
                ],
              ),
            ),
          ),
        );
      } catch (e) {
        debugPrint(
          'MAP MARKER ERROR: $e',
        );
      }
    }

    final LatLng initialCenter =
    markers.isNotEmpty
        ? markers.first.point
        : const LatLng(
      4.2105,
      101.9758,
    );

    final double initialZoom =
    markers.isNotEmpty
        ? 11
        : 5.4;

    return SoftCard(
      padding:
      EdgeInsets.zero,
      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(
          16,
        ),
        child: SizedBox(
          height: 270,
          child: Stack(
            children: [
              FlutterMap(
                options:
                MapOptions(
                  initialCenter:
                  initialCenter,
                  initialZoom:
                  initialZoom,
                  minZoom: 3,
                  maxZoom: 19,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName:
                    'com.example.malaysia_go_application',
                  ),
                  MarkerLayer(
                    markers:
                    markers,
                  ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        'OpenStreetMap contributors',
                        onTap: () {
                          launchUrl(
                            Uri.parse(
                              'https://www.openstreetmap.org/copyright',
                            ),
                            mode:
                            LaunchMode
                                .externalApplication,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration:
                  BoxDecoration(
                    color: Colors.white
                        .withOpacity(
                      0.94,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      10,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors
                            .black
                            .withOpacity(
                          0.10,
                        ),
                        blurRadius: 8,
                        offset:
                        const Offset(
                          0,
                          2,
                        ),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons
                            .location_on_rounded,
                        color:
                        MalaysiaGoColors
                            .primaryBlue,
                        size: 14,
                      ),
                      const SizedBox(
                        width: 4,
                      ),
                      Text(
                        '${markers.length} '
                            '${markers.length == 1 ? 'place' : 'places'} visited',
                        style:
                        const TextStyle(
                          fontSize: 10,
                          fontWeight:
                          FontWeight.w700,
                          color:
                          MalaysiaGoColors
                              .navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (markers.isEmpty)
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration:
                    BoxDecoration(
                      color: Colors.white
                          .withOpacity(
                        0.94,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        10,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors
                              .black
                              .withOpacity(
                            0.08,
                          ),
                          blurRadius: 8,
                          offset:
                          const Offset(
                            0,
                            2,
                          ),
                        ),
                      ],
                    ),
                    child:
                    const Row(
                      children: [
                        Icon(
                          Icons
                              .map_outlined,
                          size: 17,
                          color:
                          MalaysiaGoColors
                              .primaryBlue,
                        ),
                        SizedBox(
                          width: 7,
                        ),
                        Expanded(
                          child:
                          Text(
                            'No verified locations to display yet.',
                            style:
                            TextStyle(
                              fontSize: 10,
                              fontWeight:
                              FontWeight
                                  .w700,
                              color:
                              MalaysiaGoColors
                                  .navy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================================================================
  // NAVIGATION
  // ==================================================================

  void _showPlaceNavigation({
    required String placeName,
    required double latitude,
    required double longitude,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor:
      Colors.white,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top: Radius.circular(
            24,
          ),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(
              20,
              18,
              20,
              24,
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration:
                      BoxDecoration(
                        color:
                        MalaysiaGoColors
                            .softBlue,
                        borderRadius:
                        BorderRadius
                            .circular(
                          14,
                        ),
                      ),
                      child:
                      const Icon(
                        Icons
                            .location_on_rounded,
                        color:
                        MalaysiaGoColors
                            .primaryBlue,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    Expanded(
                      child: Text(
                        placeName,
                        maxLines: 2,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          fontWeight:
                          FontWeight.w800,
                          fontSize: 16,
                          color:
                          MalaysiaGoColors
                              .navy,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 20,
                ),
                SizedBox(
                  width:
                  double.infinity,
                  child:
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );

                      _openGoogleNavigation(
                        latitude:
                        latitude,
                        longitude:
                        longitude,
                      );
                    },
                    icon:
                    const Icon(
                      Icons
                          .navigation_rounded,
                    ),
                    label:
                    const Text(
                      'Navigate to this place',
                    ),
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      MalaysiaGoColors
                          .primaryBlue,
                      foregroundColor:
                      Colors.white,
                      padding:
                      const EdgeInsets
                          .symmetric(
                        vertical: 14,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          14,
                        ),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                SizedBox(
                  width:
                  double.infinity,
                  child:
                  TextButton(
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );
                    },
                    child:
                    const Text(
                      'Cancel',
                      style:
                      TextStyle(
                        color:
                        MalaysiaGoColors
                            .greyText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void>
  _openGoogleNavigation({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
          '&destination=$latitude,$longitude'
          '&travelmode=driving',
    );

    try {
      final launched =
      await launchUrl(
        uri,
        mode:
        LaunchMode
            .externalApplication,
      );

      if (!launched &&
          mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open Google Maps.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint(
        'GOOGLE MAPS ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open Google Maps.',
          ),
        ),
      );
    }
  }

  // ==================================================================
  // BADGES
  // ==================================================================
// ==================================================================
// BADGES
// ==================================================================

  Widget _buildBadges() {
    if (_badges.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildEmptyCard(
            icon: Icons.military_tech_outlined,
            title: 'No badges unlocked',
            message:
            'Earn enough XP to unlock the badges created by the admin.',
          ),

          const SizedBox(height: 10),

          // ----------------------------------------------------------
          // SEE ALL BADGES
          // ----------------------------------------------------------

          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AllBadgesPage(),
                  ),
                );

                if (mounted) {
                  await _loadPassport();
                }
              },
              icon: const Icon(
                Icons.arrow_forward_rounded,
                size: 16,
              ),
              label: const Text(
                'See All Badges',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor:
                MalaysiaGoColors.primaryBlue,
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ============================================================
        // UNLOCKED BADGES PREVIEW
        // ============================================================

        SizedBox(
          height: 170,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,

            // Show only the first 6 unlocked badges in Passport Gallery.
            itemCount: _badges.length > 6
                ? 6
                : _badges.length,

            itemBuilder: (context, index) {
              final badge = _badges[index];

              final name =
                  badge['name']?.toString() ?? 'Badge';

              final description =
                  badge['description']?.toString() ?? '';

              final iconName =
                  badge['icon_name']?.toString() ?? 'medal';

              final requiredXp =
              _toInt(badge['xp_required']);

              final imageUrl =
              _badgeImageUrl(
                badge['image_url'],
              );

              return Container(
                width: 150,
                margin: EdgeInsets.only(
                  right: index ==
                      (_badges.length > 6
                          ? 6
                          : _badges.length) -
                          1
                      ? 0
                      : 10,
                ),
                padding:
                const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color:
                      Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset:
                      const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    // ------------------------------------------------
                    // BADGE IMAGE
                    // ------------------------------------------------

                    Container(
                      width: 55,
                      height: 55,
                      decoration:
                      const BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                        MalaysiaGoColors.goldSoft,
                      ),
                      child: imageUrl.isNotEmpty
                          ? ClipOval(
                        child: Image.network(
                          imageUrl,
                          width: 55,
                          height: 55,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (_, __, ___) {
                            return const Icon(
                              Icons
                                  .military_tech_rounded,
                              color:
                              MalaysiaGoColors
                                  .goldDark,
                              size: 29,
                            );
                          },
                        ),
                      )
                          : Icon(
                        _getBadgeIcon(
                          iconName,
                        ),
                        color:
                        MalaysiaGoColors
                            .goldDark,
                        size: 29,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ------------------------------------------------
                    // BADGE NAME
                    // ------------------------------------------------

                    Text(
                      name,
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      textAlign:
                      TextAlign.center,
                      style: const TextStyle(
                        fontWeight:
                        FontWeight.w800,
                        fontSize: 11,
                        color:
                        MalaysiaGoColors.navy,
                      ),
                    ),

                    const SizedBox(height: 3),

                    // ------------------------------------------------
                    // DESCRIPTION
                    // ------------------------------------------------

                    if (description.isNotEmpty)
                      Text(
                        description,
                        maxLines: 2,
                        overflow:
                        TextOverflow.ellipsis,
                        textAlign:
                        TextAlign.center,
                        style: const TextStyle(
                          fontSize: 9,
                          color:
                          MalaysiaGoColors
                              .greyText,
                        ),
                      ),

                    const SizedBox(height: 4),

                    // ------------------------------------------------
                    // XP
                    // ------------------------------------------------

                    Text(
                      '$requiredXp XP',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight:
                        FontWeight.w800,
                        color:
                        MalaysiaGoColors
                            .goldDark,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 10),

        // ============================================================
        // SEE ALL BADGES
        // ============================================================

        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  const AllBadgesPage(),
                ),
              );

              // Refresh Passport Gallery when user
              // comes back from All Badges page.
              if (mounted) {
                await _loadPassport();
              }
            },
            icon: const Icon(
              Icons.arrow_forward_rounded,
              size: 16,
            ),
            label: const Text(
              'See All Badges',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor:
              MalaysiaGoColors.primaryBlue,
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }

  IconData _getBadgeIcon(
      String iconName,
      ) {
    switch (
    iconName.toLowerCase()) {
      case 'star':
        return Icons.star_rounded;

      case 'trophy':
        return Icons
            .emoji_events_rounded;

      case 'location':
      case 'location_on':
        return Icons
            .location_on_rounded;

      case 'map':
        return Icons.map_rounded;

      case 'explore':
        return Icons
            .explore_rounded;

      case 'flag':
        return Icons.flag_rounded;

      case 'travel':
        return Icons
            .flight_takeoff_rounded;

      case 'camera':
        return Icons
            .camera_alt_rounded;

      case 'heart':
        return Icons
            .favorite_rounded;

      case 'bolt':
        return Icons.bolt_rounded;

      case 'award':
        return Icons
            .workspace_premium_rounded;

      case 'tourist':
        return Icons.tour_rounded;

      case 'medal':
      default:
        return Icons
            .military_tech_rounded;
    }
  }

  // ==================================================================
  // ACHIEVEMENTS
  // ==================================================================

  Widget _buildAchievements() {
    if (_achievements.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.emoji_events_outlined,
        title:
        'No achievements yet',
        message:
        'Complete tourism activities to unlock achievements.',
      );
    }

    return Column(
      children:
      _achievements.take(5).map(
            (
            achievementRecord,
            ) {
          final achievement =
          _asMap(
            achievementRecord[
            'achievements'],
          );

          final title =
              achievement?[
              'title']
                  ?.toString() ??
                  'Achievement';

          final description =
              achievement?[
              'description']
                  ?.toString() ??
                  '';

          final rewardXp =
          _toInt(
            achievement?[
            'reward_xp'],
          );

          return Container(
            margin:
            const EdgeInsets
                .only(
              bottom: 9,
            ),
            padding:
            const EdgeInsets.all(
              13,
            ),
            decoration:
            BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(
                14,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(
                    0.035,
                  ),
                  blurRadius: 8,
                  offset:
                  const Offset(
                    0,
                    3,
                  ),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration:
                  const BoxDecoration(
                    color:
                    MalaysiaGoColors
                        .goldSoft,
                    shape:
                    BoxShape.circle,
                  ),
                  child:
                  const Icon(
                    Icons
                        .emoji_events_rounded,
                    color:
                    MalaysiaGoColors
                        .goldDark,
                    size: 23,
                  ),
                ),
                const SizedBox(
                  width: 12,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        title,
                        style:
                        const TextStyle(
                          fontWeight:
                          FontWeight
                              .w800,
                          fontSize: 12,
                          color:
                          MalaysiaGoColors
                              .navy,
                        ),
                      ),
                      if (description
                          .isNotEmpty)
                        Padding(
                          padding:
                          const EdgeInsets
                              .only(
                            top: 3,
                          ),
                          child:
                          Text(
                            description,
                            maxLines: 2,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              fontSize:
                              10,
                              color:
                              MalaysiaGoColors
                                  .greyText,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (rewardXp > 0)
                  Text(
                    '+$rewardXp XP',
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight
                          .w800,
                      fontSize: 10,
                      color:
                      MalaysiaGoColors
                          .goldDark,
                    ),
                  ),
              ],
            ),
          );
        },
      ).toList(),
    );
  }

  // ==================================================================
  // POSTCARDS
  // ==================================================================

  Widget _buildPostcards() {
    final unlocked =
        _unlockedPostcards;

    if (unlocked.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.photo_album_outlined,
        title:
        'No postcards collected',
        message:
        'Check in at a tourism place to automatically unlock the postcard for that state.',
      );
    }

    return SizedBox(
      height: 175,
      child: ListView.builder(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        unlocked.length,
        itemBuilder:
            (context, index) {
          final postcard =
          unlocked[index];

          final title =
              postcard['title']
                  ?.toString() ??
                  'Travel Postcard';

          final location =
              postcard['location']
                  ?.toString() ??
                  '';

          final image =
          _postcardImageUrl(
            postcard['image_url'],
          );

          debugPrint(
            'DISPLAYING POSTCARD: '
                '$title',
          );

          debugPrint(
            'DISPLAY IMAGE: '
                '$image',
          );

          return Container(
            width: 180,
            margin: EdgeInsets.only(
              right:
              index ==
                  unlocked.length -
                      1
                  ? 0
                  : 10,
            ),
            decoration:
            BoxDecoration(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(
                    0.05,
                  ),
                  blurRadius: 10,
                  offset:
                  const Offset(
                    0,
                    4,
                  ),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              child: Stack(
                children: [
                  // ==================================================
                  // POSTCARD IMAGE
                  // ==================================================

                  Positioned.fill(
                    child:
                    image.isNotEmpty
                        ? Image.network(
                      image,
                      fit:
                      BoxFit.cover,
                      loadingBuilder:
                          (
                          context,
                          child,
                          loadingProgress,
                          ) {
                        if (loadingProgress ==
                            null) {
                          debugPrint(
                            'POSTCARD IMAGE LOADED: '
                                '$image',
                          );

                          return child;
                        }

                        return Container(
                          decoration:
                          const BoxDecoration(
                            gradient:
                            MalaysiaGoColors
                                .heroGradient,
                          ),
                          child:
                          const Center(
                            child:
                            CircularProgressIndicator(
                              color:
                              Colors.white,
                              strokeWidth:
                              2,
                            ),
                          ),
                        );
                      },
                      errorBuilder:
                          (
                          context,
                          error,
                          stackTrace,
                          ) {
                        debugPrint(
                          '================================================',
                        );

                        debugPrint(
                          'POSTCARD IMAGE FAILED',
                        );

                        debugPrint(
                          'URL: $image',
                        );

                        debugPrint(
                          'ERROR: $error',
                        );

                        debugPrint(
                          'STACK: $stackTrace',
                        );

                        debugPrint(
                          '================================================',
                        );

                        return _postcardPlaceholder();
                      },
                    )
                        : _postcardPlaceholder(),
                  ),

                  // ==================================================
                  // DARK GRADIENT
                  // ==================================================

                  Positioned.fill(
                    child:
                    DecoratedBox(
                      decoration:
                      BoxDecoration(
                        gradient:
                        LinearGradient(
                          begin:
                          Alignment
                              .topCenter,
                          end:
                          Alignment
                              .bottomCenter,
                          colors: [
                            Colors
                                .transparent,
                            Colors.black
                                .withOpacity(
                              0.78,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ==================================================
                  // TITLE
                  // ==================================================

                  Positioned(
                    left: 11,
                    right: 11,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            color:
                            Colors.white,
                            fontWeight:
                            FontWeight
                                .w900,
                            fontSize: 13,
                          ),
                        ),
                        if (location
                            .isNotEmpty)
                          Padding(
                            padding:
                            const EdgeInsets
                                .only(
                              top: 3,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons
                                      .location_on_rounded,
                                  color:
                                  Colors.white70,
                                  size: 11,
                                ),
                                const SizedBox(
                                  width: 3,
                                ),
                                Expanded(
                                  child:
                                  Text(
                                    location,
                                    maxLines:
                                    1,
                                    overflow:
                                    TextOverflow
                                        .ellipsis,
                                    style:
                                    const TextStyle(
                                      color:
                                      Colors
                                          .white70,
                                      fontWeight:
                                      FontWeight
                                          .w600,
                                      fontSize:
                                      10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  // ==================================================
                  // UNLOCKED BADGE
                  // ==================================================

                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration:
                      BoxDecoration(
                        color: Colors.white
                            .withOpacity(
                          0.92,
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),
                      child:
                      const Row(
                        mainAxisSize:
                        MainAxisSize
                            .min,
                        children: [
                          Icon(
                            Icons
                                .check_circle_rounded,
                            size: 11,
                            color:
                            MalaysiaGoColors
                                .green,
                          ),
                          SizedBox(
                            width: 3,
                          ),
                          Text(
                            'UNLOCKED',
                            style:
                            TextStyle(
                              fontSize:
                              7,
                              fontWeight:
                              FontWeight
                                  .w900,
                              color:
                              MalaysiaGoColors
                                  .green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _postcardPlaceholder() {
    return Container(
      decoration:
      const BoxDecoration(
        gradient:
        MalaysiaGoColors
            .heroGradient,
      ),
      child: const Center(
        child: Icon(
          Icons.photo_rounded,
          color:
          Colors.white70,
          size: 40,
        ),
      ),
    );
  }

  // ==================================================================
  // EMPTY CARD
  // ==================================================================

  Widget _buildEmptyCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(
        22,
      ),
      decoration:
      BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          16,
        ),
        border: Border.all(
          color:
          MalaysiaGoColors
              .cardBorder,
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 34,
            color:
            MalaysiaGoColors
                .greyText,
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            title,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 12,
              color:
              MalaysiaGoColors.navy,
            ),
          ),
          const SizedBox(
            height: 4,
          ),
          Text(
            message,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              fontSize: 10,
              color:
              MalaysiaGoColors
                  .greyText,
            ),
          ),
        ],
      ),
    );
  }
}