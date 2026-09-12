import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class DigitalTravelPassportPage extends StatefulWidget {
  const DigitalTravelPassportPage({super.key});

  @override
  State<DigitalTravelPassportPage> createState() =>
      _DigitalTravelPassportPageState();
}

class _DigitalTravelPassportPageState
    extends State<DigitalTravelPassportPage> {
  static const Color purple = Color(0xFF6D28D9);
  static const Color darkPurple = Color(0xFF4C1D95);
  static const Color lightPurple = Color(0xFFF5F3FF);
  static const Color gold = Color(0xFFF59E0B);
  static const Color darkText = Color(0xFF172033);
  static const Color greyText = Color(0xFF64748B);
  static const Color background = Color(0xFFF8FAFC);
  static const Color paper = Color(0xFFFFFCF5);

  final SupabaseClient _supabase =
      Supabase.instance.client;

  bool _loading = true;

  String _userName = 'Traveller';
  String _email = '';
  String _role = 'user';
  String? _avatarUrl;
  int _xp = 0;
  int _visitedAttractions = 0;
  int _completedTrails = 0;
  int _visitedStates = 0;
  int _unlockedBadges = 0;
  int get _level => (_xp ~/ 200) + 1;

  @override
  void initState() {
    super.initState();
    _loadPassportData();
  }

  Future<void> _loadPassportData() async {
    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _loading = false;
        });

        return;
      }

      // ============================================================
      // PROFILE
      // ============================================================

      final profile = await _supabase
          .from('profiles')
          .select('full_name, email, role, avatar_url, xp')
          .eq('id', user.id)
          .maybeSingle();

      // ============================================================
      // VERIFIED CHECK-INS
      // ============================================================

      final checkinResponse = await _supabase
          .from('trip_checkins')
          .select('''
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
        ''')
          .eq('user_id', user.id)
          .eq('is_verified', true);

      final checkins =
      List<Map<String, dynamic>>.from(checkinResponse as List);

      // Get unique places visited.
      final uniquePlaces = <String, Map<String, dynamic>>{};

      for (final checkin in checkins) {
        final itineraryItem = checkin['itinerary_items'];

        if (itineraryItem == null) continue;

        final place = itineraryItem['places'];

        if (place == null) continue;

        final placeId = place['id'];

        if (placeId != null) {
          uniquePlaces[placeId.toString()] =
          Map<String, dynamic>.from(place);
        }
      }

      // Get unique states visited.
      final visitedStates = uniquePlaces.values
          .map((place) => place['state'])
          .where(
            (state) =>
        state != null &&
            state.toString().trim().isNotEmpty,
      )
          .map((state) => state.toString())
          .toSet()
          .length;

      // ============================================================
      // COMPLETED TRAILS
      // ============================================================

      final trailResponse = await _supabase
          .from('user_trails')
          .select('id')
          .eq('user_id', user.id)
          .eq('is_completed', true);

      // ============================================================
      // UNLOCKED BADGES
      // ============================================================

      final badgeResponse = await _supabase
          .from('user_badges')
          .select('id')
          .eq('user_id', user.id);

      // ============================================================
      // POSTCARDS
      // ============================================================

      final postcardResponse = await _supabase
          .from('passport_postcards')
          .select('''
          id,
          state,
          title,
          description,
          image_url,
          unlocked_at,
          place_id,
          places (
            id,
            name,
            city,
            state
          )
        ''')
          .eq('user_id', user.id)
          .order('unlocked_at', ascending: false);

      final loadedPostcards =
      List<Map<String, dynamic>>.from(
        postcardResponse as List,
      );

      // ============================================================
      // UPDATE SCREEN
      // ============================================================

      if (!mounted) return;

      setState(() {
        if (profile != null) {
          _userName =
              profile['full_name'] ?? 'Traveller';

          _email =
              profile['email'] ?? user.email ?? '';

          _role =
              profile['role'] ?? 'user';

          _avatarUrl =
          profile['avatar_url'];

          _xp =
              profile['xp'] ?? 0;
        } else {
          _email = user.email ?? '';
        }

        _visitedAttractions =
            uniquePlaces.length;

        _visitedStates =
            visitedStates;

        _completedTrails =
            (trailResponse as List).length;

        _unlockedBadges =
            (badgeResponse as List).length;

        postcards.clear();
        postcards.addAll(
          loadedPostcards.map((postcard) {
            final place =
            postcard['places'];

            return {
              'state':
              postcard['state'] ??
                  place?['state'] ??
                  'MALAYSIA',

              'place':
              place?['name'] ??
                  postcard['title'] ??
                  'Unknown Place',

              'image':
              postcard['image_url'],

              'collected': true,
            };
          }),
        );

        _loading = false;
      });
    } catch (e) {
      debugPrint(
        'Passport loading error: $e',
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }
  // Sample postcard collection.
  // You can later replace this with your Supabase passport_postcards data.
  final List<Map<String, dynamic>> postcards = const [
    {
      'state': 'MELAKA',
      'place': 'Jonker Street',
      'image':
      'https://images.unsplash.com/photo-1590059301828-56eb0c242050?w=800&q=85',
      'collected': true,
    },
    {
      'state': 'PENANG',
      'place': 'George Town',
      'image':
      'https://images.unsplash.com/photo-1562678685-586316403223?w=800&q=85',
      'collected': true,
    },
    {
      'state': 'SELANGOR',
      'place': 'Batu Caves',
      'image':
      'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?w=800&q=85',
      'collected': true,
    },
    {
      'state': 'SABAH',
      'place': 'Mount Kinabalu',
      'image':
      'https://images.unsplash.com/photo-1528181304800-259b08848526?w=800&q=85',
      'collected': false,
    },
  ];

  final List<Map<String, dynamic>> stamps = const [
    {
      'state': 'MELAKA',
      'place': 'Jonker Street',
      'icon': Icons.account_balance,
      'unlocked': true,
    },
    {
      'state': 'PENANG',
      'place': 'George Town',
      'icon': Icons.palette,
      'unlocked': true,
    },
    {
      'state': 'SELANGOR',
      'place': 'Batu Caves',
      'icon': Icons.temple_hindu,
      'unlocked': true,
    },
    {
      'state': 'SABAH',
      'place': 'Mount Kinabalu',
      'icon': Icons.landscape,
      'unlocked': false,
    },
    {
      'state': 'SARAWAK',
      'place': 'Kuching',
      'icon': Icons.forest,
      'unlocked': false,
    },
    {
      'state': 'PERAK',
      'place': 'Ipoh',
      'icon': Icons.location_city,
      'unlocked': false,
    },
  ];

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: background,
        foregroundColor: darkText,
        centerTitle: false,
        title: const Text(
          'Digital Travel Passport',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(
        color: purple,
        onRefresh: _loadPassportData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _buildPassportCover(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Traveller Information',
              'Your digital passport identity',
            ),

            const SizedBox(height: 12),

            _buildTravellerInformation(),

            const SizedBox(height: 28),

            _buildSectionTitle(
              'Journey Summary',
              'Your travel achievements so far',
            ),

            const SizedBox(height: 12),

            _buildJourneySummary(),

            const SizedBox(height: 28),

            _buildSectionTitle(
              'Passport Stamps',
              'Collect stamps as you explore Malaysia',
            ),

            const SizedBox(height: 12),

            _buildPassportStamps(),

            const SizedBox(height: 28),

            _buildSectionTitle(
              'Postcard Book',
              'Keep your favourite travel memories',
            ),

            const SizedBox(height: 12),

            _buildPostcardBook(),

            const SizedBox(height: 28),

            _buildMilestoneCard(),

            const SizedBox(height: 28),

            _buildPassportFooter(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PASSPORT COVER
  // ============================================================

  Widget _buildPassportCover() {
    return Container(
      height: 290,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            darkPurple,
            purple,
            Color(0xFF7C3AED),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: purple.withOpacity(0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            right: -35,
            top: -35,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withOpacity(0.08),
                  width: 20,
                ),
              ),
            ),
          ),

          Positioned(
            left: -50,
            bottom: -60,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withOpacity(0.07),
                  width: 18,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.2),
                        ),
                      ),
                      child: const Icon(
                        Icons.flight_takeoff_rounded,
                        color: Colors.white,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MALAYSIA GO',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'DIGITAL TRAVEL PASSPORT',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const Spacer(),

                const Text(
                  'TRAVELLER',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _userName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    _buildCoverInfo(
                      'LEVEL',
                      '$_level',
                    ),
                    const SizedBox(width: 28),
                    _buildCoverInfo(
                      'ROLE',
                      _role.toUpperCase(),
                    ),
                    const SizedBox(width: 28),
                    _buildCoverInfo(
                      'XP',
                      '${_xp}',
                    ),
                  ],
                ),

                const Spacer(),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'MALAYSIA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: gold,
                          width: 2,
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          'MY\nGO',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 8,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // TRAVELLER INFORMATION
  // ============================================================
  Widget _buildTravellerInformation() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: lightPurple,
              shape: BoxShape.circle,
              border: Border.all(
                color: purple.withOpacity(0.15),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: purple,
              size: 30,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _userName,
                  style: const TextStyle(
                    color: darkText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _role.toUpperCase(),
                  style: const TextStyle(
                    color: greyText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      size: 15,
                      color: gold,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Malaysia Explorer',
                      style: TextStyle(
                        color: purple,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: lightPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'LV.$_level',
              style: const TextStyle(
                color: purple,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // JOURNEY SUMMARY
  // ============================================================
  Widget _buildJourneySummary() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
        ),
      ),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.65,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        children: [
          _buildJourneyStat(
            Icons.location_on_rounded,
            '$_visitedAttractions',
            'Attractions',
          ),
          _buildJourneyStat(
            Icons.route_rounded,
            '$_completedTrails',
            'Trails',
          ),
          _buildJourneyStat(
            Icons.map_rounded,
            '$_visitedStates',
            'States',
          ),
          _buildJourneyStat(
            Icons.emoji_events_rounded,
            '$_unlockedBadges',
            'Badges',
          ),
        ],
      ),
    );
  }
  Widget _buildJourneyStat(
      IconData icon,
      String value,
      String label,
      ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: lightPurple,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: purple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: purple,
              size: 20,
            ),
          ),

          const SizedBox(width: 10),

          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: darkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: greyText,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PASSPORT STAMPS
  // ============================================================

  Widget _buildPassportStamps() {
    final unlockedCount =
        stamps.where((stamp) => stamp['unlocked'] == true).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE7E1D5),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_activity_rounded,
                color: purple,
                size: 21,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'COLLECTED STAMPS',
                  style: TextStyle(
                    color: darkText,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ),
              Text(
                '$unlockedCount / ${stamps.length}',
                style: const TextStyle(
                  color: purple,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          GridView.builder(
            itemCount: stamps.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: 0.86,
            ),
            itemBuilder: (context, index) {
              final stamp = stamps[index];

              return _buildStamp(
                stateValue: stamp['state'],
                place: stamp['place'],
                icon: stamp['icon'],
                unlocked: stamp['unlocked'],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStamp({
        required String stateValue,
        required String place,
        required IconData icon,
        required bool unlocked,
      }) {
    return Column(
      children: [
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: unlocked
                    ? purple.withOpacity(0.08)
                    : Colors.grey.withOpacity(0.06),
                border: Border.all(
                  color: unlocked
                      ? purple.withOpacity(0.55)
                      : Colors.grey.withOpacity(0.25),
                  width: 2,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: unlocked
                            ? purple.withOpacity(0.3)
                            : Colors.grey.withOpacity(0.2),
                      ),
                    ),
                  ),

                  Icon(
                    unlocked ? icon : Icons.lock_rounded,
                    color: unlocked
                        ? purple
                        : Colors.grey.shade400,
                    size: 27,
                  ),

                  if (unlocked)
                    Positioned(
                      bottom: 13,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          stateValue,
                          style: const TextStyle(
                            color: purple,
                            fontSize: 7,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 6),

        Text(
          place,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: unlocked ? darkText : greyText,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // POSTCARD BOOK
  // ============================================================

  Widget _buildPostcardBook() {
    final collected =
        postcards.where((postcard) => postcard['collected'] == true).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE7E1D5),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: gold.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.photo_library_rounded,
                  color: gold,
                  size: 22,
                ),
              ),

              const SizedBox(width: 11),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MY POSTCARD COLLECTION',
                      style: TextStyle(
                        color: darkText,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Memories from places you have visited',
                      style: TextStyle(
                        color: greyText,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),

              Text(
                '$collected',
                style: const TextStyle(
                  color: purple,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          GridView.builder(
            itemCount: postcards.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 14,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              return _buildPostcard(postcards[index]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPostcard(Map<String, dynamic> postcard) {
    final bool collected = postcard['collected'] == true;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (collected)
                    Image.network(
                      postcard['image'],
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: lightPurple,
                          child: const Icon(
                            Icons.image_not_supported_rounded,
                            color: purple,
                          ),
                        );
                      },
                    )
                  else
                    Container(
                      color: const Color(0xFFE5E7EB),
                      child: const Center(
                        child: Icon(
                          Icons.lock_outline_rounded,
                          color: Colors.grey,
                          size: 30,
                        ),
                      ),
                    ),

                  if (collected)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: purple,
                          size: 15,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  postcard['state'],
                  style: const TextStyle(
                    color: purple,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  postcard['place'],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: darkText,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MILESTONE
  // ============================================================

  Widget _buildMilestoneCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            lightPurple,
            Colors.white,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: purple.withOpacity(0.12),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: gold.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: gold,
              size: 29,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TRAVEL MILESTONE',
                  style: TextStyle(
                    color: purple,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _visitedStates >= 9
                      ? 'Malaysia Explorer'
                      : 'Keep Exploring!',
                  style: const TextStyle(
                    color: darkText,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  '$_visitedStates states discovered so far',
                  style: const TextStyle(
                    color: greyText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
      String title,
      String subtitle,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: darkText,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: greyText,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // FOOTER
  // ============================================================

  Widget _buildPassportFooter() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            vertical: 20,
            horizontal: 16,
          ),
          decoration: BoxDecoration(
            color: darkPurple,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: gold,
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.flight_takeoff_rounded,
                  color: gold,
                  size: 25,
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'KEEP EXPLORING MALAYSIA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Every destination becomes part of your story.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'MALAYSIA GO • DIGITAL TRAVEL PASSPORT',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: greyText,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }
}