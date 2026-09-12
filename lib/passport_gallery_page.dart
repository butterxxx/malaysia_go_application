import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'digital_passport.dart';
import 'app_theme.dart';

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

  static const String _badgeBucket = 'Badges';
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
        throw Exception('No logged-in user found.');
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
          ? avatar
          : null;

      _xp = _toInt(profileResponse['xp']);

      // ==============================================================
      // 2. VERIFIED CHECK-INS
      // ==============================================================

      try {
        final checkinResponse = await _supabase
            .from('trip_checkins')
            .select('''
              id,
              checked_in_at,
              is_verified,
              distance_from_place_m,
              itinerary_items (
                id,
                place_id,
                places (
                  id,
                  name,
                  city,
                  state,
                  address,
                  image_path,
                  latitude,
                  longitude
                )
              )
            ''')
            .eq('user_id', userId)
            .eq('is_verified', true)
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
          Map<String, dynamic>.from(item),
        )
            .toList();

        _recentVisits =
            _allCheckins.take(6).toList();

        _visitedAttractions =
            _allCheckins.length;

        final Set<String> states = {};

        for (final checkin in _allCheckins) {
          final itineraryItem =
          _asMap(
            checkin['itinerary_items'],
          );

          final place =
          _asMap(
            itineraryItem?['places'],
          );

          final state =
          place?['state']
              ?.toString()
              .trim();

          if (state != null &&
              state.isNotEmpty) {
            states.add(state);
          }
        }

        _visitedStates = states.length;
      } catch (e) {
        debugPrint('CHECKINS ERROR: $e');

        _allCheckins = [];
        _recentVisits = [];
        _visitedAttractions = 0;
        _visitedStates = 0;
      }

      // ==============================================================
      // 3. BADGES
      // ==============================================================

      try {
        final badgeResponse = await _supabase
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

        _badges = allBadges.where((badge) {
          final requiredXp =
          _toInt(
            badge['xp_required'],
          );

          return _xp >= requiredXp;
        }).toList();

        _unlockedBadges =
            _badges.length;
      } catch (e) {
        debugPrint('BADGES ERROR: $e');

        _badges = [];
        _unlockedBadges = 0;
      }

      // ==============================================================
      // 4. ACHIEVEMENTS
      // ==============================================================

      try {
        final achievementResponse =
        await _supabase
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
            .eq('user_id', userId)
            .order(
          'unlocked_at',
          ascending: false,
        );

        _achievements =
            (achievementResponse as List)
                .whereType<Map>()
                .map(
                  (item) =>
              Map<String, dynamic>.from(
                item,
              ),
            )
                .toList();
      } catch (e) {
        debugPrint(
          'ACHIEVEMENTS ERROR - optional table may not exist: $e',
        );

        _achievements = [];
      }

      // ==============================================================
      // 5. COLLECTED POSTCARDS
      // ==============================================================

      try {
        final postcardResponse =
        await _supabase
            .from('reward_redemptions')
            .select('''
                  id,
                  status,
                  redeemed_at,
                  postcard_id,
                  postcards (
                    id,
                    title,
                    location,
                    image_url,
                    points_required,
                    created_at
                  )
                ''')
            .eq('user_id', userId)
            .not(
          'postcard_id',
          'is',
          null,
        )
            .order(
          'redeemed_at',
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
      } catch (e) {
        debugPrint('POSTCARDS ERROR: $e');

        _postcards = [];
      }

      // ==============================================================
      // 6. COMPLETED TRAILS
      // ==============================================================

      try {
        final trailResponse =
        await _supabase
            .from('user_trails')
            .select(
          'id, trail_id, progress_percent, is_completed',
        )
            .eq('user_id', userId)
            .eq(
          'is_completed',
          true,
        );

        _completedTrails =
            (trailResponse as List).length;
      } catch (e) {
        debugPrint(
          'TRAILS ERROR - optional table may not exist: $e',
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
  // SAFE HELPERS
  // ==================================================================

  String _formatRole(dynamic role) {
    final value =
        role?.toString().trim() ?? 'user';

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

  String _imageUrl(dynamic image) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '';
    }

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    return value;
  }

  String _badgeImageUrl(dynamic image) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '';
    }

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      return _supabase.storage
          .from(_badgeBucket)
          .getPublicUrl(value);
    } catch (e) {
      debugPrint(
        'BADGE IMAGE URL ERROR: $e',
      );

      return '';
    }
  }

  String _postcardImageUrl(dynamic image) {
    final value =
        image?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '';
    }

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      return _supabase.storage
          .from(_postcardBucket)
          .getPublicUrl(value);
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
  // BUILD
  // ==================================================================

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor:
        MalaysiaGoColors.softBlue,
        appBar: AppBar(
          title: const Text(
            'My Travel Passport',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: MalaysiaGoColors.navy,
            ),
          ),
          backgroundColor:
          MalaysiaGoColors.softBlue,
          foregroundColor:
          MalaysiaGoColors.navy,
          elevation: 0,
        ),
        body: const Center(
          child: CircularProgressIndicator(
            color:
            MalaysiaGoColors.primaryBlue,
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
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: MalaysiaGoColors.navy,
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
            const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment:
              MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.travel_explore_rounded,
                  size: 54,
                  color:
                  MalaysiaGoColors.greyText,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Unable to load your passport',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 17,
                    color:
                    MalaysiaGoColors.navy,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign:
                  TextAlign.center,
                  style: const TextStyle(
                    color:
                    MalaysiaGoColors.greyText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _loadPassport,
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    MalaysiaGoColors
                        .primaryBlue,
                    foregroundColor:
                    Colors.white,
                  ),
                  child: const Text(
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
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: MalaysiaGoColors.navy,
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
        MalaysiaGoColors.primaryBlue,
        onRefresh: _loadPassport,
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

            const SizedBox(height: 16),

            _buildStats(),

            const SizedBox(height: 22),

            _buildSectionTitle(
              'Recently Visited',
              'Your verified tourism check-ins',
            ),

            const SizedBox(height: 10),

            _buildRecentlyVisited(),

            const SizedBox(height: 22),

            _buildSectionTitle(
              'Travel Map',
              'Places you have explored',
            ),

            const SizedBox(height: 10),

            _buildTravelMap(),

            const SizedBox(height: 22),

            _buildSectionTitle(
              'Achievements',
              'Your tourism milestones',
            ),

            const SizedBox(height: 10),

            _buildAchievements(),

            const SizedBox(height: 22),

            _buildSectionTitle(
              'Badges',
              'Badges you have unlocked',
            ),

            const SizedBox(height: 10),

            _buildBadges(),

            const SizedBox(height: 22),

            _buildSectionTitle(
              'Collected Postcards',
              'Memories saved to your passport',
            ),

            const SizedBox(height: 10),

            _buildPostcards(),

            const SizedBox(height: 22),

            _buildShareButton(),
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
            BorderRadius.circular(30),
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

          const SizedBox(width: 14),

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
                  style: const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 16,
                    color:
                    MalaysiaGoColors.navy,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  _userRole,
                  style: const TextStyle(
                    color:
                    MalaysiaGoColors.greyText,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color:
                      MalaysiaGoColors
                          .goldDark,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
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
                    const SizedBox(width: 8),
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

                const SizedBox(height: 7),

                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(10),
                  child:
                  LinearProgressIndicator(
                    value: _levelProgress,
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

          const SizedBox(width: 10),

          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                  const DigitalTravelPassportPage(),
                ),
              );
            },
            child: Container(
              width: 58,
              height: 76,
              decoration: BoxDecoration(
                gradient:
                MalaysiaGoColors
                    .heroGradient,
                borderRadius:
                BorderRadius.circular(10),
                border: Border.all(
                  color:
                  MalaysiaGoColors.yellow,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                    MalaysiaGoColors
                        .deepBlue
                        .withOpacity(0.25),
                    blurRadius: 10,
                    offset:
                    const Offset(3, 4),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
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
                        border: Border.all(
                          color:
                          MalaysiaGoColors
                              .yellow,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.language_rounded,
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
                      style: TextStyle(
                        color: Colors.white,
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
          child: _buildPassportStat(
            'Attractions',
            '$_visitedAttractions',
            'Visited',
            MalaysiaGoColors.primaryBlue,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _buildPassportStat(
            'Trails',
            '$_completedTrails',
            'Completed',
            MalaysiaGoColors.green,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _buildPassportStat(
            'States',
            '$_visitedStates',
            'Visited',
            MalaysiaGoColors.yellow,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _buildPassportStat(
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
            style: const TextStyle(
              fontSize: 9,
              color:
              MalaysiaGoColors.greyText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 18,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            bottomLabel,
            style: const TextStyle(
              fontSize: 9,
              color:
              MalaysiaGoColors.greyText,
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
          style: const TextStyle(
            fontWeight:
            FontWeight.w800,
            fontSize: 15,
            color:
            MalaysiaGoColors.navy,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 11,
            color:
            MalaysiaGoColors.greyText,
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

          final itineraryItem =
          _asMap(
            checkin['itinerary_items'],
          );

          final place =
          _asMap(
            itineraryItem?['places'],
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

          final image =
          _imageUrl(
            place?['image_path'],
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
              BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(0.04),
                  blurRadius: 10,
                  offset:
                  const Offset(0, 4),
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
                    Radius.circular(16),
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
                    const EdgeInsets.all(9),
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

                        const Row(
                          children: [
                            Icon(
                              Icons
                                  .verified_rounded,
                              size: 12,
                              color:
                              MalaysiaGoColors
                                  .green,
                            ),
                            SizedBox(
                              width: 3,
                            ),
                            Text(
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

  Widget _placePlaceholder() {
    return Container(
      color:
      MalaysiaGoColors.softBlue,
      child: const Center(
        child: Icon(
          Icons.photo_rounded,
          color:
          MalaysiaGoColors.primaryBlue,
          size: 28,
        ),
      ),
    );
  }

  // ==================================================================
  // TRAVEL MAP
  // ==================================================================

  Widget _buildTravelMap() {
    final markers = <Marker>[];

    for (final checkin in _allCheckins) {
      try {
        final itineraryItem =
        _asMap(
          checkin['itinerary_items'],
        );

        final place =
        _asMap(
          itineraryItem?['places'],
        );

        if (place == null) {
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

        markers.add(
          Marker(
            point: LatLng(
              latitude,
              longitude,
            ),
            width: 48,
            height: 56,
            child: GestureDetector(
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
                    width: 40,
                    height: 40,
                    decoration:
                    BoxDecoration(
                      color:
                      MalaysiaGoColors
                          .primaryBlue,
                      shape:
                      BoxShape.circle,
                      border: Border.all(
                        color:
                        Colors.white,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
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
                    child: const Icon(
                      Icons
                          .location_on_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  Container(
                    width: 3,
                    height: 8,
                    decoration:
                    BoxDecoration(
                      color:
                      MalaysiaGoColors
                          .primaryBlue,
                      borderRadius:
                      BorderRadius
                          .circular(3),
                    ),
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

    return SoftCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(16),
        child: SizedBox(
          height: 270,
          child: Stack(
            children: [
              FlutterMap(
                options:
                const MapOptions(
                  initialCenter:
                  LatLng(
                    4.2105,
                    101.9758,
                  ),
                  initialZoom: 5.5,
                  minZoom: 4.0,
                  maxZoom: 18.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName:
                    'malaysia_go_application',
                  ),
                  if (markers.isNotEmpty)
                    MarkerLayer(
                      markers: markers,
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
                        .withOpacity(0.94),
                    borderRadius:
                    BorderRadius
                        .circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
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
                        '${markers.length} visited ${markers.length == 1 ? 'place' : 'places'}',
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

              Positioned(
                right: 7,
                bottom: 5,
                child: Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  color: Colors.white
                      .withOpacity(0.85),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(
                      fontSize: 7,
                      color:
                      MalaysiaGoColors
                          .greyText,
                    ),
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
                          .circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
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
                    child: const Row(
                      children: [
                        Icon(
                          Icons.map_outlined,
                          size: 17,
                          color:
                          MalaysiaGoColors
                              .primaryBlue,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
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
      backgroundColor: Colors.white,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top: Radius.circular(24),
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
                            .circular(14),
                      ),
                      child: const Icon(
                        Icons
                            .location_on_rounded,
                        color:
                        MalaysiaGoColors
                            .primaryBlue,
                      ),
                    ),

                    const SizedBox(width: 12),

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
                          FontWeight
                              .w800,
                          fontSize: 16,
                          color:
                          MalaysiaGoColors
                              .navy,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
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
                    icon: const Icon(
                      Icons
                          .navigation_rounded,
                    ),
                    label: const Text(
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
                            .circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );
                    },
                    child: const Text(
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

  Future<void> _openGoogleNavigation({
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

      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(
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

      ScaffoldMessenger.of(context)
          .showSnackBar(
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

  Widget _buildBadges() {
    if (_badges.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.military_tech_outlined,
        title:
        'No badges unlocked',
        message:
        'Earn enough XP to unlock the badges created by the admin.',
      );
    }

    return SizedBox(
      height: 170,
      child: ListView.builder(
        scrollDirection:
        Axis.horizontal,
        itemCount: _badges.length,
        itemBuilder:
            (context, index) {
          final badge =
          _badges[index];

          final name =
              badge['name']
                  ?.toString() ??
                  'Badge';

          final description =
              badge['description']
                  ?.toString() ??
                  '';

          final iconName =
              badge['icon_name']
                  ?.toString() ??
                  'medal';

          final requiredXp =
          _toInt(
            badge['xp_required'],
          );

          final imageUrl =
          _badgeImageUrl(
            badge['image_url'],
          );

          return Container(
            width: 150,
            margin: EdgeInsets.only(
              right:
              index ==
                  _badges.length - 1
                  ? 0
                  : 10,
            ),
            padding:
            const EdgeInsets.all(13),
            decoration:
            BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(0.04),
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
                Container(
                  width: 55,
                  height: 55,
                  decoration:
                  const BoxDecoration(
                    shape:
                    BoxShape.circle,
                    color:
                    MalaysiaGoColors
                        .goldSoft,
                  ),
                  child:
                  imageUrl.isNotEmpty
                      ? ClipOval(
                    child:
                    Image.network(
                      imageUrl,
                      width: 55,
                      height: 55,
                      fit:
                      BoxFit.cover,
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

                if (description
                    .isNotEmpty)
                  Text(
                    description,
                    maxLines: 2,
                    overflow:
                    TextOverflow
                        .ellipsis,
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

                const SizedBox(height: 4),

                Text(
                  '$requiredXp XP',
                  style:
                  const TextStyle(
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
    );
  }

  IconData _getBadgeIcon(
      String iconName,
      ) {
    switch (iconName.toLowerCase()) {
      case 'star':
        return Icons.star_rounded;

      case 'trophy':
        return Icons.emoji_events_rounded;

      case 'location':
      case 'location_on':
        return Icons.location_on_rounded;

      case 'map':
        return Icons.map_rounded;

      case 'explore':
        return Icons.explore_rounded;

      case 'flag':
        return Icons.flag_rounded;

      case 'travel':
        return Icons.flight_takeoff_rounded;

      case 'camera':
        return Icons.camera_alt_rounded;

      case 'heart':
        return Icons.favorite_rounded;

      case 'bolt':
        return Icons.bolt_rounded;

      case 'award':
        return Icons.workspace_premium_rounded;

      case 'tourist':
        return Icons.tour_rounded;

      case 'medal':
      default:
        return Icons.military_tech_rounded;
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
      children: _achievements
          .take(5)
          .map(
            (achievementRecord) {
          final achievement =
          _asMap(
            achievementRecord[
            'achievements'],
          );

          final title =
              achievement?['title']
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
            const EdgeInsets.only(
              bottom: 9,
            ),
            padding:
            const EdgeInsets.all(13),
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
                  const Offset(0, 3),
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
                  child: const Icon(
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
                          child: Text(
                            description,
                            maxLines: 2,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              fontSize: 10,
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
                      FontWeight.w800,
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
      )
          .toList(),
    );
  }

  // ==================================================================
  // POSTCARDS
  // ==================================================================

  Widget _buildPostcards() {
    if (_postcards.isEmpty) {
      return _buildEmptyCard(
        icon:
        Icons.photo_album_outlined,
        title:
        'No postcards collected',
        message:
        'Redeemed postcards from the Rewards section will appear here.',
      );
    }

    return SizedBox(
      height: 175,
      child: ListView.builder(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        _postcards.length,
        itemBuilder:
            (context, index) {
          final redemption =
          _postcards[index];

          final postcard =
          _asMap(
            redemption['postcards'],
          );

          if (postcard == null) {
            return const SizedBox
                .shrink();
          }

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

          final status =
              redemption['status']
                  ?.toString()
                  .trim() ??
                  'redeemed';

          return Container(
            width: 180,
            margin: EdgeInsets.only(
              right:
              index ==
                  _postcards.length -
                      1
                  ? 0
                  : 10,
            ),
            decoration:
            BoxDecoration(
              borderRadius:
              BorderRadius.circular(17),
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(0.05),
                  blurRadius: 10,
                  offset:
                  const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius:
              BorderRadius.circular(17),
              child: Stack(
                children: [
                  Positioned.fill(
                    child:
                    image.isNotEmpty
                        ? Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (_, __, ___) {
                        return _postcardPlaceholder();
                      },
                    )
                        : _postcardPlaceholder(),
                  ),

                  Positioned.fill(
                    child: DecoratedBox(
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
                            Colors.transparent,
                            Colors.black
                                .withOpacity(
                              0.78,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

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
                                  child: Text(
                                    location,
                                    maxLines: 1,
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
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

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
                            .circular(10),
                      ),
                      child: Row(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons
                                .collections_bookmark_rounded,
                            size: 11,
                            color:
                            MalaysiaGoColors
                                .primaryBlue,
                          ),
                          const SizedBox(
                            width: 3,
                          ),
                          Text(
                            status
                                .toUpperCase(),
                            style:
                            const TextStyle(
                              fontSize: 7,
                              fontWeight:
                              FontWeight
                                  .w900,
                              color:
                              MalaysiaGoColors
                                  .primaryBlue,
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
          color: Colors.white70,
          size: 40,
        ),
      ),
    );
  }

  // ==================================================================
  // SHARE
  // ==================================================================

  Widget _buildShareButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style:
        ElevatedButton.styleFrom(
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
            BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        onPressed: _sharePassport,
        icon: const Icon(
          Icons.ios_share_rounded,
          size: 18,
        ),
        label: const Text(
          'Share My Passport',
          style: TextStyle(
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _sharePassport() async {
    try {
      final user =
          _supabase.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Please log in before sharing your passport.',
            ),
          ),
        );

        return;
      }

      final response =
      await _supabase
          .from('passport_shares')
          .insert({
        'user_id': user.id,
      })
          .select('id')
          .single();

      final shareId =
      response['id']?.toString();

      if (shareId == null ||
          shareId.isEmpty) {
        throw Exception(
          'Could not create passport share link.',
        );
      }

      const supabaseUrl =
          'https://dqzjtmlnpzlamctqwdew.supabase.co';

      final passportUrl =
          '$supabaseUrl/functions/v1/bright-action/$shareId';

      // Only ONE share action.
      await SharePlus.instance.share(
        ShareParams(
          text:
          '🇲🇾 Check out my Malaysia GO Travel Passport!\n\n'
              '$passportUrl',
          subject:
          'My Malaysia GO Travel Passport',
        ),
      );
    } catch (e) {
      debugPrint(
        'SHARE PASSPORT ERROR: $e',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Unable to create passport link: $e',
          ),
        ),
      );
    }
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
      const EdgeInsets.all(22),
      decoration:
      BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(16),
        border: Border.all(
          color:
          MalaysiaGoColors.cardBorder,
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 34,
            color:
            MalaysiaGoColors.greyText,
          ),

          const SizedBox(height: 8),

          Text(
            title,
            textAlign:
            TextAlign.center,
            style: const TextStyle(
              fontWeight:
              FontWeight.w800,
              fontSize: 12,
              color:
              MalaysiaGoColors.navy,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            message,
            textAlign:
            TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              color:
              MalaysiaGoColors.greyText,
            ),
          ),
        ],
      ),
    );
  }
}