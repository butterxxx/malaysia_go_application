


import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/bottom_navbar.dart';
import 'create_new_trip_page.dart';
import 'upcoming_trips_page.dart';
import 'trip_invitations_page.dart';
import 'ongoing_trips_page_complete.dart';
import 'completed_trips_page_complete.dart';

class AITravelPlanHomePage extends StatefulWidget {
  const AITravelPlanHomePage({super.key});

  @override
  State<AITravelPlanHomePage> createState() =>
      _AITravelPlanHomePageState();
}

class _AITravelPlanHomePageState
    extends State<AITravelPlanHomePage> {

  final SupabaseClient supabase =
      Supabase.instance.client;

  int upcomingCount = 0;
  int ongoingCount = 0;
  int completedCount = 0;

  bool countsLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTripCounts();
  }

  Future<void> _loadTripCounts() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        upcomingCount = 0;
        ongoingCount = 0;
        completedCount = 0;
        countsLoading = false;
      });

      return;
    }

    if (mounted) {
      setState(() {
        countsLoading = true;
      });
    }

    try {
      // --------------------------------------------------------
      // 1. Trips owned by the current user.
      // --------------------------------------------------------
      final List<dynamic> ownedRaw =
      await supabase
          .from('trips')
          .select('id, trip_status, is_deleted')
          .eq('user_id', user.id)
          .eq('is_deleted', false);

      final List<Map<String, dynamic>> ownedTrips =
      ownedRaw
          .whereType<Map>()
          .map(
            (raw) =>
        Map<String, dynamic>.from(raw),
      )
          .toList();

      final Set<String> ownedTripIds =
      ownedTrips
          .map(
            (trip) =>
            (trip['id'] ?? '')
                .toString()
                .trim(),
      )
          .where(
            (id) => id.isNotEmpty,
      )
          .toSet();

      // --------------------------------------------------------
      // 2. Trips the user joined through accepted membership.
      //    trip_members is the source of truth for joined trips.
      // --------------------------------------------------------
      final List<dynamic> memberRows =
      await supabase
          .from('trip_members')
          .select('trip_id')
          .eq('user_id', user.id);

      final List<String> joinedTripIds =
      memberRows
          .whereType<Map>()
          .map(
            (row) =>
            (row['trip_id'] ?? '')
                .toString()
                .trim(),
      )
          .where(
            (tripId) =>
        tripId.isNotEmpty &&
            !ownedTripIds.contains(tripId),
      )
          .toSet()
          .toList();

      final List<Map<String, dynamic>> allTrips = [
        ...ownedTrips,
      ];

      if (joinedTripIds.isNotEmpty) {
        final List<dynamic> joinedRaw =
        await supabase
            .from('trips')
            .select('id, trip_status, is_deleted')
            .inFilter(
          'id',
          joinedTripIds,
        )
            .eq('is_deleted', false);

        allTrips.addAll(
          joinedRaw
              .whereType<Map>()
              .map(
                (raw) =>
            Map<String, dynamic>.from(raw),
          ),
        );
      }

      // --------------------------------------------------------
      // 3. Remove any duplicate trip IDs defensively.
      // --------------------------------------------------------
      final Map<String, Map<String, dynamic>> uniqueTrips =
      <String, Map<String, dynamic>>{};

      for (final trip in allTrips) {
        final String id =
        (trip['id'] ?? '')
            .toString()
            .trim();

        if (id.isNotEmpty) {
          uniqueTrips[id] = trip;
        }
      }

      final trips =
      uniqueTrips.values.where(
            (trip) =>
        trip['is_deleted'] != true,
      ).toList();

      // --------------------------------------------------------
      // 4. Dynamic lifecycle counts.
      // --------------------------------------------------------
      final int upcoming =
          trips.where(
                (trip) {
              final status =
              (trip['trip_status'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();

              return status == 'preparing' ||
                  status == 'ready';
            },
          ).length;

      final int ongoing =
          trips.where(
                (trip) =>
            (trip['trip_status'] ?? '')
                .toString()
                .trim()
                .toLowerCase() ==
                'ongoing',
          ).length;

      final int completed =
          trips.where(
                (trip) =>
            (trip['trip_status'] ?? '')
                .toString()
                .trim()
                .toLowerCase() ==
                'completed',
          ).length;

      if (!mounted) return;

      setState(() {
        upcomingCount = upcoming;
        ongoingCount = ongoing;
        completedCount = completed;
        countsLoading = false;
      });
    } catch (e, st) {
      debugPrint(
        '[AITravelPlanHome] '
            'load trip counts error: $e\n$st',
      );

      if (!mounted) return;

      setState(() {
        countsLoading = false;
      });
    }
  }

  String _tripCountText(
      int count, {
        required String singular,
        required String plural,
      }) {
    if (countsLoading) {
      return 'Loading...';
    }

    return count == 1
        ? '1 $singular'
        : '$count $plural';
  }

  // ============================================================
  // COLORS
  // ============================================================

  static const Color primaryBlue =
  Color(0xFF3289F5);

  static const Color darkBlue =
  Color(0xFF07195B);

  static const Color lightBlue =
  Color(0xFFEFF8FF);

  static const Color borderBlue =
  Color(0xFFBBDFFF);

  static const Color textGrey =
  Color(0xFF6D7690);

  static const Color green =
  Color(0xFF55B963);

  static const Color purple =
  Color(0xFFA968FF);


  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,

      // Important:
      // allows page content to extend behind floating navbar
      extendBody: true,

      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [

            // ====================================================
            // MAIN PAGE CONTENT
            // ====================================================

            Positioned.fill(
              child: Column(
                children: [

                  _buildTopHeader(),

                  Expanded(
                    child:
                    SingleChildScrollView(
                      // Extra bottom padding is important
                      // so Completed Trips will not be hidden
                      // behind the bottom navbar.
                      padding:
                      const EdgeInsets.fromLTRB(
                        18,
                        10,
                        18,
                        125,
                      ),
                      child: Column(
                        children: [

                          _buildHeroBanner(),

                          const SizedBox(
                            height: 18,
                          ),

                          _buildCreateNewTripCard(),

                          const SizedBox(
                            height: 12,
                          ),

                          _buildUpcomingTripsCard(),

                          const SizedBox(
                            height: 12,
                          ),

                          _buildOngoingTripsCard(),

                          const SizedBox(
                            height: 12,
                          ),

                          _buildCompletedTripsCard(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),


            // ====================================================
            // SHARED MALAYSIA GO BOTTOM NAVBAR
            // ====================================================

            const Align(
              alignment:
              Alignment.bottomCenter,
              child:
              MalaysiaGoBottomNavBar(
                currentIndex: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }


  // ============================================================
  // TOP HEADER
  // ============================================================

  Widget _buildTopHeader() {
    return Container(
      padding:
      const EdgeInsets.fromLTRB(
        18,
        12,
        18,
        10,
      ),
      color:
      Colors.white,
      child:
      Row(
        children: [

          // ======================================================
          // BACK BUTTON
          // ======================================================

          _buildCircleIconButton(
            icon:
            Icons.arrow_back_ios_new_rounded,
            onTap: () {
              Navigator.maybePop(
                context,
              );
            },
          ),

          const SizedBox(
            width: 12,
          ),


          // ======================================================
          // TITLE
          // ======================================================

          const Expanded(
            child:
            Column(
              children: [

                Text(
                  'AI Travel Plan',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontSize: 20,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    darkBlue,
                  ),
                ),

                SizedBox(
                  height: 2,
                ),

                Text(
                  'Plan smarter, travel better ✨',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontSize: 11,
                    color:
                    textGrey,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            width: 12,
          ),


          // ======================================================
          // TRIP INVITATIONS BUTTON
          // ======================================================

          _buildInvitationIconButton(),
        ],
      ),
    );
  }


  Widget _buildCircleIconButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor =
        darkBlue,
  }) {
    return Material(
      color:
      Colors.white,
      elevation: 2,
      shadowColor:
      Colors.black12,
      shape:
      const CircleBorder(),
      child:
      InkWell(
        customBorder:
        const CircleBorder(),
        onTap:
        onTap,
        child:
        SizedBox(
          width: 42,
          height: 42,
          child:
          Icon(
            icon,
            size: 20,
            color:
            iconColor,
          ),
        ),
      ),
    );
  }



  // ============================================================
  // TRIP INVITATIONS ICON
  // ============================================================

  Widget _buildInvitationIconButton() {
    return Material(
      color:
      Colors.white,
      elevation: 2,
      shadowColor:
      Colors.black12,
      shape:
      const CircleBorder(),
      child:
      InkWell(
        customBorder:
        const CircleBorder(),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const TripInvitationsPage(),
            ),
          );

          if (!mounted) return;
          await _loadTripCounts();
        },
        child:
        const SizedBox(
          width: 42,
          height: 42,
          child:
          Icon(
            Icons
                .mark_email_unread_rounded,
            size: 21,
            color:
            purple,
          ),
        ),
      ),
    );
  }


  // ============================================================
  // HERO BANNER
  // ============================================================

  Widget _buildHeroBanner() {
    return Container(
      width:
      double.infinity,
      height: 188,
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFDDF3FF,
        ),
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFC9E9FF,
          ),
        ),
      ),
      child:
      ClipRRect(
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        child:
        Stack(
          children: [

            // ====================================================
            // DECORATIVE CIRCLES
            // ====================================================

            Positioned(
              right: -40,
              top: -50,
              child:
              Container(
                width: 150,
                height: 150,
                decoration:
                BoxDecoration(
                  shape:
                  BoxShape.circle,
                  color:
                  Colors.white.withOpacity(
                    0.35,
                  ),
                ),
              ),
            ),

            Positioned(
              right: 50,
              bottom: -60,
              child:
              Container(
                width: 130,
                height: 130,
                decoration:
                BoxDecoration(
                  shape:
                  BoxShape.circle,
                  color:
                  Colors.white.withOpacity(
                    0.22,
                  ),
                ),
              ),
            ),


            // ====================================================
            // LEFT TEXT
            // ====================================================

            const Positioned(
              left: 18,
              top: 24,
              right: 145,
              child:
              Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  Text(
                    'Where would\nyou like to go next?',
                    style:
                    TextStyle(
                      fontSize: 21,
                      height: 1.10,
                      fontWeight:
                      FontWeight.w900,
                      color:
                      darkBlue,
                    ),
                  ),

                  SizedBox(
                    height: 10,
                  ),

                  Text(
                    'Let AI create the perfect itinerary\nfor your Malaysia adventure.',
                    style:
                    TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color:
                      Color(
                        0xFF35426C,
                      ),
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),


            // ====================================================
            // MAIN IMAGE PLACEHOLDER
            // ====================================================

            Positioned(
              right: 5,
              bottom: 0,
              top: 3,
              child:
              SizedBox(
                width: 210,
                height: 240,

                // Later:
                //
                child: Image.asset(
                  'assets/images/tiger_seeMap.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),


            // ====================================================
            // LANDMARK / SCENERY PLACEHOLDER
            // ====================================================

            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child:
              Container(
                height: 42,
                decoration:
                BoxDecoration(
                  gradient:
                  LinearGradient(
                    begin:
                    Alignment.topCenter,
                    end:
                    Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.green.withOpacity(
                        0.08,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  // ============================================================
  // CREATE NEW TRIP
  // ============================================================

  Widget _buildCreateNewTripCard() {
    return InkWell(
      borderRadius: BorderRadius.circular(
        20,
      ),

      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
            const CreateNewTripPage(),
          ),
        );

        if (!mounted) return;
        await _loadTripCounts();
      },

      child:
      Container(
        width:
        double.infinity,
        height: 120,
        decoration:
        BoxDecoration(
          color:
          lightBlue,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          border:
          Border.all(
            color:
            borderBlue,
            width: 1.2,
          ),
        ),

        child:
        Row(
          children: [

            // ====================================================
            // IMAGE PLACEHOLDER
            // ====================================================

            SizedBox(
              width: 112,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  4,
                  8,
                  0,
                  4,
                ),
                child: Image.asset(
                  'assets/images/tigerBag.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                ),
              ),
            ),

            const SizedBox(
              width: 5,
            ),


            // ====================================================
            // CONTENT
            // ====================================================

            Expanded(
              child:
              Row(
                children: [

                  Expanded(
                    child:
                    Column(
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [

                        Row(
                          children: [

                            Container(
                              width: 30,
                              height: 30,
                              decoration:
                              BoxDecoration(
                                color:
                                primaryBlue,
                                borderRadius:
                                BorderRadius.circular(
                                  9,
                                ),
                              ),
                              child:
                              const Icon(
                                Icons.auto_awesome,
                                color:
                                Colors.white,
                                size: 17,
                              ),
                            ),

                            const SizedBox(
                              width: 9,
                            ),

                            const Flexible(
                              child:
                              Text(
                                'Create New Trip',
                                overflow:
                                TextOverflow.ellipsis,
                                style:
                                TextStyle(
                                  fontSize: 15,
                                  fontWeight:
                                  FontWeight.w800,
                                  color:
                                  darkBlue,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(
                          height: 10,
                        ),

                        const Text(
                          'Start a new AI-powered itinerary',
                          maxLines: 2,
                          overflow:
                          TextOverflow.ellipsis,
                          style:
                          TextStyle(
                            fontSize: 10.5,
                            color:
                            textGrey,
                            fontWeight:
                            FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    width: 6,
                  ),

                  _buildArrowButton(),

                  const SizedBox(
                    width: 12,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }



  // ============================================================
  // UPCOMING TRIPS
  // ============================================================

  Widget _buildUpcomingTripsCard() {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const UpcomingTripsPage(),
          ),
        );

        if (!mounted) return;
        await _loadTripCounts();
      },
      child: Container(
        width: double.infinity,
        height: 108,
        padding: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFFFE8B7),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  6,
                  7,
                  2,
                  5,
                ),
                child: Image.asset(
                  'assets/images/upcoming_trips.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  errorBuilder: (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return const Center(
                      child: Icon(
                        Icons.event_available_rounded,
                        color: Color(0xFFFFB13B),
                        size: 48,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFB13B),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.event_available_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 9),
                      const Flexible(
                        child: Text(
                          'Upcoming Trips',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: darkBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Prepare trips before your adventure starts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: textGrey,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1D2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _tripCountText(
                        upcomingCount,
                        singular: 'Upcoming Trip',
                        plural: 'Upcoming Trips',
                      ),
                      style: const TextStyle(
                        color: Color(0xFFB97700),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildArrowButton(),
          ],
        ),
      ),
    );
  }



  // ============================================================
  // ONGOING TRIPS
  // ============================================================

  Widget _buildOngoingTripsCard() {
    return InkWell(
      borderRadius:
      BorderRadius.circular(
        20,
      ),

      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const OngoingTripsPage(),
          ),
        );

        if (!mounted) return;
        await _loadTripCounts();
      },

      child:
      Container(
        width:
        double.infinity,
        height: 108,
        padding:
        const EdgeInsets.only(
          right: 12,
        ),
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFE8EBF0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color:
              Colors.black.withOpacity(
                0.04,
              ),
              blurRadius: 12,
              offset:
              const Offset(
                0,
                4,
              ),
            ),
          ],
        ),

        child:
        Row(
          children: [

            SizedBox(
              width: 112,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  4,
                  6,
                  0,
                  4,
                ),
                child: Image.asset(
                  'assets/images/luggage.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                ),
              ),
            ),

            const SizedBox(
              width: 5,
            ),

            Expanded(
              child:
              Column(
                mainAxisAlignment:
                MainAxisAlignment.center,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  Row(
                    children: [

                      Container(
                        width: 29,
                        height: 29,
                        decoration:
                        BoxDecoration(
                          color:
                          green,
                          borderRadius:
                          BorderRadius.circular(
                            8,
                          ),
                        ),
                        child:
                        const Icon(
                          Icons.luggage_rounded,
                          color:
                          Colors.white,
                          size: 17,
                        ),
                      ),

                      const SizedBox(
                        width: 9,
                      ),

                      const Flexible(
                        child:
                        Text(
                          'Ongoing Trips',
                          overflow:
                          TextOverflow.ellipsis,
                          style:
                          TextStyle(
                            fontSize: 15,
                            fontWeight:
                            FontWeight.w800,
                            color:
                            darkBlue,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 7,
                  ),

                  const Text(
                    'Continue your current adventure',
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    TextStyle(
                      fontSize: 10.5,
                      color:
                      textGrey,
                    ),
                  ),

                  const SizedBox(
                    height: 7,
                  ),

                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFE6F8E8,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        20,
                      ),
                    ),
                    child:
                    Text(
                      _tripCountText(
                        ongoingCount,
                        singular: 'Active Trip',
                        plural: 'Active Trips',
                      ),
                      style:
                      const TextStyle(
                        color:
                        Color(
                          0xFF3C9B48,
                        ),
                        fontSize: 10,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            _buildArrowButton(),
          ],
        ),
      ),
    );
  }


  // ============================================================
  // COMPLETED TRIPS
  // ============================================================

  Widget _buildCompletedTripsCard() {
    return InkWell(
      borderRadius:
      BorderRadius.circular(
        20,
      ),

      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const CompletedTripsPage(),
          ),
        );

        if (!mounted) return;
        await _loadTripCounts();
      },

      child:
      Container(
        width:
        double.infinity,
        height: 108,
        padding:
        const EdgeInsets.only(
          right: 12,
        ),
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFE8EBF0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color:
              Colors.black.withOpacity(
                0.04,
              ),
              blurRadius: 12,
              offset:
              const Offset(
                0,
                4,
              ),
            ),
          ],
        ),

        child:
        Row(
          children: [

            SizedBox(
              width: 112,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  4,
                  6,
                  0,
                  4,
                ),
                child: Image.asset(
                  'assets/images/polario.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                ),
              ),
            ),

            const SizedBox(
              width: 5,
            ),

            Expanded(
              child:
              Column(
                mainAxisAlignment:
                MainAxisAlignment.center,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [

                  Row(
                    children: [

                      Container(
                        width: 29,
                        height: 29,
                        decoration:
                        BoxDecoration(
                          color:
                          purple,
                          borderRadius:
                          BorderRadius.circular(
                            8,
                          ),
                        ),
                        child:
                        const Icon(
                          Icons.photo_library_rounded,
                          color:
                          Colors.white,
                          size: 17,
                        ),
                      ),

                      const SizedBox(
                        width: 9,
                      ),

                      const Flexible(
                        child:
                        Text(
                          'Completed Trips',
                          overflow:
                          TextOverflow.ellipsis,
                          style:
                          TextStyle(
                            fontSize: 15,
                            fontWeight:
                            FontWeight.w800,
                            color:
                            darkBlue,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 7,
                  ),

                  const Text(
                    'View your past journeys and memories',
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    TextStyle(
                      fontSize: 10.5,
                      height: 1.25,
                      color:
                      textGrey,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFF4EAFE,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        20,
                      ),
                    ),
                    child:
                    Text(
                      _tripCountText(
                        completedCount,
                        singular: 'Trip',
                        plural: 'Trips',
                      ),
                      style:
                      const TextStyle(
                        color:
                        purple,
                        fontSize: 10,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            _buildArrowButton(),
          ],
        ),
      ),
    );
  }


  // ============================================================
  // ARROW BUTTON
  // ============================================================

  Widget _buildArrowButton() {
    return Container(
      width: 38,
      height: 38,
      decoration:
      BoxDecoration(
        shape:
        BoxShape.circle,
        color:
        Colors.white,
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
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
      const Icon(
        Icons.arrow_forward_rounded,
        color:
        darkBlue,
        size: 20,
      ),
    );
  }
}




