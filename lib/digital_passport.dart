import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DigitalTravelPassportPage extends StatefulWidget {
  const DigitalTravelPassportPage({
    super.key,
  });

  @override
  State<DigitalTravelPassportPage> createState() =>
      _DigitalTravelPassportPageState();
}

class _DigitalTravelPassportPageState
    extends State<DigitalTravelPassportPage>
    with TickerProviderStateMixin {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ========================================================
  // COLORS
  // ========================================================

  static const Color navy = Color(0xFF102A43);
  static const Color darkNavy = Color(0xFF071A2B);
  static const Color blue = Color(0xFF2563EB);
  static const Color lightBlue = Color(0xFFEFF6FF);
  static const Color gold = Color(0xFFD4A72C);
  static const Color lightGold = Color(0xFFFFF8E7);
  static const Color green = Color(0xFF159A6A);
  static const Color lightGreen = Color(0xFFEAF8F2);
  static const Color orange = Color(0xFFF97316);
  static const Color darkText = Color(0xFF172033);
  static const Color greyText = Color(0xFF64748B);
  static const Color faintText = Color(0xFF94A3B8);
  static const Color background = Color(0xFFF1F5F9);
  static const Color passportPaper = Color(0xFFFFFCF4);

  // Actual passport design colours
  static const Color passportBurgundy = Color(0xFF641C2A);
  static const Color passportGold = Color(0xFFD6B45A);
  static const Color passportCream = Color(0xFFF8F3E8);
  static const Color passportText = Color(0xFF211E1A);
  static const Color passportGrey = Color(0xFF766D61);
  static const Color passportBorder = Color(0xFFD2C7B5);

  // ========================================================
  // CONTROLLERS
  // ========================================================

  late AnimationController _entranceController;
  late AnimationController _coverController;
  late AnimationController _pageFlipController;

  late PageController _pageController;

  final AudioPlayer _pageFlipPlayer = AudioPlayer();

  // ========================================================
  // STATE
  // ========================================================

  bool _loading = true;

  int _currentPage = 0;

  String _userName = 'Traveller';
  String _email = '';
  String _role = 'user';

  String? _avatarUrl;

  int _xp = 0;

  int _visitedAttractions = 0;
  int _completedTrails = 0;
  int _visitedStates = 0;
  int _unlockedBadges = 0;

  Set<String> _visitedStateNames = {};

  double _pageTurnValue = 0.0;

  // ========================================================
  // LEVEL
  // ========================================================

  int get _level {
    return (_xp ~/ 200) + 1;
  }

  int get _currentLevelXp {
    return _xp % 200;
  }

  double get _levelProgress {
    return (_currentLevelXp / 200).clamp(0.0, 1.0);
  }

  // ========================================================
  // POSTCARDS
  // ========================================================

  final List<Map<String, dynamic>> postcards = [];

  // ========================================================
  // MALAYSIA STATES / FEDERAL TERRITORIES
  // ========================================================

  final List<Map<String, dynamic>> _passportStamps = [
    {
      'state': 'JOHOR',
      'short': 'JHR',
    },
    {
      'state': 'KEDAH',
      'short': 'KDH',
    },
    {
      'state': 'KELANTAN',
      'short': 'KTN',
    },
    {
      'state': 'MELAKA',
      'short': 'MLK',
    },
    {
      'state': 'NEGERI SEMBILAN',
      'short': 'NSN',
    },
    {
      'state': 'PAHANG',
      'short': 'PHG',
    },
    {
      'state': 'PENANG',
      'short': 'PNG',
    },
    {
      'state': 'PERAK',
      'short': 'PRK',
    },
    {
      'state': 'PERLIS',
      'short': 'PLS',
    },
    {
      'state': 'SABAH',
      'short': 'SBH',
    },
    {
      'state': 'SARAWAK',
      'short': 'SWK',
    },
    {
      'state': 'SELANGOR',
      'short': 'SGR',
    },
    {
      'state': 'TERENGGANU',
      'short': 'TRG',
    },
    {
      'state': 'KUALA LUMPUR',
      'short': 'KUL',
    },
    {
      'state': 'PUTRAJAYA',
      'short': 'PJY',
    },
    {
      'state': 'LABUAN',
      'short': 'LBN',
    },
  ];

  // ========================================================
  // PASSPORT PAGES
  // ========================================================

  final List<String> _passportPages = [
    'cover',
    'identity',
    'stamps',
    'postcards',
    'achievement',
  ];

  // ========================================================
  // INIT
  // ========================================================

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _coverController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _pageFlipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _pageController = PageController(
      initialPage: 0,
    );

    _entranceController.forward();
    _coverController.forward();

    _loadPassportData();
  }

  // ========================================================
  // DISPOSE
  // ========================================================

  @override
  void dispose() {
    _entranceController.dispose();
    _coverController.dispose();
    _pageFlipController.dispose();
    _pageController.dispose();
    _pageFlipPlayer.dispose();

    super.dispose();
  }

  // ========================================================
  // PAGE FLIP SOUND
  // ========================================================

  Future<void> _playPageFlipSound() async {
    try {
      await _pageFlipPlayer.stop();

      await _pageFlipPlayer.play(
        AssetSource(
          'sound/flip_book.mp3',
        ),
        volume: 0.42,
      );
    } catch (e) {
      debugPrint(
        'Page flip sound error: $e',
      );
    }
  }

  // ========================================================
  // LOAD PASSPORT DATA
  // ========================================================

  Future<void> _loadPassportData() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      // ======================================================
      // PROFILE
      // ======================================================

      final profile = await _supabase
          .from('profiles')
          .select(
        '''
        id,
        full_name,
        email,
        role,
        avatar_url,
        xp,
        points
        ''',
      )
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      if (profile != null) {
        final name = (profile['full_name'] ?? '')
            .toString()
            .trim();

        _userName = name.isEmpty ? 'Traveller' : name;

        _email = (profile['email'] ??
            user.email ??
            '')
            .toString();

        _role = (profile['role'] ?? 'user').toString();

        final avatar =
        profile['avatar_url']?.toString().trim();

        _avatarUrl = avatar == null || avatar.isEmpty
            ? null
            : avatar;

        _xp = int.tryParse(
          profile['xp']?.toString() ?? '0',
        ) ??
            0;
      } else {
        _userName = 'Traveller';
        _email = user.email ?? '';
        _role = 'user';
        _avatarUrl = null;
        _xp = 0;
      }

      // ======================================================
      // VERIFIED CHECK-INS
      //
      // trip_checkins
      //      ↓
      // itinerary_items
      //      ↓
      // places
      // ======================================================

      final checkinResponse = await _supabase
          .from('trip_checkins')
          .select(
        '''
        id,
        checked_in_at,
        is_verified,
        itinerary_items (
          place_id,
          places (
            id,
            name,
            city,
            state
          )
        )
        ''',
      )
          .eq(
        'user_id',
        user.id,
      )
          .eq(
        'is_verified',
        true,
      );

      final checkins =
      List<Map<String, dynamic>>.from(
        checkinResponse as List,
      );

      final Map<String, Map<String, dynamic>>
      uniquePlaces = {};

      for (final checkin in checkins) {
        final itineraryItem =
        checkin['itinerary_items'];

        if (itineraryItem == null) {
          continue;
        }

        // ====================================================
        // CASE 1:
        // Supabase returns a Map
        // ====================================================

        if (itineraryItem is Map) {
          final place = itineraryItem['places'];

          if (place is Map) {
            final placeId = place['id'];

            if (placeId != null) {
              uniquePlaces[placeId.toString()] =
              Map<String, dynamic>.from(
                place,
              );
            }
          }
        }

        // ====================================================
        // CASE 2:
        // Supabase returns a List
        // ====================================================

        else if (itineraryItem is List) {
          for (final item in itineraryItem) {
            if (item is! Map) {
              continue;
            }

            final place = item['places'];

            if (place is Map) {
              final placeId = place['id'];

              if (placeId != null) {
                uniquePlaces[placeId.toString()] =
                Map<String, dynamic>.from(
                  place,
                );
              }
            }
          }
        }
      }

      // ======================================================
      // VISITED STATES
      // ======================================================

      final visitedStateNames = uniquePlaces.values
          .map(
            (place) => place['state'],
      )
          .where(
            (state) =>
        state != null &&
            state.toString().trim().isNotEmpty,
      )
          .map(
            (state) => state
            .toString()
            .trim()
            .toUpperCase(),
      )
          .toSet();

      // ======================================================
      // TRAILS
      //
      // There is NO user_trails table.
      // ======================================================

      const int completedTrails = 0;

      // ======================================================
      // BADGES
      //
      // Badge is considered unlocked when:
      //
      // user XP >= badge.xp_required
      // ======================================================

      int unlockedBadges = 0;

      try {
        final badgeResponse = await _supabase
            .from('badges')
            .select(
          'id, xp_required',
        );

        final badges =
        List<Map<String, dynamic>>.from(
          badgeResponse as List,
        );

        for (final badge in badges) {
          final requiredXp = int.tryParse(
            badge['xp_required']?.toString() ?? '0',
          ) ??
              0;

          if (_xp >= requiredXp) {
            unlockedBadges++;
          }
        }
      } catch (e) {
        debugPrint(
          'Badge loading error: $e',
        );

        unlockedBadges = 0;
      }

      // ======================================================
      // POSTCARDS
      //
      // reward_redemptions
      //      ↓
      // postcards
      // ======================================================

      final postcardResponse = await _supabase
          .from('reward_redemptions')
          .select(
        '''
        id,
        redeemed_at,
        status,
        postcard_id,
        postcards (
          id,
          title,
          location,
          image_url,
          points_required
        )
        ''',
      )
          .eq(
        'user_id',
        user.id,
      )
          .not(
        'postcard_id',
        'is',
        null,
      )
          .order(
        'redeemed_at',
        ascending: false,
      );

      final loadedPostcards =
      List<Map<String, dynamic>>.from(
        postcardResponse as List,
      );

      final List<Map<String, dynamic>>
      formattedPostcards = [];

      for (final redemption in loadedPostcards) {
        final postcard =
        redemption['postcards'];

        if (postcard is! Map) {
          continue;
        }

        formattedPostcards.add({
          'state': 'MALAYSIA',
          'place':
          postcard['location'] ??
              postcard['title'] ??
              'Malaysia',
          'image': postcard['image_url'],
          'collected': true,
          'redeemedAt':
          redemption['redeemed_at'],
        });
      }

      // ======================================================
      // UPDATE UI
      // ======================================================

      if (!mounted) return;

      setState(() {
        _visitedAttractions =
            uniquePlaces.length;

        _visitedStateNames =
            visitedStateNames;

        _visitedStates =
            visitedStateNames.length;

        _completedTrails =
            completedTrails;

        _unlockedBadges =
            unlockedBadges;

        postcards
          ..clear()
          ..addAll(
            formattedPostcards,
          );

        _loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'Passport loading error: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to load passport data.',
          ),
        ),
      );
    }
  }

  // ========================================================
  // SHARE DIGITAL PASSPORT
  // ========================================================

  Future<void> _shareDigitalPassport() async {
    try {
      final response =
      await _supabase.functions.invoke(
        'create-passport-share-v2',
        body: {},
      );

      final data = response.data;

      debugPrint(
        'CREATE PASSPORT RESPONSE: $data',
      );

      debugPrint(
        'CREATE PASSPORT RESPONSE TYPE: '
            '${data.runtimeType}',
      );

      if (data is! Map) {
        throw Exception(
          'Invalid share response.',
        );
      }

      final passportUrl =
      data['passport_url']?.toString();

      debugPrint(
        'PASSPORT URL: $passportUrl',
      );

      if (passportUrl == null ||
          passportUrl.isEmpty) {
        throw Exception(
          'Passport link was not returned.',
        );
      }

      await SharePlus.instance.share(
        ShareParams(
          text:
          'My MY GO Digital Travel Passport 🇲🇾\n\n'
              'View my digital passport:\n'
              '$passportUrl',
          subject:
          'MY GO Digital Travel Passport',
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'Share passport error: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to create passport link: $e',
          ),
        ),
      );
    }
  }

  // ========================================================
  // PAGE CHANGED
  // ========================================================

  void _onPageChanged(int page) {
    if (page != _currentPage) {
      _playPageFlipSound();
    }

    setState(() {
      _currentPage = page;
      _pageTurnValue = page.toDouble();
    });
  }

  // ========================================================
  // BUILD
  // ========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: background,
        foregroundColor: navy,
        title: const Text(
          'Digital Travel Passport',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Share digital passport',
            onPressed:
            _loading
                ? null
                : _shareDigitalPassport,
            icon: const Icon(
              Icons.share_rounded,
            ),
          ),

          IconButton(
            tooltip: 'Refresh passport',
            onPressed:
            _loading
                ? null
                : _loadPassportData,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),

          const SizedBox(
            width: 8,
          ),
        ],
      ),
      body: _loading
          ? _buildLoading()
          : _buildPassportContent(),
    );
  }

  // ========================================================
  // LOADING
  // ========================================================

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: lightBlue,
              borderRadius:
              BorderRadius.circular(20),
            ),
            child:
            const CircularProgressIndicator(
              color: blue,
            ),
          ),
          const SizedBox(
            height: 20,
          ),
          const Text(
            'Loading your passport...',
            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PASSPORT CONTENT
  // ========================================================

  Widget _buildPassportContent() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: _buildPassportBook(),
          ),
          const SizedBox(
            height: 12,
          ),
          _buildPageSelector(),
          const SizedBox(
            height: 12,
          ),
          _buildFooter(),
          const SizedBox(
            height: 12,
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PASSPORT BOOK
  // ========================================================

  Widget _buildPassportBook() {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
      ),
      decoration: BoxDecoration(
        color: passportPaper,
        borderRadius:
        BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(0.12),
            blurRadius: 25,
            offset:
            const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(20),
        child: PageView.builder(
          controller:
          _pageController,
          itemCount:
          _passportPages.length,
          onPageChanged:
          _onPageChanged,
          itemBuilder:
              (context, index) {
            return AnimatedBuilder(
              animation:
              _pageController,
              builder:
                  (context, child) {
                double page =
                index.toDouble();

                if (_pageController
                    .hasClients) {
                  page =
                      _pageController.page ??
                          index.toDouble();
                }

                final difference =
                    page - index;

                final rotation =
                    difference * 0.08;

                return Transform(
                  alignment:
                  Alignment.center,
                  transform:
                  Matrix4.identity()
                    ..setEntry(
                      3,
                      2,
                      0.0015,
                    )
                    ..rotateY(
                      rotation,
                    ),
                  child: child,
                );
              },
              child: _buildPassportPage(
                _passportPages[index],
              ),
            );
          },
        ),
      ),
    );
  }

  // ========================================================
  // PASSPORT PAGE
  // ========================================================

  Widget _buildPassportPage(
      String page,
      ) {
    switch (page) {
      case 'cover':
        return _buildCoverPage();

      case 'identity':
        return _buildIdentityPage();

      case 'stamps':
        return _buildStampsPage();

      case 'postcards':
        return _buildPostcardsPage();

      case 'achievement':
        return _buildAchievementPage();

      default:
        return const SizedBox();
    }
  }

  // ========================================================
  // COVER PAGE
  // ========================================================

  Widget _buildCoverPage() {
    return Container(
      decoration:
      const BoxDecoration(
        color: passportBurgundy,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter:
              _PassportSecurityPainter(),
            ),
          ),

          Padding(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 28,
              vertical: 30,
            ),
            child: Column(
              children: [
                const SizedBox(
                  height: 8,
                ),

                const Text(
                  'MALAYSIA',
                  style: TextStyle(
                    color: passportGold,
                    fontSize: 19,
                    letterSpacing: 6,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                Container(
                  width: 150,
                  height: 1,
                  color: passportGold,
                ),

                const SizedBox(
                  height: 28,
                ),

                Container(
                  width: 105,
                  height: 105,
                  decoration:
                  BoxDecoration(
                    shape:
                    BoxShape.circle,
                    border:
                    Border.all(
                      color:
                      passportGold,
                      width: 2,
                    ),
                  ),
                  child: Container(
                    margin:
                    const EdgeInsets
                        .all(7),
                    decoration:
                    BoxDecoration(
                      shape:
                      BoxShape.circle,
                      border:
                      Border.all(
                        color:
                        passportGold,
                        width: 1,
                      ),
                    ),
                    child:
                    const Center(
                      child: Icon(
                        Icons
                            .public_rounded,
                        color:
                        passportGold,
                        size: 48,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 30,
                ),

                const Text(
                  'DIGITAL',
                  style: TextStyle(
                    color: passportGold,
                    fontSize: 16,
                    letterSpacing: 5,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                const Text(
                  'TRAVEL PASSPORT',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    letterSpacing: 3,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const Spacer(),

                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 14,
                    horizontal: 18,
                  ),
                  decoration:
                  BoxDecoration(
                    border:
                    Border.all(
                      color:
                      passportGold,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'TRAVELLER',
                        style:
                        TextStyle(
                          color:
                          passportGold,
                          fontSize: 9,
                          letterSpacing:
                          3,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),

                      const SizedBox(
                        height: 7,
                      ),

                      Text(
                        _userName
                            .toUpperCase(),
                        textAlign:
                        TextAlign
                            .center,
                        maxLines: 2,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          color:
                          Colors.white,
                          fontSize: 17,
                          letterSpacing:
                          2,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    _buildCoverDetail(
                      'LEVEL',
                      '$_level',
                    ),
                    const SizedBox(
                      width: 35,
                    ),
                    _buildCoverDetail(
                      'XP',
                      '$_xp',
                    ),
                    const SizedBox(
                      width: 35,
                    ),
                    _buildCoverDetail(
                      'STATES',
                      '$_visitedStates',
                    ),
                  ],
                ),

                const Spacer(),

                const Text(
                  'MY GO',
                  style: TextStyle(
                    color: passportGold,
                    fontSize: 11,
                    letterSpacing: 5,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                const Text(
                  'MALAYSIA',
                  style: TextStyle(
                    color:
                    Colors.white54,
                    fontSize: 8,
                    letterSpacing: 3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverDetail(
      String label,
      String value,
      ) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: passportGold,
            fontSize: 8,
            letterSpacing: 1.5,
            fontWeight:
            FontWeight.w700,
          ),
        ),
        const SizedBox(
          height: 3,
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ========================================================
  // IDENTITY PAGE
  // ========================================================

  Widget _buildIdentityPage() {
    return Container(
      color: passportCream,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter:
              _PaperSecurityPainter(),
            ),
          ),

          SingleChildScrollView(
            padding:
            const EdgeInsets.fromLTRB(
              22,
              22,
              22,
              18,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                _buildPassportPageTitle(
                  'PASSPORT',
                  'TRAVELLER INFORMATION',
                ),

                const SizedBox(
                  height: 16,
                ),

                Container(
                  height: 2,
                  color:
                  passportBurgundy,
                ),

                const SizedBox(
                  height: 18,
                ),

                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    _buildPassportPhoto(),

                    const SizedBox(
                      width: 18,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          _buildPassportField(
                            'SURNAME / GIVEN NAME',
                            _userName
                                .toUpperCase(),
                          ),

                          const SizedBox(
                            height: 15,
                          ),

                          _buildPassportField(
                            'NATIONALITY',
                            'MALAYSIAN',
                          ),

                          const SizedBox(
                            height: 15,
                          ),

                          _buildPassportField(
                            'TYPE',
                            'MY GO',
                          ),

                          const SizedBox(
                            height: 15,
                          ),

                          _buildPassportField(
                            'LEVEL',
                            '$_level',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 20,
                ),

                _buildPassportField(
                  'ROLE',
                  _role.toUpperCase(),
                ),

                const SizedBox(
                  height: 20,
                ),

                _buildPassportLevelSection(),

                const SizedBox(
                  height: 20,
                ),

                _buildPassportStatistics(),

                const SizedBox(
                  height: 20,
                ),

                _buildPassportNumber(),

                const SizedBox(
                  height: 18,
                ),

                _buildMrz(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PASSPORT PAGE TITLE
  // ========================================================

  Widget _buildPassportPageTitle(
      String title,
      String subtitle,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style:
                const TextStyle(
                  color:
                  passportBurgundy,
                  fontSize: 25,
                  letterSpacing: 3,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                subtitle,
                style:
                const TextStyle(
                  color:
                  passportGrey,
                  fontSize: 8,
                  letterSpacing: 2,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.public_rounded,
          color: Color(0xFF9B7A2D),
          size: 34,
        ),
      ],
    );
  }

  // ========================================================
  // PASSPORT FIELD
  // ========================================================

  Widget _buildPassportField(
      String label,
      String value,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style:
          const TextStyle(
            color: Color(0xFF8C8274),
            fontSize: 7,
            letterSpacing: 1.5,
            fontWeight:
            FontWeight.w800,
          ),
        ),

        const SizedBox(
          height: 3,
        ),

        Text(
          value,
          maxLines: 2,
          overflow:
          TextOverflow.ellipsis,
          style:
          const TextStyle(
            color: passportText,
            fontSize: 13,
            letterSpacing: 0.5,
            fontWeight:
            FontWeight.w700,
          ),
        ),

        const SizedBox(
          height: 4,
        ),

        Container(
          height: 1,
          color:
          const Color(0xFFD5CCBC),
        ),
      ],
    );
  }

  // ========================================================
  // PASSPORT LEVEL
  // ========================================================

  Widget _buildPassportLevelSection() {
    return Container(
      padding:
      const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:
        const Color(0xFFF1E7D0),
        border: Border.all(
          color:
          const Color(0xFFC5A75B),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'TRAVEL LEVEL',
                style:
                TextStyle(
                  color:
                  passportBurgundy,
                  fontSize: 9,
                  letterSpacing: 2,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),

              const Spacer(),

              Text(
                'LEVEL $_level',
                style:
                const TextStyle(
                  color:
                  passportBurgundy,
                  fontSize: 11,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 10,
          ),

          Row(
            children: [
              Text(
                '$_currentLevelXp XP',
                style:
                const TextStyle(
                  color:
                  Color(0xFF51493F),
                  fontSize: 10,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),

              const Spacer(),

              const Text(
                '200 XP',
                style:
                TextStyle(
                  color:
                  Color(0xFF8C8274),
                  fontSize: 9,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 7,
          ),

          Container(
            height: 7,
            decoration:
            BoxDecoration(
              border:
              Border.all(
                color:
                const Color(
                  0xFFC5A75B,
                ),
              ),
            ),
            child:
            FractionallySizedBox(
              alignment:
              Alignment.centerLeft,
              widthFactor:
              _levelProgress,
              child:
              Container(
                color:
                passportBurgundy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PASSPORT STATISTICS
  // ========================================================

  Widget _buildPassportStatistics() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Text(
          'TRAVEL RECORD',
          style: TextStyle(
            color:
            passportBurgundy,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight:
            FontWeight.w900,
          ),
        ),

        const SizedBox(
          height: 10,
        ),

        Container(
          decoration:
          BoxDecoration(
            border:
            Border.all(
              color:
              passportBorder,
            ),
          ),
          child: Column(
            children: [
              _buildPassportStatRow(
                'ATTRACTIONS VISITED',
                '$_visitedAttractions',
              ),
              _buildPassportStatRow(
                'TRAILS COMPLETED',
                '$_completedTrails',
              ),
              _buildPassportStatRow(
                'STATES VISITED',
                '$_visitedStates / 16',
              ),
              _buildPassportStatRow(
                'BADGES UNLOCKED',
                '$_unlockedBadges',
              ),
              _buildPassportStatRow(
                'POSTCARDS COLLECTED',
                '${postcards.length}',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPassportStatRow(
      String label,
      String value,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      decoration:
      const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color:
            Color(0xFFE0D8CA),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style:
              const TextStyle(
                color:
                passportGrey,
                fontSize: 8,
                letterSpacing: 1,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style:
            const TextStyle(
              color:
              passportBurgundy,
              fontSize: 13,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // PASSPORT NUMBER
  // ========================================================

  Widget _buildPassportNumber() {
    final id =
        _supabase.auth.currentUser?.id ??
            '';

    final shortId = id.length >= 8
        ? id
        .substring(0, 8)
        .toUpperCase()
        : id.toUpperCase();

    return Row(
      children: [
        const Text(
          'PASSPORT NO.',
          style:
          TextStyle(
            color:
            Color(0xFF8C8274),
            fontSize: 7,
            letterSpacing: 1.5,
            fontWeight:
            FontWeight.w800,
          ),
        ),

        const SizedBox(
          width: 10,
        ),

        Text(
          'MYGO-$shortId',
          style:
          const TextStyle(
            color:
            passportText,
            fontSize: 10,
            letterSpacing: 1.5,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ========================================================
  // STAMPS PAGE
  // ========================================================

  Widget _buildStampsPage() {
    return Container(
      color: passportCream,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter:
              _PaperSecurityPainter(),
            ),
          ),

          Padding(
            padding:
            const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                _buildPassportPageTitle(
                  'VISAS',
                  'MALAYSIA DESTINATION STAMPS',
                ),

                const SizedBox(
                  height: 6,
                ),

                Text(
                  '$_visitedStates OF 16 DESTINATIONS VISITED',
                  style:
                  const TextStyle(
                    color:
                    passportGrey,
                    fontSize: 8,
                    letterSpacing:
                    1.5,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  height: 15,
                ),

                Expanded(
                  child:
                  GridView.builder(
                    itemCount:
                    _passportStamps
                        .length,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:
                      3,
                      crossAxisSpacing:
                      8,
                      mainAxisSpacing:
                      10,
                      childAspectRatio:
                      0.95,
                    ),
                    itemBuilder:
                        (context,
                        index) {
                      final stamp =
                      _passportStamps[
                      index];

                      final state =
                      stamp['state']
                          .toString();

                      final short =
                      stamp['short']
                          .toString();

                      final unlocked =
                      _visitedStateNames
                          .contains(
                        state,
                      );

                      return _buildRealPassportStamp(
                        state,
                        short,
                        unlocked,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // REAL PASSPORT STAMP
  // ========================================================

  Widget _buildRealPassportStamp(
      String state,
      String short,
      bool unlocked,
      ) {
    return Transform.rotate(
      angle:
      unlocked ? -0.025 : 0,
      child: Opacity(
        opacity:
        unlocked ? 1 : 0.28,
        child: Container(
          decoration:
          BoxDecoration(
            shape:
            BoxShape.circle,
            border:
            Border.all(
              color: unlocked
                  ? passportBurgundy
                  : const Color(
                0xFF777777,
              ),
              width: 2,
            ),
          ),
          child: Stack(
            alignment:
            Alignment.center,
            children: [
              Container(
                margin:
                const EdgeInsets
                    .all(5),
                decoration:
                BoxDecoration(
                  shape:
                  BoxShape.circle,
                  border:
                  Border.all(
                    color: unlocked
                        ? passportBurgundy
                        : const Color(
                      0xFF777777,
                    ),
                    width: 1,
                  ),
                ),
              ),

              Positioned(
                top: 10,
                child: Text(
                  'MALAYSIA',
                  style:
                  TextStyle(
                    color: unlocked
                        ? passportBurgundy
                        : const Color(
                      0xFF777777,
                    ),
                    fontSize: 6,
                    letterSpacing:
                    1.3,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),

              Column(
                mainAxisAlignment:
                MainAxisAlignment
                    .center,
                children: [
                  Icon(
                    unlocked
                        ? Icons
                        .verified_rounded
                        : Icons
                        .lock_outline_rounded,
                    color: unlocked
                        ? passportBurgundy
                        : const Color(
                      0xFF777777,
                    ),
                    size: 18,
                  ),

                  const SizedBox(
                    height: 2,
                  ),

                  Text(
                    short,
                    style:
                    TextStyle(
                      color: unlocked
                          ? passportBurgundy
                          : const Color(
                        0xFF777777,
                      ),
                      fontSize: 12,
                      fontWeight:
                      FontWeight
                          .w900,
                    ),
                  ),
                ],
              ),

              Positioned(
                bottom: 9,
                left: 4,
                right: 4,
                child: Text(
                  state,
                  textAlign:
                  TextAlign.center,
                  maxLines: 2,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  TextStyle(
                    color: unlocked
                        ? passportGrey
                        : const Color(
                      0xFF999999,
                    ),
                    fontSize: 5.5,
                    letterSpacing:
                    0.3,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================================
  // POSTCARDS PAGE
  // ========================================================

  Widget _buildPostcardsPage() {
    return Container(
      color: passportCream,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter:
              _PaperSecurityPainter(),
            ),
          ),

          Padding(
            padding:
            const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                _buildPassportPageTitle(
                  'MEMORIES',
                  'COLLECTED TRAVEL POSTCARDS',
                ),

                const SizedBox(
                  height: 16,
                ),

                if (postcards.isEmpty)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisAlignment:
                        MainAxisAlignment
                            .center,
                        children: [
                          Container(
                            width: 90,
                            height: 65,
                            decoration:
                            BoxDecoration(
                              border:
                              Border.all(
                                color:
                                const Color(
                                  0xFFC7BDAE,
                                ),
                              ),
                              color:
                              const Color(
                                0xFFF1E9DB,
                              ),
                            ),
                            child:
                            const Icon(
                              Icons
                                  .photo_outlined,
                              color:
                              Color(
                                0xFF8C8274,
                              ),
                              size: 32,
                            ),
                          ),

                          const SizedBox(
                            height: 18,
                          ),

                          const Text(
                            'NO POSTCARDS YET',
                            style:
                            TextStyle(
                              color:
                              passportBurgundy,
                              fontSize: 12,
                              letterSpacing:
                              2,
                              fontWeight:
                              FontWeight
                                  .w900,
                            ),
                          ),

                          const SizedBox(
                            height: 6,
                          ),

                          const Text(
                            'Redeem postcards from the rewards store.',
                            textAlign:
                            TextAlign
                                .center,
                            style:
                            TextStyle(
                              color:
                              passportGrey,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child:
                    GridView.builder(
                      itemCount:
                      postcards
                          .length,
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount:
                        2,
                        crossAxisSpacing:
                        12,
                        mainAxisSpacing:
                        14,
                        childAspectRatio:
                        0.76,
                      ),
                      itemBuilder:
                          (context,
                          index) {
                        return _buildRealPostcard(
                          postcards[
                          index],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // REAL POSTCARD
  // ========================================================

  Widget _buildRealPostcard(
      Map<String, dynamic> postcard,
      ) {
    final image =
    postcard['image']?.toString();

    final place =
        postcard['place']?.toString() ??
            'Malaysia';

    return Transform.rotate(
      angle: 0.012,
      child: Container(
        padding:
        const EdgeInsets.all(7),
        color:
        const Color(0xFFFFFEF8),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Expanded(
              child:
              image != null &&
                  image.isNotEmpty
                  ? Image.network(
                image,
                width:
                double.infinity,
                fit: BoxFit
                    .cover,
                errorBuilder:
                    (
                    context,
                    error,
                    stackTrace,
                    ) {
                  return _postcardPlaceholder();
                },
              )
                  : _postcardPlaceholder(),
            ),

            const SizedBox(
              height: 7,
            ),

            Text(
              place.toUpperCase(),
              maxLines: 1,
              overflow:
              TextOverflow.ellipsis,
              style:
              const TextStyle(
                color:
                passportBurgundy,
                fontSize: 9,
                letterSpacing: 1,
                fontWeight:
                FontWeight.w900,
              ),
            ),

            const SizedBox(
              height: 3,
            ),

            const Text(
              'MALAYSIA',
              style:
              TextStyle(
                color:
                Color(0xFF8C8274),
                fontSize: 7,
                letterSpacing: 2,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // POSTCARD PLACEHOLDER
  // ========================================================

  Widget _postcardPlaceholder() {
    return Container(
      color:
      const Color(0xFFEDE5D6),
      child: const Center(
        child: Icon(
          Icons.landscape_outlined,
          color:
          Color(0xFF8C8274),
          size: 38,
        ),
      ),
    );
  }

  // ========================================================
  // ACHIEVEMENT PAGE
  // ========================================================

  Widget _buildAchievementPage() {
    return Container(
      color: passportCream,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter:
              _PaperSecurityPainter(),
            ),
          ),

          SingleChildScrollView(
            padding:
            const EdgeInsets.all(22),
            child: Column(
              children: [
                _buildPassportPageTitle(
                  'ENDORSEMENTS',
                  'TRAVEL ACHIEVEMENT RECORD',
                ),

                const SizedBox(
                  height: 20,
                ),

                Container(
                  width: 125,
                  height: 125,
                  decoration:
                  BoxDecoration(
                    shape:
                    BoxShape.circle,
                    border:
                    Border.all(
                      color:
                      passportBurgundy,
                      width: 2,
                    ),
                  ),
                  child: Container(
                    margin:
                    const EdgeInsets
                        .all(8),
                    decoration:
                    BoxDecoration(
                      shape:
                      BoxShape.circle,
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFFC5A75B,
                        ),
                        width: 2,
                      ),
                    ),
                    child:
                    const Center(
                      child: Icon(
                        Icons
                            .emoji_events_outlined,
                        color:
                        passportBurgundy,
                        size: 55,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                Text(
                  'LEVEL $_level TRAVELLER',
                  style:
                  const TextStyle(
                    color:
                    passportBurgundy,
                    fontSize: 19,
                    letterSpacing: 2,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  '$_xp XP EARNED',
                  style:
                  const TextStyle(
                    color:
                    passportGrey,
                    fontSize: 9,
                    letterSpacing: 2,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                Container(
                  decoration:
                  BoxDecoration(
                    border:
                    Border.all(
                      color:
                      passportBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildEndorsementRow(
                        'ATTRACTIONS',
                        '$_visitedAttractions',
                      ),
                      _buildEndorsementRow(
                        'TRAILS',
                        '$_completedTrails',
                      ),
                      _buildEndorsementRow(
                        'STATES',
                        '$_visitedStates / 16',
                      ),
                      _buildEndorsementRow(
                        'BADGES',
                        '$_unlockedBadges',
                      ),
                      _buildEndorsementRow(
                        'POSTCARDS',
                        '${postcards.length}',
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets
                      .all(15),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFF1E7D0,
                    ),
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFFC5A75B,
                      ),
                    ),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons
                            .travel_explore_rounded,
                        color:
                        passportBurgundy,
                        size: 30,
                      ),

                      SizedBox(
                        height: 8,
                      ),

                      Text(
                        'KEEP EXPLORING',
                        style:
                        TextStyle(
                          color:
                          passportBurgundy,
                          fontSize: 10,
                          letterSpacing:
                          2,
                          fontWeight:
                          FontWeight
                              .w900,
                        ),
                      ),

                      SizedBox(
                        height: 6,
                      ),

                      Text(
                        'Continue your journey across Malaysia and collect more destination stamps, memories and achievements.',
                        textAlign:
                        TextAlign
                            .center,
                        style:
                        TextStyle(
                          color:
                          passportGrey,
                          fontSize: 10,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                _buildOfficialSeal(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // ENDORSEMENT ROW
  // ========================================================

  Widget _buildEndorsementRow(
      String title,
      String value,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 11,
      ),
      decoration:
      const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color:
            Color(0xFFE0D8CA),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style:
              const TextStyle(
                color:
                passportGrey,
                fontSize: 8,
                letterSpacing:
                1.5,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),
          Text(
            value,
            style:
            const TextStyle(
              color:
              passportBurgundy,
              fontSize: 14,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================
  // OFFICIAL SEAL
  // ========================================================

  Widget _buildOfficialSeal() {
    return Container(
      width: 100,
      height: 100,
      decoration:
      BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color:
          passportBurgundy,
          width: 2,
        ),
      ),
      child: Container(
        margin:
        const EdgeInsets.all(6),
        decoration:
        BoxDecoration(
          shape:
          BoxShape.circle,
          border: Border.all(
            color:
            passportBurgundy,
            width: 1,
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment:
            MainAxisAlignment
                .center,
            children: [
              Icon(
                Icons
                    .verified_outlined,
                color:
                passportBurgundy,
                size: 25,
              ),
              SizedBox(
                height: 3,
              ),
              Text(
                'MY GO',
                style:
                TextStyle(
                  color:
                  passportBurgundy,
                  fontSize: 9,
                  letterSpacing:
                  2,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
              Text(
                'TRAVEL RECORD',
                style:
                TextStyle(
                  color:
                  passportGrey,
                  fontSize: 5,
                  letterSpacing:
                  1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================================
  // PASSPORT PHOTO
  // ========================================================

  Widget _buildPassportPhoto() {
    return Container(
      width: 92,
      height: 115,
      padding:
      const EdgeInsets.all(3),
      decoration:
      BoxDecoration(
        color:
        const Color(0xFFE7DDCC),
        border:
        Border.all(
          color:
          passportBurgundy,
          width: 1.5,
        ),
      ),
      child: ClipRect(
        child:
        _avatarUrl != null &&
            _avatarUrl!
                .trim()
                .isNotEmpty
            ? Image.network(
          _avatarUrl!,
          fit: BoxFit.cover,
          errorBuilder:
              (
              context,
              error,
              stackTrace,
              ) {
            return _defaultPassportPhoto();
          },
        )
            : _defaultPassportPhoto(),
      ),
    );
  }

  // ========================================================
  // DEFAULT PHOTO
  // ========================================================

  Widget _defaultPassportPhoto() {
    return Container(
      color:
      const Color(0xFFE8E0D3),
      child: const Center(
        child: Icon(
          Icons
              .person_outline_rounded,
          color:
          passportBurgundy,
          size: 48,
        ),
      ),
    );
  }

  // ========================================================
  // MRZ
  // ========================================================

  Widget _buildMrz() {
    final cleanName = _userName
        .toUpperCase()
        .replaceAll(' ', '<');

    final paddedName =
        '${cleanName}<<<<<<<<<<<<<<<<<<<<';

    final namePart =
    paddedName.substring(
      0,
      math.min(
        20,
        paddedName.length,
      ),
    );

    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 9,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(0xFFEDE8DC),
        border:
        Border.all(
          color:
          const Color(0xFFC9BEAC),
        ),
      ),
      child: Text(
        'P<MYS$namePart\n'
            'MYGO${_level.toString().padLeft(2, '0')}<<<<<<<<<<<<',
        maxLines: 2,
        style:
        const TextStyle(
          color:
          Color(0xFF29251F),
          fontFamily:
          'monospace',
          fontSize: 8,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  // ========================================================
  // PAGE HEADER
  // ========================================================

  Widget _buildPageHeader(
      String title,
      String subtitle,
      IconData icon,
      ) {
    return _buildPassportPageTitle(
      title,
      subtitle,
    );
  }

  // ========================================================
  // PAGE SELECTOR
  // ========================================================

  Widget _buildPageSelector() {
    return Row(
      mainAxisAlignment:
      MainAxisAlignment.center,
      children: List.generate(
        _passportPages.length,
            (index) {
          final selected =
              index == _currentPage;

          return GestureDetector(
            onTap: () {
              _pageController
                  .animateToPage(
                index,
                duration:
                const Duration(
                  milliseconds: 400,
                ),
                curve:
                Curves.easeInOut,
              );
            },
            child:
            AnimatedContainer(
              duration:
              const Duration(
                milliseconds: 250,
              ),
              margin:
              const EdgeInsets
                  .symmetric(
                horizontal: 4,
              ),
              width:
              selected ? 25 : 7,
              height: 7,
              decoration:
              BoxDecoration(
                color: selected
                    ? passportBurgundy
                    : const Color(
                  0xFFB7AA99,
                ),
                borderRadius:
                BorderRadius
                    .circular(10),
              ),
            ),
          );
        },
      ),
    );
  }

  // ========================================================
  // FOOTER
  // ========================================================

  Widget _buildFooter() {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 20,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.swipe_rounded,
            color:
            Color(0xFF8C8274),
            size: 16,
          ),

          const SizedBox(
            width: 6,
          ),

          const Expanded(
            child: Text(
              'SWIPE TO EXPLORE',
              style:
              TextStyle(
                color:
                passportGrey,
                fontSize: 8,
                letterSpacing:
                1.2,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),

          Text(
            '${_currentPage + 1} / ${_passportPages.length}',
            style:
            const TextStyle(
              color:
              passportBurgundy,
              fontSize: 10,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SECURITY PATTERN PAINTER
// ============================================================

class _PassportSecurityPainter
    extends CustomPainter {
  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final paint = Paint()
      ..color =
      const Color(0x18D6B45A)
      ..style =
          PaintingStyle.stroke
      ..strokeWidth = 0.7;

    for (
    double y = -size.height;
    y < size.height * 2;
    y += 28
    ) {
      final path = Path();

      for (
      double x = -50;
      x < size.width + 50;
      x += 20
      ) {
        path.lineTo(
          x,
          y +
              math.sin(
                x / 30,
              ) *
                  5,
        );
      }

      canvas.drawPath(
        path,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
      CustomPainter oldDelegate,
      ) {
    return false;
  }
}

// ============================================================
// PAPER SECURITY PATTERN
// ============================================================

class _PaperSecurityPainter
    extends CustomPainter {
  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final paint = Paint()
      ..color =
      const Color(0x10000000)
      ..style =
          PaintingStyle.stroke
      ..strokeWidth = 0.5;

    for (
    double y = 0;
    y < size.height;
    y += 20
    ) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }

    for (
    double x = 0;
    x < size.width;
    x += 20
    ) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
      CustomPainter oldDelegate,
      ) {
    return false;
  }
}