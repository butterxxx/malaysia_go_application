import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class ItineraryPage extends StatefulWidget {
  const ItineraryPage({
    super.key,
  });

  @override
  State<ItineraryPage> createState() => _ItineraryPageState();
}

class _ItineraryPageState extends State<ItineraryPage>
    with SingleTickerProviderStateMixin {
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);
  static const Color softBlue = Color(0xFFF3F8FF);

  late TabController _tabController;

  bool _loadingTrips = true;
  bool _loadingTrails = true;

  List<Map<String, dynamic>> _myTrips = [];
  List<Map<String, dynamic>> _tourismTrails = [];

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 2,
      vsync: this,
    );

    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD BOTH TABS
  // ============================================================

  Future<void> _loadData() async {
    await Future.wait([
      _loadMyTrips(),
      _loadTourismTrails(),
    ]);
  }

  // ============================================================
  // MY TRIPS
  //
  // SOURCE:
  // trips
  //
  // This represents the user's AI-generated / saved itinerary.
  // ============================================================

  Future<void> _loadMyTrips() async {
    if (!mounted) return;

    setState(() {
      _loadingTrips = true;
    });

    try {
      final User? user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _myTrips = [];
          _loadingTrips = false;
        });

        return;
      }

      debugPrint('');
      debugPrint('========================================');
      debugPrint('             LOADING MY TRIPS');
      debugPrint('========================================');
      debugPrint('User ID: ${user.id}');

      final response = await DatabaseLink.client
          .from('trips')
          .select('''
            id,
            user_id,
            trip_name,
            destination_city,
            destination_state,
            duration_days,
            travel_style,
            trip_status,
            is_deleted,
            created_at
          ''')
          .eq('user_id', user.id)
          .eq('is_deleted', false)
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> trips =
      List<Map<String, dynamic>>.from(response);

      debugPrint('My trips found: ${trips.length}');

      if (!mounted) return;

      setState(() {
        _myTrips = trips;
        _loadingTrips = false;
      });
    } on PostgrestException catch (e) {
      debugPrint(
        'My Trips Supabase error: ${e.message}',
      );
      debugPrint(
        'Details: ${e.details}',
      );
      debugPrint(
        'Hint: ${e.hint}',
      );

      if (!mounted) return;

      setState(() {
        _myTrips = [];
        _loadingTrips = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'Error loading My Trips: $e',
      );
      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      setState(() {
        _myTrips = [];
        _loadingTrips = false;
      });
    }
  }

  // ============================================================
  // TOURISM TRAILS
  //
  // IMPORTANT:
  //
  // Tourism Trails are COMPLETELY SEPARATE from My Trips.
  //
  // DATA FLOW:
  //
  // tourism_trails
  //       ↓
  // tourism_trail_events
  //       ↓
  // events
  //       ↓
  // event_attendance
  //
  // Progress:
  //
  // completed successful events
  // ----------------------------
  // total linked events
  //
  // Example:
  //
  // 2 linked events
  // 1 successful attendance
  //
  // Progress = 1 / 2 = 50%
  //
  // There is NO check-in action on this page.
  // ============================================================

  Future<void> _loadTourismTrails() async {
    if (!mounted) return;

    setState(() {
      _loadingTrails = true;
    });

    try {
      final User? user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        debugPrint(
          'No logged-in user.',
        );

        if (!mounted) return;

        setState(() {
          _tourismTrails = [];
          _loadingTrails = false;
        });

        return;
      }

      debugPrint('');
      debugPrint('========================================');
      debugPrint('        LOADING TOURISM TRAILS');
      debugPrint('========================================');
      debugPrint('User ID: ${user.id}');

      // ========================================================
      // 1. LOAD ACTIVE TOURISM TRAILS
      //
      // DO NOT:
      // - load user's trips
      // - match trip_id
      // - filter by user's trips
      //
      // Tourism Trails are independent.
      // ========================================================

      final trailResponse = await DatabaseLink.client
          .from('tourism_trails')
          .select('''
            id,
            trip_id,
            title,
            description,
            created_by,
            is_active,
            created_at,
            updated_at
          ''')
          .eq('is_active', true)
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> trails =
      List<Map<String, dynamic>>.from(
        trailResponse,
      );

      debugPrint(
        'Active tourism trails found: ${trails.length}',
      );

      final List<Map<String, dynamic>> result = [];

      // ========================================================
      // 2. PROCESS EACH TOURISM TRAIL
      // ========================================================

      for (final trail in trails) {
        final String trailId =
            trail['id']?.toString().trim() ?? '';

        final String trailTitle =
            trail['title']?.toString() ??
                'Tourism Trail';

        debugPrint('');
        debugPrint(
          '----------------------------------------',
        );
        debugPrint(
          'Trail: $trailTitle',
        );
        debugPrint(
          'Trail ID: $trailId',
        );

        if (trailId.isEmpty) {
          continue;
        }

        // ======================================================
        // 3. LOAD EVENTS LINKED TO THIS TRAIL
        // ======================================================

        final trailEventResponse =
        await DatabaseLink.client
            .from('tourism_trail_events')
            .select('''
                  id,
                  tourism_trail_id,
                  event_id,
                  events(*)
                ''')
            .eq(
          'tourism_trail_id',
          trailId,
        );

        final List<Map<String, dynamic>>
        trailEventRows =
        List<Map<String, dynamic>>.from(
          trailEventResponse,
        );

        debugPrint(
          'Linked trail event rows: '
              '${trailEventRows.length}',
        );

        // ======================================================
        // 4. GET UNIQUE EVENT IDS
        //
        // Each event can only appear once in the trail.
        // ======================================================

        final Set<String> eventIds = {};

        for (final row in trailEventRows) {
          final String eventId =
              row['event_id']
                  ?.toString()
                  .trim() ??
                  '';

          if (eventId.isNotEmpty) {
            eventIds.add(eventId);
          }
        }

        debugPrint(
          'Trail event IDs: ${eventIds.toList()}',
        );

        // ======================================================
        // 5. FIND SUCCESSFUL ATTENDANCE
        //
        // Only the current user's attendance is checked.
        //
        // Only:
        //
        // status = successful
        //
        // counts.
        //
        // Multiple attendance records for the same event
        // are reduced to ONE completed event.
        // ======================================================

        final Set<String> completedEventIds = {};

        if (eventIds.isNotEmpty) {
          final attendanceResponse =
          await DatabaseLink.client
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
            user.id,
          )
              .inFilter(
            'event_id',
            eventIds.toList(),
          );

          final List<Map<String, dynamic>>
          attendanceRows =
          List<Map<String, dynamic>>.from(
            attendanceResponse,
          );

          debugPrint(
            'Attendance rows for trail: '
                '$attendanceRows',
          );

          // ====================================================
          // 6. ADD ONLY SUCCESSFUL EVENTS
          // ====================================================

          for (final attendance
          in attendanceRows) {
            final String attendanceEventId =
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
              'Attendance check: '
                  'event=$attendanceEventId '
                  'status=$status',
            );

            if (attendanceEventId.isNotEmpty &&
                status == 'successful') {
              completedEventIds.add(
                attendanceEventId,
              );
            }
          }
        }

        debugPrint(
          'Completed event IDs: '
              '${completedEventIds.toList()}',
        );

        // ======================================================
        // 7. BUILD UNIQUE EVENT LIST
        //
        // Structure:
        //
        // {
        //   event_id: "...",
        //   event: {...},
        //   is_completed: true/false
        // }
        //
        // This matches _buildEventCard().
        // ======================================================

        final List<Map<String, dynamic>>
        enrichedEvents = [];

        final Set<String> addedEventIds = {};

        for (final row in trailEventRows) {
          final String eventId =
              row['event_id']
                  ?.toString()
                  .trim() ??
                  '';

          if (eventId.isEmpty) {
            continue;
          }

          // Prevent duplicate events.
          if (addedEventIds.contains(eventId)) {
            continue;
          }

          addedEventIds.add(eventId);

          final dynamic eventData =
          row['events'];

          final Map<String, dynamic> event =
          eventData is Map
              ? Map<String, dynamic>.from(
            eventData,
          )
              : <String, dynamic>{};

          final Map<String, dynamic>
          enrichedEvent = {
            'event_id': eventId,
            'event': event,
            'is_completed':
            completedEventIds.contains(
              eventId,
            ),
          };

          enrichedEvents.add(
            enrichedEvent,
          );
        }

        // ======================================================
        // 8. CALCULATE PROGRESS ONCE
        // ======================================================

        final int totalEvents =
            enrichedEvents.length;

        final int completedEvents =
            enrichedEvents
                .where(
                  (event) =>
              event['is_completed'] ==
                  true,
            )
                .length;

        final double progress =
        totalEvents == 0
            ? 0.0
            : (completedEvents /
            totalEvents)
            .clamp(
          0.0,
          1.0,
        )
            .toDouble();

        debugPrint(
          '========================================',
        );
        debugPrint(
          'TRAIL PROGRESS RESULT',
        );
        debugPrint(
          'Total events: $totalEvents',
        );
        debugPrint(
          'Completed events: '
              '$completedEvents',
        );
        debugPrint(
          'Progress: '
              '${(progress * 100).round()}%',
        );
        debugPrint(
          '========================================',
        );

        // ======================================================
        // 9. SAVE TRAIL
        //
        // IMPORTANT:
        // No trip object is stored.
        // No user-trip relationship is used.
        // ======================================================

        result.add({
          'id': trailId,
          'title': trailTitle,
          'description':
          trail['description']
              ?.toString() ??
              '',
          'created_by':
          trail['created_by'],
          'is_active':
          trail['is_active'] == true,
          'created_at':
          trail['created_at'],
          'updated_at':
          trail['updated_at'],

          'total_events':
          totalEvents,

          'completed_events':
          completedEvents,

          'progress':
          progress,

          'trail_events':
          enrichedEvents,
        });
      }

      if (!mounted) return;

      setState(() {
        _tourismTrails = result;
        _loadingTrails = false;
      });

      debugPrint('');
      debugPrint(
        'Final tourism trails shown: '
            '${result.length}',
      );
    } on PostgrestException catch (e) {
      debugPrint('');
      debugPrint(
        '========================================',
      );
      debugPrint(
        'TOURISM TRAILS SUPABASE ERROR',
      );
      debugPrint(
        '========================================',
      );
      debugPrint(
        'Message: ${e.message}',
      );
      debugPrint(
        'Details: ${e.details}',
      );
      debugPrint(
        'Hint: ${e.hint}',
      );
      debugPrint(
        'Code: ${e.code}',
      );
      debugPrint(
        '========================================',
      );

      if (!mounted) return;

      setState(() {
        _tourismTrails = [];
        _loadingTrails = false;
      });
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint(
        '========================================',
      );
      debugPrint(
        'ERROR LOADING TOURISM TRAILS',
      );
      debugPrint(
        '========================================',
      );
      debugPrint(
        e.toString(),
      );
      debugPrint(
        stackTrace.toString(),
      );
      debugPrint(
        '========================================',
      );

      if (!mounted) return;

      setState(() {
        _tourismTrails = [];
        _loadingTrails = false;
      });
    }
  }

  // ============================================================
  // LOAD AI ITINERARY DAYS
  //
  // USED ONLY BY MY TRIPS.
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadDays(
      String tripId,
      ) async {
    final response = await DatabaseLink.client
        .from('itinerary_days')
        .select('''
          id,
          trip_id,
          day_number,
          itinerary_date,
          title,
          estimated_cost,
          total_distance_km,
          total_travel_minutes
        ''')
        .eq(
      'trip_id',
      tripId,
    )
        .order(
      'day_number',
      ascending: true,
    );

    return List<Map<String, dynamic>>.from(
      response,
    );
  }

  // ============================================================
  // OPEN AI ITINERARY
  // ============================================================

  Future<void> _openTrip(
      Map<String, dynamic> trip,
      ) async {
    final String tripId =
        trip['id']?.toString() ?? '';

    if (tripId.isEmpty) {
      return;
    }

    try {
      final List<Map<String, dynamic>>
      days =
      await _loadDays(tripId);

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ItineraryDetailPage(
                title:
                trip['trip_name']
                    ?.toString() ??
                    'My Trip',
                destination:
                _destinationFromTrip(
                  trip,
                ),
                durationDays:
                _toInt(
                  trip['duration_days'],
                ),
                days: days,
              ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'Error opening AI itinerary: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to load trip details.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // OPEN TOURISM TRAIL
  //
  // IMPORTANT:
  // Tourism Trails do NOT use trips.
  // ============================================================

  void _openTourismTrail(
      Map<String, dynamic> trail,
      ) {
    final List<Map<String, dynamic>>
    trailEvents =
    trail['trail_events'] is List
        ? List<Map<String, dynamic>>.from(
      trail['trail_events'],
    )
        : <Map<String, dynamic>>[];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TourismTrailDetailPage(
              title:
              trail['title']
                  ?.toString() ??
                  'Tourism Trail',
              description:
              trail['description']
                  ?.toString() ??
                  '',
              completedEvents:
              _toInt(
                trail['completed_events'],
              ),
              totalEvents:
              _toInt(
                trail['total_events'],
              ),
              progress:
              trail['progress'] is num
                  ? (trail['progress']
              as num)
                  .toDouble()
                  : 0.0,
              trailEvents:
              trailEvents,
            ),
      ),
    );
  }

  // ============================================================
  // DESTINATION
  //
  // USED ONLY BY MY TRIPS.
  // ============================================================

  String _destinationFromTrip(
      Map<String, dynamic> trip,
      ) {
    final String city =
        trip['destination_city']
            ?.toString()
            .trim() ??
            '';

    final String state =
        trip['destination_state']
            ?.toString()
            .trim() ??
            '';

    if (city.isEmpty &&
        state.isEmpty) {
      return 'Malaysia';
    }

    if (state.isEmpty) {
      return city;
    }

    if (city.isEmpty) {
      return state;
    }

    return '$city, $state';
  }

  // ============================================================
  // INTEGER CONVERTER
  // ============================================================

  int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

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
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'My Itinerary',
          style: TextStyle(
            color: navy,
            fontSize: 24,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        bottom:
        PreferredSize(
          preferredSize:
          const Size.fromHeight(
            58,
          ),
          child: Container(
            alignment:
            Alignment.centerLeft,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: TabBar(
              controller:
              _tabController,
              isScrollable: true,
              labelColor:
              primaryBlue,
              unselectedLabelColor:
              greyText,
              indicatorColor:
              primaryBlue,
              indicatorWeight: 3,
              labelStyle:
              const TextStyle(
                fontWeight:
                FontWeight.w700,
                fontSize: 15,
              ),
              tabs: const [
                Tab(
                  text: 'My Trips',
                ),
                Tab(
                  text: 'Tourism Trails',
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller:
        _tabController,
        children: [
          _buildMyTrips(),
          _buildTourismTrails(),
        ],
      ),
    );
  }

  // ============================================================
  // MY TRIPS TAB
  // ============================================================

  Widget _buildMyTrips() {
    if (_loadingTrips) {
      return const Center(
        child:
        CircularProgressIndicator(
          color: primaryBlue,
        ),
      );
    }

    if (_myTrips.isEmpty) {
      return _buildEmptyState(
        icon:
        Icons.luggage_outlined,
        title:
        'No trips yet',
        message:
        'Your saved AI-generated trips will appear here.',
      );
    }

    return RefreshIndicator(
      color: primaryBlue,
      onRefresh:
      _loadMyTrips,
      child:
      ListView.separated(
        padding:
        const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          30,
        ),
        itemCount:
        _myTrips.length,
        separatorBuilder:
            (_, __) =>
        const SizedBox(
          height: 14,
        ),
        itemBuilder:
            (context, index) {
          return _buildTripCard(
            _myTrips[index],
          );
        },
      ),
    );
  }

  // ============================================================
  // TOURISM TRAILS TAB
  // ============================================================

  Widget _buildTourismTrails() {
    if (_loadingTrails) {
      return const Center(
        child:
        CircularProgressIndicator(
          color: primaryBlue,
        ),
      );
    }

    if (_tourismTrails.isEmpty) {
      return _buildEmptyState(
        icon:
        Icons.route_outlined,
        title:
        'No tourism trails',
        message:
        'Available tourism trails will appear here.',
      );
    }

    return RefreshIndicator(
      color: primaryBlue,
      onRefresh:
      _loadTourismTrails,
      child:
      ListView.separated(
        padding:
        const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          30,
        ),
        itemCount:
        _tourismTrails.length,
        separatorBuilder:
            (_, __) =>
        const SizedBox(
          height: 14,
        ),
        itemBuilder:
            (context, index) {
          return _buildTourismTrailCard(
            _tourismTrails[index],
          );
        },
      ),
    );
  }

  // ============================================================
  // MY TRIP CARD
  // ============================================================

  Widget _buildTripCard(
      Map<String, dynamic> trip,
      ) {
    final String title =
        trip['trip_name']
            ?.toString() ??
            'My Trip';

    final String destination =
    _destinationFromTrip(
      trip,
    );

    final int duration =
    _toInt(
      trip['duration_days'],
    );

    final String status =
        trip['trip_status']
            ?.toString() ??
            '';

    return InkWell(
      onTap: () =>
          _openTrip(trip),
      borderRadius:
      BorderRadius.circular(
        20,
      ),
      child: Container(
        padding:
        const EdgeInsets.all(
          18,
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
              0xFFE4EAF2,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color:
              Colors.black
                  .withOpacity(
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
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _iconBox(
                  Icons.luggage,
                  primaryBlue,
                ),
                const SizedBox(
                  width: 12,
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color: navy,
                      fontSize: 17,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),
                _statusBadge(
                  status,
                ),
              ],
            ),
            const SizedBox(
              height: 16,
            ),
            _infoRow(
              Icons
                  .location_on_outlined,
              'Destination',
              destination,
            ),
            const SizedBox(
              height: 10,
            ),
            _infoRow(
              Icons
                  .calendar_today_outlined,
              'Duration',
              duration > 0
                  ? '$duration ${duration == 1 ? 'day' : 'days'}'
                  : 'Not specified',
            ),
            const SizedBox(
              height: 14,
            ),
            Row(
              mainAxisAlignment:
              MainAxisAlignment.end,
              children: [
                const Text(
                  'View itinerary',
                  style:
                  TextStyle(
                    color:
                    primaryBlue,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
                const SizedBox(
                  width: 5,
                ),
                const Icon(
                  Icons
                      .arrow_forward_ios,
                  size: 14,
                  color:
                  primaryBlue,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TOURISM TRAIL CARD
  //
  // NO TRIP DATA IS USED.
  //
  // Shows:
  // - Trail title
  // - Description
  // - Event completion
  // - Real progress
  // ============================================================

  Widget _buildTourismTrailCard(
      Map<String, dynamic> trail,
      ) {
    final String title =
        trail['title']
            ?.toString() ??
            'Tourism Trail';

    final String description =
        trail['description']
            ?.toString() ??
            '';

    final int totalEvents =
    _toInt(
      trail['total_events'],
    );

    final int completedEvents =
    _toInt(
      trail['completed_events'],
    );

    final double progress =
    trail['progress'] is num
        ? (trail['progress'] as num)
        .toDouble()
        .clamp(
      0.0,
      1.0,
    )
        : 0.0;

    return InkWell(
      onTap: () =>
          _openTourismTrail(
            trail,
          ),
      borderRadius:
      BorderRadius.circular(
        20,
      ),
      child: Container(
        padding:
        const EdgeInsets.all(
          18,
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
              0xFFE4EAF2,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color:
              Colors.black
                  .withOpacity(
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
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _iconBox(
                  Icons.route,
                  primaryBlue,
                ),
                const SizedBox(
                  width: 12,
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color: navy,
                      fontSize: 17,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),
                const Icon(
                  Icons
                      .arrow_forward_ios,
                  size: 15,
                  color:
                  greyText,
                ),
              ],
            ),

            if (description
                .trim()
                .isNotEmpty) ...[
              const SizedBox(
                height: 14,
              ),
              Text(
                description,
                maxLines: 2,
                overflow:
                TextOverflow.ellipsis,
                style:
                const TextStyle(
                  color:
                  greyText,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],

            const SizedBox(
              height: 16,
            ),

            // ====================================================
            // EVENT COMPLETION
            // ====================================================

            Row(
              children: [
                const Icon(
                  Icons
                      .event_available_outlined,
                  size: 18,
                  color:
                  primaryBlue,
                ),
                const SizedBox(
                  width: 8,
                ),
                Text(
                  '$completedEvents of $totalEvents events completed',
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 14,
            ),

            // ====================================================
            // DATABASE-DRIVEN PROGRESS BAR
            // ====================================================

            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius:
                    BorderRadius
                        .circular(
                      20,
                    ),
                    child:
                    LinearProgressIndicator(
                      value:
                      progress,
                      minHeight: 9,
                      backgroundColor:
                      const Color(
                        0xFFE7EEF7,
                      ),
                      valueColor:
                      const AlwaysStoppedAnimation<
                          Color>(
                        primaryBlue,
                      ),
                    ),
                  ),
                ),
                const SizedBox(
                  width: 12,
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ICON BOX
  // ============================================================

  Widget _iconBox(
      IconData icon,
      Color color,
      ) {
    return Container(
      width: 46,
      height: 46,
      decoration:
      BoxDecoration(
        color:
        color.withOpacity(
          0.10,
        ),
        borderRadius:
        BorderRadius.circular(
          14,
        ),
      ),
      child: Icon(
        icon,
        color: color,
        size: 24,
      ),
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow(
      IconData icon,
      String label,
      String value,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 19,
          color:
          primaryBlue,
        ),
        const SizedBox(
          width: 9,
        ),
        Expanded(
          child:
          RichText(
            text:
            TextSpan(
              children: [
                TextSpan(
                  text:
                  '$label: ',
                  style:
                  const TextStyle(
                    color:
                    greyText,
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text:
                  value,
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // STATUS BADGE
  // ============================================================

  Widget _statusBadge(
      String status,
      ) {
    String label;

    switch (status.toLowerCase()) {
      case 'ongoing':
        label = 'Ongoing';
        break;

      case 'completed':
        label = 'Completed';
        break;

      case 'cancelled':
        label = 'Cancelled';
        break;

      default:
        label =
        status.isEmpty
            ? 'Trip'
            : status;
    }

    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration:
      BoxDecoration(
        color:
        primaryBlue.withOpacity(
          0.10,
        ),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
      child: Text(
        label,
        style:
        const TextStyle(
          color:
          primaryBlue,
          fontSize: 11,
          fontWeight:
          FontWeight.w800,
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(
          32,
        ),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration:
              const BoxDecoration(
                color:
                softBlue,
                shape:
                BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 38,
                color:
                primaryBlue,
              ),
            ),
            const SizedBox(
              height: 18,
            ),
            Text(
              title,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color: navy,
                fontSize: 19,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            const SizedBox(
              height: 8,
            ),
            Text(
              message,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color:
                greyText,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================
// AI ITINERARY DETAIL PAGE
//
// ONLY FOR MY TRIPS.
//
// Reads:
// itinerary_days
// ==================================================================

class ItineraryDetailPage
    extends StatelessWidget {
  final String title;
  final String destination;
  final int durationDays;

  final List<Map<String, dynamic>>
  days;

  const ItineraryDetailPage({
    super.key,
    required this.title,
    required this.destination,
    required this.durationDays,
    required this.days,
  });

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        elevation: 0,
        iconTheme:
        const IconThemeData(
          color: navy,
        ),
        title: Text(
          title,
          style:
          const TextStyle(
            color: navy,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body: days.isEmpty
          ? _emptyDays()
          : ListView(
        padding:
        const EdgeInsets.fromLTRB(
          20,
          10,
          20,
          30,
        ),
        children: [
          _buildHeader(),
          const SizedBox(
            height: 20,
          ),
          ...days.map(
                (day) =>
                _buildDayCard(
                  day,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding:
      const EdgeInsets.all(
        18,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF3F8FF,
        ),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.location_on,
            color:
            primaryBlue,
            size: 28,
          ),
          const SizedBox(
            height: 10,
          ),
          Text(
            destination,
            style:
            const TextStyle(
              color: navy,
              fontSize: 20,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          const SizedBox(
            height: 6,
          ),
          Text(
            durationDays > 0
                ? '$durationDays ${durationDays == 1 ? 'day' : 'days'}'
                : 'Duration not specified',
            style:
            const TextStyle(
              color:
              greyText,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCard(
      Map<String, dynamic> day,
      ) {
    final int dayNumber =
    _toInt(
      day['day_number'],
    );

    final String dayTitle =
        day['title']
            ?.toString() ??
            'Day $dayNumber';

    final String date =
        day['itinerary_date']
            ?.toString() ??
            '';

    final dynamic cost =
    day['estimated_cost'];

    final dynamic distance =
    day['total_distance_km'];

    final dynamic travelMinutes =
    day['total_travel_minutes'];

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 14,
      ),
      padding:
      const EdgeInsets.all(
        18,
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
            0xFFE4EAF2,
          ),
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
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment:
                Alignment.center,
                decoration:
                const BoxDecoration(
                  color:
                  primaryBlue,
                  shape:
                  BoxShape.circle,
                ),
                child: Text(
                  '$dayNumber',
                  style:
                  const TextStyle(
                    color:
                    Colors.white,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                width: 12,
              ),
              Expanded(
                child:
                Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      dayTitle,
                      style:
                      const TextStyle(
                        color:
                        navy,
                        fontSize: 16,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    if (date
                        .isNotEmpty)
                      Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          top: 3,
                        ),
                        child: Text(
                          date,
                          style:
                          const TextStyle(
                            color:
                            greyText,
                            fontSize:
                            12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 16,
          ),
          _detailRow(
            Icons
                .payments_outlined,
            'Estimated cost',
            cost == null
                ? 'Not specified'
                : cost.toString(),
          ),
          _detailRow(
            Icons.route_outlined,
            'Distance',
            distance == null
                ? 'Not specified'
                : '$distance km',
          ),
          _detailRow(
            Icons.access_time,
            'Travel time',
            travelMinutes == null
                ? 'Not specified'
                : '$travelMinutes minutes',
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
      IconData icon,
      String label,
      String value,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 10,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color:
            primaryBlue,
          ),
          const SizedBox(
            width: 9,
          ),
          Text(
            '$label: ',
            style:
            const TextStyle(
              color:
              greyText,
              fontSize: 13,
              fontWeight:
              FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style:
              const TextStyle(
                color: navy,
                fontSize: 13,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyDays() {
    return const Center(
      child: Padding(
        padding:
        EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              Icons
                  .calendar_month_outlined,
              size: 60,
              color:
              primaryBlue,
            ),
            SizedBox(
              height: 14,
            ),
            Text(
              'No itinerary days',
              style:
              TextStyle(
                color: navy,
                fontSize: 19,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            SizedBox(
              height: 6,
            ),
            Text(
              'No itinerary day details are available for this trip.',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                color:
                greyText,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}

// ==================================================================
// TOURISM TRAIL DETAIL PAGE
//
// ONLY FOR TOURISM TRAILS.
//
// Shows:
// - Trail title
// - Description
// - Dynamic progress
// - Event list
// - Completed / Not completed
//
// DOES NOT show:
// - Check In button
// - Check In action
// ==================================================================

class TourismTrailDetailPage
    extends StatelessWidget {
  final String title;
  final String description;

  final int completedEvents;
  final int totalEvents;
  final double progress;

  final List<Map<String, dynamic>>
  trailEvents;

  const TourismTrailDetailPage({
    super.key,
    required this.title,
    required this.description,
    required this.completedEvents,
    required this.totalEvents,
    required this.progress,
    required this.trailEvents,
  });

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  Widget build(
      BuildContext context,
      ) {
    final double safeProgress =
    progress.clamp(
      0.0,
      1.0,
    );

    return Scaffold(
      backgroundColor:
      Colors.white,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        elevation: 0,
        iconTheme:
        const IconThemeData(
          color: navy,
        ),
        title: Text(
          title,
          style:
          const TextStyle(
            color: navy,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding:
        const EdgeInsets.fromLTRB(
          20,
          10,
          20,
          30,
        ),
        children: [
          // ========================================================
          // TRAIL HEADER
          // ========================================================

          _buildHeader(
            safeProgress,
          ),

          const SizedBox(
            height: 22,
          ),

          // ========================================================
          // EVENTS
          // ========================================================

          if (trailEvents.isEmpty)
            _buildNoEvents()
          else ...[
            const Text(
              'Trail Events',
              style:
              TextStyle(
                color: navy,
                fontSize: 19,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            const SizedBox(
              height: 12,
            ),
            ...trailEvents
                .asMap()
                .entries
                .map(
                  (entry) =>
                  _buildEventCard(
                    entry.key + 1,
                    entry.value,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // TRAIL HEADER
  // ============================================================

  Widget _buildHeader(
      double safeProgress,
      ) {
    return Container(
      padding:
      const EdgeInsets.all(
        20,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF3F8FF,
        ),
        borderRadius:
        BorderRadius.circular(
          22,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration:
            BoxDecoration(
              color:
              primaryBlue
                  .withOpacity(
                0.12,
              ),
              borderRadius:
              BorderRadius.circular(
                16,
              ),
            ),
            child:
            const Icon(
              Icons.route,
              color:
              primaryBlue,
              size: 28,
            ),
          ),
          const SizedBox(
            height: 14,
          ),
          Text(
            title,
            style:
            const TextStyle(
              color: navy,
              fontSize: 21,
              fontWeight:
              FontWeight.w800,
            ),
          ),

          if (description
              .trim()
              .isNotEmpty) ...[
            const SizedBox(
              height: 14,
            ),
            Text(
              description,
              style:
              const TextStyle(
                color:
                greyText,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],

          const SizedBox(
            height: 20,
          ),

          // ========================================================
          // REAL PROGRESS BAR
          // ========================================================

          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius:
                  BorderRadius
                      .circular(
                    20,
                  ),
                  child:
                  LinearProgressIndicator(
                    value:
                    safeProgress,
                    minHeight: 10,
                    backgroundColor:
                    const Color(
                      0xFFDCE7F5,
                    ),
                    valueColor:
                    const AlwaysStoppedAnimation<
                        Color>(
                      primaryBlue,
                    ),
                  ),
                ),
              ),
              const SizedBox(
                width: 12,
              ),
              Text(
                '${(safeProgress * 100).round()}%',
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 10,
          ),

          Text(
            '$completedEvents of $totalEvents events completed',
            style:
            const TextStyle(
              color:
              greyText,
              fontSize: 13,
              fontWeight:
              FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EVENT CARD
  //
  // NO CHECK-IN BUTTON.
  // ============================================================

  Widget _buildEventCard(
      int number,
      Map<String, dynamic> trailEvent,
      ) {
    final dynamic eventValue =
    trailEvent['event'];

    final Map<String, dynamic> event =
    eventValue is Map
        ? Map<String, dynamic>.from(
      eventValue,
    )
        : <String, dynamic>{};

    final bool completed =
        trailEvent['is_completed'] ==
            true;

    final String eventTitle =
        event['title']
            ?.toString() ??
            'Event $number';

    final String category =
        event['category']
            ?.toString() ??
            '';

    final String dateText =
        event['date_text']
            ?.toString() ??
            '';

    final String timeText =
        event['time_text']
            ?.toString() ??
            '';

    final String location =
        event['location']
            ?.toString() ??
            '';

    final String eventDescription =
        event['description']
            ?.toString() ??
            '';

    final String imageUrl =
        event['image_url']
            ?.toString() ??
            '';

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 16,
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
          color: completed
              ? const Color(
            0xFFBFE8D0,
          )
              : const Color(
            0xFFE4EAF2,
          ),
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
          // ========================================================
          // EVENT IMAGE
          // ========================================================

          if (imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius:
              const BorderRadius
                  .vertical(
                top:
                Radius.circular(
                  20,
                ),
              ),
              child:
              Image.network(
                imageUrl,
                height: 170,
                width:
                double.infinity,
                fit:
                BoxFit.cover,
                errorBuilder:
                    (
                    context,
                    error,
                    stackTrace,
                    ) {
                  return _imagePlaceholder();
                },
              ),
            ),

          Padding(
            padding:
            const EdgeInsets.all(
              17,
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                // ==================================================
                // EVENT TITLE
                // ==================================================

                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment:
                      Alignment.center,
                      decoration:
                      BoxDecoration(
                        color: completed
                            ? const Color(
                          0xFFE2F6E9,
                        )
                            : const Color(
                          0xFFF3F8FF,
                        ),
                        shape:
                        BoxShape
                            .circle,
                      ),
                      child: completed
                          ? const Icon(
                        Icons.check,
                        color:
                        Colors.green,
                        size: 20,
                      )
                          : Text(
                        '$number',
                        style:
                        const TextStyle(
                          color:
                          primaryBlue,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 11,
                    ),
                    Expanded(
                      child: Text(
                        eventTitle,
                        style:
                        const TextStyle(
                          color:
                          navy,
                          fontSize:
                          16,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ),
                  ],
                ),

                // ==================================================
                // CATEGORY
                // ==================================================

                if (category
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 10,
                  ),
                  _tag(
                    category,
                  ),
                ],

                // ==================================================
                // DATE / TIME
                // ==================================================

                if (dateText
                    .isNotEmpty ||
                    timeText
                        .isNotEmpty) ...[
                  const SizedBox(
                    height: 13,
                  ),

                  if (dateText
                      .isNotEmpty)
                    _eventInfo(
                      Icons
                          .calendar_today_outlined,
                      dateText,
                    ),

                  if (timeText
                      .isNotEmpty)
                    _eventInfo(
                      Icons
                          .access_time_outlined,
                      timeText,
                    ),
                ],

                // ==================================================
                // LOCATION
                // ==================================================

                if (location
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 5,
                  ),
                  _eventInfo(
                    Icons
                        .location_on_outlined,
                    location,
                  ),
                ],

                // ==================================================
                // DESCRIPTION
                // ==================================================

                if (eventDescription
                    .trim()
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  Text(
                    eventDescription,
                    maxLines: 4,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color:
                      greyText,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],

                const SizedBox(
                  height: 15,
                ),

                // ==================================================
                // COMPLETION STATUS
                //
                // NO CHECK-IN BUTTON.
                // ==================================================

                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 11,
                  ),
                  decoration:
                  BoxDecoration(
                    color: completed
                        ? const Color(
                      0xFFE2F6E9,
                    )
                        : const Color(
                      0xFFF3F8FF,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      12,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .center,
                    children: [
                      Icon(
                        completed
                            ? Icons
                            .check_circle
                            : Icons
                            .radio_button_unchecked,
                        color: completed
                            ? Colors.green
                            : primaryBlue,
                        size: 18,
                      ),
                      const SizedBox(
                        width: 7,
                      ),
                      Text(
                        completed
                            ? 'Completed'
                            : 'Not completed',
                        style:
                        TextStyle(
                          color: completed
                              ? Colors.green
                              : primaryBlue,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ],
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
  // EVENT TAG
  // ============================================================

  Widget _tag(
      String text,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration:
      BoxDecoration(
        color:
        primaryBlue.withOpacity(
          0.10,
        ),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
      child: Text(
        text,
        style:
        const TextStyle(
          color:
          primaryBlue,
          fontSize: 11,
          fontWeight:
          FontWeight.w800,
        ),
      ),
    );
  }

  // ============================================================
  // EVENT INFO
  // ============================================================

  Widget _eventInfo(
      IconData icon,
      String text,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 7,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,
        children: [
          Icon(
            icon,
            size: 17,
            color:
            primaryBlue,
          ),
          const SizedBox(
            width: 8,
          ),
          Expanded(
            child: Text(
              text,
              style:
              const TextStyle(
                color:
                greyText,
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // IMAGE PLACEHOLDER
  // ============================================================

  Widget _imagePlaceholder() {
    return Container(
      height: 170,
      width:
      double.infinity,
      color:
      const Color(
        0xFFF3F8FF,
      ),
      child:
      const Icon(
        Icons
            .image_outlined,
        color:
        primaryBlue,
        size: 45,
      ),
    );
  }

  // ============================================================
  // NO EVENTS
  // ============================================================

  Widget _buildNoEvents() {
    return Container(
      padding:
      const EdgeInsets.all(
        30,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF8FAFD,
        ),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
      child:
      const Column(
        children: [
          Icon(
            Icons
                .event_busy_outlined,
            color:
            primaryBlue,
            size: 48,
          ),
          SizedBox(
            height: 12,
          ),
          Text(
            'No events',
            style:
            TextStyle(
              color: navy,
              fontSize: 18,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          SizedBox(
            height: 6,
          ),
          Text(
            'There are currently no events assigned to this tourism trail.',
            textAlign:
            TextAlign.center,
            style:
            TextStyle(
              color:
              greyText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}