
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'upcoming_trip_detail_page.dart';

class UpcomingTripsPage extends StatefulWidget {
  const UpcomingTripsPage({
    super.key,
  });

  @override
  State<UpcomingTripsPage> createState() =>
      _UpcomingTripsPageState();
}

class _UpcomingTripsPageState
    extends State<UpcomingTripsPage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);
  static const Color green = Color(0xFF32B85E);
  static const Color purple = Color(0xFFA968FF);
  static const Color textGrey = Color(0xFF74809D);

  final SupabaseClient supabase =
      Supabase.instance.client;

  bool loading = true;
  String? error;

  List<Map<String, dynamic>> trips = [];

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = 'Please login first.';
      });
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      // Trips owned by the current user.
      final ownedRows = await supabase
          .from('trips')
          .select()
          .eq('user_id', user.id)
          .eq('is_deleted', false)
          .inFilter(
        'trip_status',
        ['preparing', 'ready'],
      );

      // Trips the user joined through an invitation.
      final membershipRows = await supabase
          .from('trip_members')
          .select('trip_id, role')
          .eq('user_id', user.id);

      final Set<String> ownedIds =
      (ownedRows as List)
          .map(
            (row) =>
            (row as Map)['id'].toString(),
      )
          .toSet();

      final List<String> joinedIds =
      (membershipRows as List)
          .map(
            (row) =>
        (row as Map)['trip_id']
            ?.toString() ??
            '',
      )
          .where(
            (id) =>
        id.isNotEmpty &&
            !ownedIds.contains(id),
      )
          .toList();

      List<dynamic> joinedRows = [];

      if (joinedIds.isNotEmpty) {
        joinedRows = await supabase
            .from('trips')
            .select()
            .inFilter('id', joinedIds)
            .eq('is_deleted', false)
            .inFilter(
          'trip_status',
          ['preparing', 'ready'],
        );
      }

      final Map<String, String> roleByTripId = {
        for (final raw in membershipRows)
          (raw as Map)['trip_id'].toString():
          raw['role']?.toString() ??
              'editor',
      };

      final Map<String, Map<String, dynamic>>
      byId = {};

      for (final raw in ownedRows) {
        final row =
        Map<String, dynamic>.from(
          raw as Map,
        );
        row['_membership_role'] = 'owner';
        byId[row['id'].toString()] = row;
      }

      for (final raw in joinedRows) {
        final row =
        Map<String, dynamic>.from(
          raw as Map,
        );
        row['_membership_role'] =
            roleByTripId[
            row['id'].toString()] ??
                'editor';
        byId[row['id'].toString()] = row;
      }

      final result = byId.values.toList();

      result.sort((a, b) {
        final aDate = DateTime.tryParse(
          a['start_date']?.toString() ?? '',
        );
        final bDate = DateTime.tryParse(
          b['start_date']?.toString() ?? '',
        );

        if (aDate == null && bDate == null) {
          return 0;
        }
        if (aDate == null) return 1;
        if (bDate == null) return -1;

        return aDate.compareTo(bDate);
      });

      if (!mounted) return;

      setState(() {
        trips = result;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: const Text(
          'Upcoming Trips',
          style: TextStyle(
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),

      body: RefreshIndicator(
        onRefresh: _loadTrips,

        child: loading
            ? ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            24,
            120,
            24,
            24,
          ),
          children: [
            Center(
              child: Container(
                width: 90,
                height: 90,
                padding:
                const EdgeInsets.all(
                  12,
                ),
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFFF2F7FF,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    26,
                  ),
                ),
                child: Image.asset(
                  'assets/images/upcoming_trips.png',
                  fit: BoxFit.contain,
                  errorBuilder:
                      (_, __, ___) {
                    return const Icon(
                      Icons
                          .event_available_rounded,
                      color: blue,
                      size: 46,
                    );
                  },
                ),
              ),
            ),
            const SizedBox(
              height: 20,
            ),
            const Text(
              'Loading upcoming trips...',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                color: navy,
                fontSize: 20,
                fontWeight:
                FontWeight.w900,
              ),
            ),
            const SizedBox(
              height: 7,
            ),
            const Text(
              'Checking your saved trips and shared adventures',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                color: textGrey,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(
              height: 22,
            ),
            const Center(
              child: SizedBox(
                width: 30,
                height: 30,
                child:
                CircularProgressIndicator(
                  strokeWidth: 3,
                ),
              ),
            ),
          ],
        )
            : error != null
            ? ListView(
          padding:
          const EdgeInsets.all(
            24,
          ),
          children: [
            Text(
              error!,
              textAlign:
              TextAlign.center,
            ),
          ],
        )
            : trips.isEmpty
            ? ListView(
          children: [
            SizedBox(
              height: 130,
            ),
            Center(
              child: Column(
                children: [
                  Text(
                    '🐯🧳',
                    style:
                    TextStyle(
                      fontSize: 68,
                    ),
                  ),
                  SizedBox(
                    height: 12,
                  ),
                  Text(
                    'No upcoming trips',
                    style:
                    TextStyle(
                      color: navy,
                      fontSize: 22,
                      fontWeight:
                      FontWeight
                          .w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        )
            : ListView(
          padding:
          const EdgeInsets
              .fromLTRB(
            18,
            14,
            18,
            28,
          ),

          children: [
            Text(
              'Prepare your trips before the adventure begins ✨',
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color:
                textGrey,
                fontSize: 13,
              ),
            ),

            const SizedBox(
              height: 20,
            ),

            ...trips.map(
                  (trip) =>
                  Padding(
                    padding:
                    const EdgeInsets
                        .only(
                      bottom: 14,
                    ),
                    child:
                    _buildTripCard(
                      trip,
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripCard(
      Map<String, dynamic> trip,
      ) {
    final String destination =
    (trip['destination_city'] ?? 'Penang').toString();

    final String title =
    (trip['trip_name'] ?? '$destination Adventure').toString();

    final String status =
    (trip['trip_status'] ?? 'preparing').toString();

    final bool ready = status == 'ready';

    final int days = trip['duration_days'] is num
        ? (trip['duration_days'] as num).toInt()
        : int.tryParse(trip['duration_days']?.toString() ?? '') ?? 1;

    final String duration =
    days <= 1 ? '1 Day' : '$days Days ${days - 1} Nights';

    final String style =
    _prettyStyle(trip['travel_style']?.toString() ?? '');

    final String date =
    _formatDate(trip['start_date']);

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () async {
        final bool? changed =
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => UpcomingTripDetailPage(
              trip: trip,
              preferences: {
                'destination': destination,
                'duration_days': trip['duration_days'],
                'travel_style': trip['travel_style'],
                'budget_min': trip['budget_min'],
                'budget_max': trip['budget_max'],
                'start_date': trip['start_date'],
              },
              itinerary: const [],
            ),
          ),
        );

        if (!mounted) {
          return;
        }

        // Delete/update flows return true.
        // Remove it immediately for a smooth UI, then refresh from Supabase.
        if (changed == true) {
          final String changedTripId =
              trip['id']?.toString() ?? '';

          setState(() {
            trips.removeWhere(
                  (row) =>
              row['id']?.toString() ==
                  changedTripId,
            );
          });
        }

        await _loadTrips();
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFE6ECF5),
          ),
          boxShadow: [
            BoxShadow(
              color: navy.withOpacity(.06),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(23),
              ),
              child: SizedBox(
                height: 138,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildTripCover(destination),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(.18),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: ready
                              ? const Color(0xFFE8F8EB)
                              : const Color(0xFFEAF2FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              ready
                                  ? Icons.check_circle_rounded
                                  : Icons.luggage_rounded,
                              size: 15,
                              color: ready ? green : blue,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ready ? 'Ready' : 'Preparing',
                              style: TextStyle(
                                color: ready ? green : blue,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                14,
                12,
                15,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 18,
                            height: 1.12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 9),
                        _infoLine(
                          Icons.location_on_rounded,
                          destination,
                        ),
                        const SizedBox(height: 5),
                        _infoLine(
                          Icons.calendar_today_rounded,
                          date,
                        ),
                        const SizedBox(height: 5),
                        _infoLine(
                          Icons.schedule_rounded,
                          duration,
                        ),
                        if (style.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          _infoLine(
                            Icons.people_alt_rounded,
                            style,
                          ),
                        ],
                        const SizedBox(height: 9),
                        Text(
                          ready
                              ? 'Everything is ready for your trip.'
                              : 'Invite friends or continue editing.',
                          style: const TextStyle(
                            color: textGrey,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF3F7FC),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripCover(String destination) {
    // If you later store a real trip/cover URL, replace this asset fallback
    // with Image.network(...). For now this gives a polished visual using
    // your existing Malaysia Go tiger artwork.
    return Image.asset(
      'assets/images/trip_confirm_tiger.png',
      fit: BoxFit.cover,
      alignment: Alignment.center,
      errorBuilder: (_, __, ___) {
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFFDDF3FF),
                Color(0xFFF5FBFF),
              ],
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            destination,
            style: const TextStyle(
              color: navy,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        );
      },
    );
  }

  Widget _infoLine(
      IconData icon,
      String text,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 15,
          color: textGrey,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: textGrey,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  String _prettyStyle(String raw) {
    final value = raw.trim().toLowerCase();

    switch (value) {
      case 'solo':
        return 'Solo';
      case 'couple':
        return 'Couple';
      case 'family':
        return 'Family';
      case 'friends':
        return 'Friends';
      default:
        if (value.isEmpty) return '';
        return value[0].toUpperCase() + value.substring(1);
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) {
      return 'Date not set';
    }

    final dt = DateTime.tryParse(raw.toString());
    if (dt == null) {
      return raw.toString();
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

}

