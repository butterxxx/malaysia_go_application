import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'event_model.dart';
import 'event_check_in_page.dart';

class TourismTrailTrackingPage extends StatefulWidget {
  const TourismTrailTrackingPage({
    super.key,
  });

  @override
  State<TourismTrailTrackingPage> createState() =>
      _TourismTrailTrackingPageState();
}

class _TourismTrailTrackingPageState
    extends State<TourismTrailTrackingPage> {
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color navy = Color(0xFF102257);
  static const Color greyText = Color(0xFF7A8499);
  static const Color softBlue = Color(0xFFF3F8FF);

  bool _loading = true;

  List<Map<String, dynamic>> _trails = [];

  @override
  void initState() {
    super.initState();
    _loadTourismTrails();
  }

  // ============================================================
  // LOAD TOURISM TRAILS
  // ============================================================

  Future<void> _loadTourismTrails() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      final User? user = DatabaseLink.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _trails = [];
          _loading = false;
        });

        return;
      }

      debugPrint('');
      debugPrint('==============================================');
      debugPrint('       TOURISM TRAIL TRACKING');
      debugPrint('==============================================');
      debugPrint('Current user: ${user.id}');

      // ========================================================
      // 1. LOAD CURRENT USER'S ONGOING TRIPS
      //
      // IMPORTANT:
      // - AI-generated trips are READ ONLY here.
      // - We do not update trips.
      // - Only ongoing and non-deleted trips are shown.
      // ========================================================

      final tripsResponse = await DatabaseLink.client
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
          .eq('trip_status', 'ongoing')
          .eq('is_deleted', false)
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> ongoingTrips =
      List<Map<String, dynamic>>.from(
        tripsResponse,
      );

      debugPrint(
        'Ongoing trips found: ${ongoingTrips.length}',
      );

      for (final trip in ongoingTrips) {
        debugPrint(
          'Trip: ${trip['id']} | '
              '${trip['trip_name']} | '
              '${trip['trip_status']}',
        );
      }

      // No ongoing trips.
      if (ongoingTrips.isEmpty) {
        if (!mounted) return;

        setState(() {
          _trails = [];
          _loading = false;
        });

        return;
      }

      // ========================================================
      // 2. GET TRIP IDS
      // ========================================================

      final List<String> tripIds = ongoingTrips
          .map(
            (trip) => trip['id']?.toString() ?? '',
      )
          .where(
            (id) => id.isNotEmpty,
      )
          .toList();

      if (tripIds.isEmpty) {
        if (!mounted) return;

        setState(() {
          _trails = [];
          _loading = false;
        });

        return;
      }

      debugPrint(
        'Trip IDs: $tripIds',
      );

      // ========================================================
      // 3. LOAD TOURISM TRAILS
      //
      // tourism_trails.trip_id → trips.id
      //
      // Only active tourism trails are displayed.
      // ========================================================

      final trailsResponse = await DatabaseLink.client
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
          .inFilter(
        'trip_id',
        tripIds,
      )
          .eq(
        'is_active',
        true,
      )
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> trails =
      List<Map<String, dynamic>>.from(
        trailsResponse,
      );

      debugPrint(
        'Tourism trails found: ${trails.length}',
      );

      final List<Map<String, dynamic>> result = [];

      // ========================================================
      // 4. PROCESS EACH TOURISM TRAIL
      // ========================================================

      for (final originalTrail in trails) {
        final Map<String, dynamic> trail =
        Map<String, dynamic>.from(
          originalTrail,
        );

        final String trailId =
            trail['id']?.toString() ?? '';

        final String tripId =
            trail['trip_id']?.toString() ?? '';

        if (trailId.isEmpty || tripId.isEmpty) {
          debugPrint(
            'Skipping trail because trail ID or trip ID is empty.',
          );
          continue;
        }

        // ------------------------------------------------------
        // Find matching AI-generated trip.
        //
        // This is DISPLAY DATA ONLY.
        // We never modify the trip.
        // ------------------------------------------------------

        Map<String, dynamic>? matchingTrip;

        for (final trip in ongoingTrips) {
          if (trip['id']?.toString() == tripId) {
            matchingTrip = trip;
            break;
          }
        }

        if (matchingTrip == null) {
          debugPrint(
            'No matching ongoing trip for trail $trailId',
          );
          continue;
        }

        trail['trips'] = Map<String, dynamic>.from(
          matchingTrip,
        );

        debugPrint('');
        debugPrint('----------------------------------------------');
        debugPrint('Trail: ${trail['title']}');
        debugPrint('Trail ID: $trailId');
        debugPrint('Trip ID: $tripId');
        debugPrint(
          'Trip: ${matchingTrip['trip_name']}',
        );

        // ======================================================
        // 5. LOAD EVENTS ASSIGNED TO THIS TOURISM TRAIL
        //
        // tourism_trail_events.tourism_trail_id
        //       ↓
        // tourism_trails.id
        //
        // tourism_trail_events.event_id
        //       ↓
        // events.id
        // ======================================================

        final trailEventsResponse = await DatabaseLink.client
            .from('tourism_trail_events')
            .select('''
              id,
              tourism_trail_id,
              event_id,
              display_order,
              created_at,
              events (
                id,
                title,
                category,
                date_text,
                time_text,
                duration_text,
                start_at,
                end_at,
                location,
                description,
                about,
                tip,
                image_url,
                latitude,
                longitude,
                color_hex,
                icon_name,
                source_url,
                source_name,
                date_adjusted,
                active
              )
            ''')
            .eq(
          'tourism_trail_id',
          trailId,
        )
            .order(
          'display_order',
          ascending: true,
        );

        final List<Map<String, dynamic>> trailEvents =
        List<Map<String, dynamic>>.from(
          trailEventsResponse,
        );

        debugPrint(
          'Trail events found: ${trailEvents.length}',
        );

        // ======================================================
        // 6. CALCULATE PROGRESS
        // ======================================================

        await _calculateTrailProgress(
          trail,
          user.id,
          trailEvents,
        );

        result.add(trail);
      }

      debugPrint('');
      debugPrint(
        'Final tourism trails: ${result.length}',
      );
      debugPrint('==============================================');

      if (!mounted) return;

      setState(() {
        _trails = result;
        _loading = false;
      });
    } on PostgrestException catch (e, stackTrace) {
      debugPrint('');
      debugPrint('==============================================');
      debugPrint('TOURISM TRAIL SUPABASE ERROR');
      debugPrint('==============================================');
      debugPrint('Message: ${e.message}');
      debugPrint('Details: ${e.details}');
      debugPrint('Hint: ${e.hint}');
      debugPrint(stackTrace.toString());

      if (!mounted) return;

      setState(() {
        _trails = [];
        _loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('==============================================');
      debugPrint('TOURISM TRAIL ERROR');
      debugPrint('==============================================');
      debugPrint('Error: $e');
      debugPrint(stackTrace.toString());

      if (!mounted) return;

      setState(() {
        _trails = [];
        _loading = false;
      });
    }
  }

  // ============================================================
  // CALCULATE TRAIL PROGRESS
  // ============================================================

  Future<void> _calculateTrailProgress(
      Map<String, dynamic> trail,
      String userId,
      List<Map<String, dynamic>> trailEvents,
      ) async {
    try {
      // ========================================================
      // 1. KEEP ONLY ACTIVE EVENTS
      // ========================================================

      final List<Map<String, dynamic>> activeTrailEvents =
      trailEvents.where(
            (trailEvent) {
          final dynamic eventValue =
          trailEvent['events'];

          if (eventValue is! Map) {
            return false;
          }

          final Map<String, dynamic> event =
          Map<String, dynamic>.from(
            eventValue,
          );

          final dynamic activeValue =
          event['active'];

          if (activeValue == null) {
            return true;
          }

          if (activeValue is bool) {
            return activeValue;
          }

          return activeValue
              .toString()
              .toLowerCase() ==
              'true';
        },
      ).toList();

      // ========================================================
      // 2. GET EVENT IDS
      // ========================================================

      final List<String> eventIds =
      activeTrailEvents
          .map(
            (trailEvent) =>
        trailEvent['event_id']
            ?.toString() ??
            '',
      )
          .where(
            (eventId) =>
        eventId.isNotEmpty,
      )
          .toList();

      debugPrint(
        'Active event IDs: $eventIds',
      );

      // ========================================================
      // 3. GET SUCCESSFUL ATTENDANCE
      //
      // event_attendance is the source of completion.
      //
      // We do NOT update trips.
      // We do NOT update tourism_trails.
      // We do NOT award XP here.
      // ========================================================

      final Set<String> successfulEventIds =
      <String>{};

      if (eventIds.isNotEmpty) {
        final attendanceResponse =
        await DatabaseLink.client
            .from('event_attendance')
            .select('''
                  event_id,
                  checked_in_at,
                  status
                ''')
            .eq(
          'user_id',
          userId,
        )
            .eq(
          'status',
          'successful',
        )
            .inFilter(
          'event_id',
          eventIds,
        );

        final List<Map<String, dynamic>>
        attendanceRows =
        List<Map<String, dynamic>>.from(
          attendanceResponse,
        );

        debugPrint(
          'Successful attendance: '
              '${attendanceRows.length}',
        );

        for (final row in attendanceRows) {
          final String eventId =
              row['event_id']?.toString() ??
                  '';

          if (eventId.isNotEmpty) {
            successfulEventIds.add(
              eventId,
            );
          }
        }
      }

      debugPrint(
        'Successful event IDs: $successfulEventIds',
      );

      // ========================================================
      // 4. ADD COMPLETION STATUS
      // ========================================================

      final List<Map<String, dynamic>>
      enrichedTrailEvents =
      activeTrailEvents.map(
            (trailEvent) {
          final Map<String, dynamic> result =
          Map<String, dynamic>.from(
            trailEvent,
          );

          final String eventId =
              trailEvent['event_id']
                  ?.toString() ??
                  '';

          final dynamic eventValue =
          trailEvent['events'];

          final Map<String, dynamic> event =
          eventValue is Map
              ? Map<String, dynamic>.from(
            eventValue,
          )
              : <String, dynamic>{};

          result['event'] = event;

          result['is_completed'] =
              successfulEventIds.contains(
                eventId,
              );

          return result;
        },
      ).toList();

      // ========================================================
      // 5. CALCULATE PROGRESS
      // ========================================================

      final int totalEvents =
          enrichedTrailEvents.length;

      final int completedEvents =
          enrichedTrailEvents
              .where(
                (event) =>
            event['is_completed'] ==
                true,
          )
              .length;

      final double progress =
      totalEvents == 0
          ? 0.0
          : (completedEvents / totalEvents)
          .clamp(0.0, 1.0);

      trail['total_events'] =
          totalEvents;

      trail['completed_events'] =
          completedEvents;

      trail['progress'] =
          progress;

      trail['trail_events'] =
          enrichedTrailEvents;

      debugPrint(
        'Progress: '
            '$completedEvents / $totalEvents '
            '= ${(progress * 100).round()}%',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'Trail progress error: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      trail['total_events'] = 0;
      trail['completed_events'] = 0;
      trail['progress'] = 0.0;
      trail['trail_events'] =
      <Map<String, dynamic>>[];
    }
  }

  // ============================================================
  // OPEN EVENT CHECK-IN
  // ============================================================

  Future<void> _openCheckIn(
      BuildContext context,
      Map<String, dynamic> event,
      ) async {
    try {
      final KyEventModel eventModel =
      KyEventModel.fromMap(event);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EventCheckInPage(
            event: eventModel,
          ),
        ),
      );

      // After returning from check-in:
      // reload attendance and recalculate progress.
      //
      // The AI trip itself remains untouched.

      await _loadTourismTrails();
    } catch (e, stackTrace) {
      debugPrint(
        'Unable to open event check-in: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open event check-in.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(
          color: navy,
        ),
        title: const Text(
          'My Trails',
          style: TextStyle(
            color: navy,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: primaryBlue,
        ),
      );
    }

    if (_trails.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: primaryBlue,
      onRefresh: _loadTourismTrails,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          20,
          20,
          20,
          30,
        ),
        itemCount: _trails.length,
        separatorBuilder: (_, __) =>
        const SizedBox(height: 16),
        itemBuilder: (context, index) {
          return _buildTrailCard(
            _trails[index],
          );
        },
      ),
    );
  }

  // ============================================================
  // TRAIL CARD
  // ============================================================

  Widget _buildTrailCard(
      Map<String, dynamic> trail,
      ) {
    final String title =
        trail['title']?.toString() ??
            'Tourism Trail';

    final String description =
        trail['description']?.toString() ??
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
        : 0.0;

    final Map<String, dynamic> trip =
    trail['trips'] is Map
        ? Map<String, dynamic>.from(
      trail['trips'],
    )
        : <String, dynamic>{};

    final String destination =
    _destinationFromTrip(trip);

    final String tripName =
        trip['trip_name']?.toString() ??
            '';

    final String tripStatus =
        trip['trip_status']?.toString() ??
            '';

    final List<Map<String, dynamic>>
    trailEvents =
    trail['trail_events'] is List
        ? List<Map<String, dynamic>>.from(
      trail['trail_events'],
    )
        : <Map<String, dynamic>>[];

    final bool completed =
        totalEvents > 0 &&
            completedEvents >= totalEvents;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color: completed
              ? const Color(0xFFBFE8D0)
              : const Color(0xFFE4EAF2),
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset:
            const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          // ======================================================
          // TITLE
          // ======================================================

          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration:
                BoxDecoration(
                  color: completed
                      ? const Color(
                    0xFFE2F6E9,
                  )
                      : primaryBlue
                      .withOpacity(0.10),
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
                child: Icon(
                  completed
                      ? Icons
                      .check_circle_rounded
                      : Icons.route_rounded,
                  color: completed
                      ? Colors.green
                      : primaryBlue,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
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
            ],
          ),

          const SizedBox(height: 14),

          // ======================================================
          // TRIP NAME
          // ======================================================

          if (tripName.isNotEmpty)
            _infoRow(
              Icons.luggage_outlined,
              tripName,
            ),

          const SizedBox(height: 8),

          // ======================================================
          // DESTINATION
          // ======================================================

          _infoRow(
            Icons.location_on_outlined,
            destination,
          ),

          // ======================================================
          // TRIP STATUS
          // ======================================================

          if (tripStatus.isNotEmpty) ...[
            const SizedBox(height: 8),
            _infoRow(
              Icons.flag_outlined,
              _formatTripStatus(
                tripStatus,
              ),
            ),
          ],

          // ======================================================
          // DESCRIPTION
          // ======================================================

          if (description
              .trim()
              .isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              maxLines: 3,
              overflow:
              TextOverflow.ellipsis,
              style:
              const TextStyle(
                color: greyText,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],

          const SizedBox(height: 17),

          // ======================================================
          // PROGRESS BAR
          // ======================================================

          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius:
                  BorderRadius.circular(
                    20,
                  ),
                  child:
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 9,
                    backgroundColor:
                    const Color(
                      0xFFE7EEF7,
                    ),
                    valueColor:
                    AlwaysStoppedAnimation<
                        Color>(
                      completed
                          ? Colors.green
                          : primaryBlue,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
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

          const SizedBox(height: 9),

          Text(
            '$completedEvents of '
                '$totalEvents events completed',
            style:
            const TextStyle(
              color: greyText,
              fontSize: 13,
              fontWeight:
              FontWeight.w600,
            ),
          ),

          const SizedBox(height: 18),

          // ======================================================
          // EVENTS
          // ======================================================

          if (trailEvents.isNotEmpty)
            Column(
              children:
              trailEvents
                  .asMap()
                  .entries
                  .map(
                    (entry) {
                  return _buildTrailEvent(
                    entry.key + 1,
                    entry.value,
                  );
                },
              ).toList(),
            )
          else
            _buildNoEventsMessage(),
        ],
      ),
    );
  }

  // ============================================================
  // TRAIL EVENT
  // ============================================================

  Widget _buildTrailEvent(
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
        trailEvent['is_completed'] == true;

    final String title =
        event['title']?.toString() ??
            'Event $number';

    final String category =
        event['category']?.toString() ??
            '';

    final String date =
        event['date_text']?.toString() ??
            '';

    final String time =
        event['time_text']?.toString() ??
            '';

    final String location =
        event['location']?.toString() ??
            '';

    final String eventId =
        trailEvent['event_id']
            ?.toString() ??
            event['id']?.toString() ??
            '';

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 10,
      ),
      padding:
      const EdgeInsets.all(13),
      decoration:
      BoxDecoration(
        color: completed
            ? const Color(0xFFF2FBF5)
            : const Color(0xFFF8FAFD),
        borderRadius:
        BorderRadius.circular(15),
        border:
        Border.all(
          color: completed
              ? const Color(
            0xFFCBEBD6,
          )
              : const Color(
            0xFFE6EBF2,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          // ======================================================
          // EVENT HEADER
          // ======================================================

          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment:
                Alignment.center,
                decoration:
                BoxDecoration(
                  color: completed
                      ? const Color(
                    0xFFE2F6E9,
                  )
                      : softBlue,
                  shape:
                  BoxShape.circle,
                ),
                child: completed
                    ? const Icon(
                  Icons.check,
                  color:
                  Colors.green,
                  size: 18,
                )
                    : Text(
                  '$number',
                  style:
                  const TextStyle(
                    color:
                    primaryBlue,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    if (category
                        .trim()
                        .isNotEmpty)
                      Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          top: 3,
                        ),
                        child: Text(
                          category,
                          style:
                          const TextStyle(
                            color:
                            primaryBlue,
                            fontSize: 11,
                            fontWeight:
                            FontWeight
                                .w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (completed)
                const Icon(
                  Icons.check_circle,
                  color:
                  Colors.green,
                  size: 20,
                ),
            ],
          ),

          // ======================================================
          // DATE / TIME
          // ======================================================

          if (date.isNotEmpty ||
              time.isNotEmpty) ...[
            const SizedBox(height: 10),

            if (date.isNotEmpty)
              _smallInfoRow(
                Icons
                    .calendar_today_outlined,
                date,
              ),

            if (time.isNotEmpty)
              _smallInfoRow(
                Icons
                    .access_time_outlined,
                time,
              ),
          ],

          // ======================================================
          // LOCATION
          // ======================================================

          if (location
              .trim()
              .isNotEmpty)
            _smallInfoRow(
              Icons.location_on_outlined,
              location,
            ),

          // ======================================================
          // CHECK-IN BUTTON
          // ======================================================

          if (!completed) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child:
              ElevatedButton.icon(
                onPressed:
                eventId.isEmpty
                    ? null
                    : () =>
                    _openCheckIn(
                      context,
                      event,
                    ),
                icon:
                const Icon(
                  Icons
                      .location_on_outlined,
                  size: 17,
                ),
                label:
                const Text(
                  'Check In',
                ),
                style:
                ElevatedButton
                    .styleFrom(
                  backgroundColor:
                  primaryBlue,
                  foregroundColor:
                  Colors.white,
                  elevation: 0,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 11,
                  ),
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius
                        .circular(
                      11,
                    ),
                  ),
                ),
              ),
            ),
          ]

          // ======================================================
          // COMPLETED LABEL
          // ======================================================

          else ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding:
              const EdgeInsets
                  .symmetric(
                vertical: 10,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFE2F6E9,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  11,
                ),
              ),
              child:
              const Row(
                mainAxisAlignment:
                MainAxisAlignment
                    .center,
                children: [
                  Icon(
                    Icons
                        .check_circle_outline,
                    color:
                    Colors.green,
                    size: 17,
                  ),
                  SizedBox(
                    width: 6,
                  ),
                  Text(
                    'Completed',
                    style:
                    TextStyle(
                      color:
                      Colors.green,
                      fontWeight:
                      FontWeight
                          .w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // NO EVENTS
  // ============================================================

  Widget _buildNoEventsMessage() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(14),
      decoration:
      BoxDecoration(
        color: softBlue,
        borderRadius:
        BorderRadius.circular(
          12,
        ),
      ),
      child:
      const Row(
        children: [
          Icon(
            Icons.event_busy_outlined,
            color: primaryBlue,
            size: 20,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'No tourism events have been assigned to this trail yet.',
              style:
              TextStyle(
                color: greyText,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow(
      IconData icon,
      String text,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 18,
          color: primaryBlue,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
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
    );
  }

  // ============================================================
  // SMALL INFO ROW
  // ============================================================

  Widget _smallInfoRow(
      IconData icon,
      String text,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 5,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,
        children: [
          Icon(
            icon,
            size: 15,
            color: primaryBlue,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style:
              const TextStyle(
                color: greyText,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DESTINATION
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
  // FORMAT TRIP STATUS
  // ============================================================

  String _formatTripStatus(
      String status,
      ) {
    if (status.isEmpty) {
      return '';
    }

    return status
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) {
        if (word.isEmpty) {
          return word;
        }

        return word[0].toUpperCase() +
            word.substring(1);
      },
    )
        .join(' ');
  }

  // ============================================================
  // INT CONVERTER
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
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration:
              const BoxDecoration(
                color: softBlue,
                shape:
                BoxShape.circle,
              ),
              child:
              const Icon(
                Icons.route_outlined,
                color:
                primaryBlue,
                size: 40,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No tourism trails',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                color: navy,
                fontSize: 20,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tourism trails from your ongoing trips will appear here.',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                color: greyText,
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