import 'package:flutter/material.dart';

import '../services/trip_lifecycle_service.dart';
import 'ai_itinerary_page.dart';
import 'trip_invite_page.dart';

class UpcomingTripDetailPage extends StatefulWidget {
  final Map<String, dynamic> trip;
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  /// Hook this to reopen your editable AI itinerary.
  final VoidCallback? onEditItinerary;

  /// Hook this to your actual Ongoing Trip page later.
  final VoidCallback? onOpenOngoingTrip;

  const UpcomingTripDetailPage({
    super.key,
    required this.trip,
    required this.preferences,
    required this.itinerary,
    this.onEditItinerary,
    this.onOpenOngoingTrip,
  });

  @override
  State<UpcomingTripDetailPage> createState() => _UpcomingTripDetailPageState();
}

class _UpcomingTripDetailPageState extends State<UpcomingTripDetailPage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);
  static const Color green = Color(0xFF32B85E);
  static const Color textGrey = Color(0xFF74809D);

  final TripLifecycleService lifecycle = TripLifecycleService();

  late String status;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    status = (widget.trip['trip_status'] ??
        widget.trip['status'] ??
        'preparing')
        .toString();
  }

  String get tripId => (widget.trip['id'] ?? '').toString();

  String get destination =>
      (widget.trip['destination_city'] ??
          widget.trip['destination'] ??
          widget.preferences['destination'] ??
          'Penang')
          .toString();

  DateTime? get startDate {
    final raw = widget.trip['start_date'] ??
        widget.preferences['start_date'];
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  bool get isReady => status == 'ready';
  bool get isOngoing => status == 'ongoing';

  int get placeCount => widget.itinerary.fold<int>(0, (sum, day) {
    final stops = day['stops'];
    return sum + (stops is List ? stops.length : 0);
  });

  bool get canStartToday {
    final start = startDate;
    if (start == null) return true;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tripDay = DateTime(start.year, start.month, start.day);

    return !today.isBefore(tripDay);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: Text(
          '$destination Trip',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit') {
                await _openEditItinerary();
              } else if (value == 'invite' && tripId.isNotEmpty) {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TripInvitePage(
                      tripId: tripId,
                      destination: destination,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.edit_rounded),
                  title: Text('Edit Itinerary'),
                ),
              ),
              PopupMenuItem(
                value: 'invite',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.group_add_rounded),
                  title: Text('Invite Friends'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
        children: [
          _statusHero(),
          const SizedBox(height: 14),
          _quickActions(),
          const SizedBox(height: 14),
          _checklist(),
          const SizedBox(height: 14),
          _itineraryPreview(),
          const SizedBox(height: 18),
          _bottomAction(),
        ],
      ),
    );
  }

  Widget _statusHero() {
    final ready = isReady;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: ready
              ? const [Color(0xFFF2FFF4), Color(0xFFFBFFF7)]
              : const [Color(0xFFF2F8FF), Color(0xFFF8FBFF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: ready
              ? const Color(0xFFD7F0DB)
              : const Color(0xFFDCEAFF),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ready
                  ? const Color(0xFFE3F8E7)
                  : const Color(0xFFE8F2FF),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              ready ? '✅' : '🧳',
              style: const TextStyle(fontSize: 38),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ready ? 'Everything Ready! ✨' : 'Trip Preparation',
                  style: TextStyle(
                    color: ready ? green : navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  ready
                      ? 'Your plan is ready. Start the trip when the adventure begins.'
                      : 'Invite friends or keep making final changes until you are satisfied.',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActions() {
    return Row(
      children: [
        Expanded(
          child: _actionCard(
            icon: Icons.edit_rounded,
            label: 'Edit',
            onTap: () async {
              await _openEditItinerary();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _actionCard(
            icon: Icons.group_add_rounded,
            label: 'Invite',
            onTap: tripId.isEmpty
                ? null
                : () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TripInvitePage(
                    tripId: tripId,
                    destination: destination,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _actionCard(
            icon: Icons.map_outlined,
            label: 'Itinerary',
            onTap: () {
              _openFullItinerary();
            },
          ),
        ),
      ],
    );
  }


  // ============================================================
  // EDIT / VIEW ITINERARY
  // ============================================================

  Future<void> _openEditItinerary() async {
    // If a parent page supplied a custom edit flow, use it.
    if (widget.onEditItinerary != null) {
      widget.onEditItinerary!.call();
      return;
    }

    // Otherwise reopen the existing AI Itinerary editor with the
    // current preferences and itinerary.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AIItineraryPage(
          preferences: Map<String, dynamic>.from(
            widget.preferences,
          ),
          itinerary: widget.itinerary
              .map(
                (day) => Map<String, dynamic>.from(day),
          )
              .toList(),
        ),
      ),
    );

    if (!mounted) return;

    setState(() {});
  }

  void _openFullItinerary() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _UpcomingTripItineraryPage(
          destination: destination,
          itinerary: widget.itinerary,
          onEdit: _openEditItinerary,
        ),
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE6ECF5)),
        ),
        child: Column(
          children: [
            Icon(icon, color: blue, size: 23),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: navy,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _checklist() {
    final rows = <Map<String, dynamic>>[
      {
        'done': true,
        'label': 'Itinerary saved',
      },
      {
        'done': placeCount > 0,
        'label': '$placeCount places planned',
      },
      {
        'done': true,
        'label': 'Friends are optional',
      },
      {
        'done': isReady,
        'label': 'Marked ready for trip',
      },
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7ECF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ready Checklist',
            style: TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          ...rows.map((row) {
            final done = row['done'] == true;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: done ? green : const Color(0xFFB9C2D3),
                    size: 21,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    row['label'].toString(),
                    style: const TextStyle(
                      color: navy,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _itineraryPreview() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7ECF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.route_rounded, color: blue),
              SizedBox(width: 8),
              Text(
                'Trip Plan',
                style: TextStyle(
                  color: navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(widget.itinerary.length, (index) {
            final day = widget.itinerary[index];
            final stops = day['stops'] is List
                ? (day['stops'] as List).length
                : 0;
            final title = (day['custom_title'] ??
                day['generated_title'] ??
                day['title'] ??
                'Day ${index + 1}')
                .toString();

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFEAF2FF),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: blue,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '$stops places',
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _bottomAction() {
    if (!isReady) {
      return SizedBox(
        height: 58,
        child: ElevatedButton.icon(
          onPressed: busy ? null : _markReady,
          icon: const Icon(Icons.check_circle_rounded),
          label: const Text('Everything Ready'),
          style: ElevatedButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        if (!canStartToday)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E8),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Icon(Icons.schedule_rounded, color: Color(0xFFFFA000)),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'This trip is ready. Start Trip becomes available on the trip start date.',
                    style: TextStyle(
                      color: navy,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(
          height: 58,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: busy || !canStartToday ? null : _startTrip,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              canStartToday ? 'Start Trip' : 'Waiting for Start Date',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFD8DFEA),
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _markReady() async {
    if (tripId.isEmpty) return;

    setState(() => busy = true);
    try {
      await lifecycle.markReady(tripId);
      if (!mounted) return;
      setState(() => status = 'ready');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to mark trip ready: $e')),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _startTrip() async {
    if (tripId.isEmpty) return;

    setState(() => busy = true);
    try {
      await lifecycle.startTrip(tripId);
      if (!mounted) return;

      setState(() => status = 'ongoing');

      if (widget.onOpenOngoingTrip != null) {
        widget.onOpenOngoingTrip!.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Trip started! Check-in and progress features can now be enabled.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to start trip: $e')),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}
class _UpcomingTripItineraryPage extends StatelessWidget {
  final String destination;
  final List<Map<String, dynamic>> itinerary;
  final Future<void> Function() onEdit;

  const _UpcomingTripItineraryPage({
    required this.destination,
    required this.itinerary,
    required this.onEdit,
  });

  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);
  static const Color textGrey = Color(0xFF74809D);
  static const Color border = Color(0xFFE6ECF5);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: Text(
          '$destination Itinerary',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Itinerary',
            onPressed: () async {
              await onEdit();
            },
            icon: const Icon(
              Icons.edit_rounded,
              color: blue,
            ),
          ),
        ],
      ),
      body: itinerary.isEmpty
          ? const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No itinerary items are available yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textGrey,
              fontSize: 14,
            ),
          ),
        ),
      )
          : ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          18,
          16,
          18,
          30,
        ),
        itemCount: itinerary.length,
        separatorBuilder: (_, __) =>
        const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final day = itinerary[index];

          final List<dynamic> rawStops =
          day['stops'] is List
              ? day['stops'] as List
              : const [];

          final String title =
          (day['custom_title'] ??
              day['generated_title'] ??
              day['title'] ??
              'Day ${index + 1}')
              .toString();

          final String? date =
          day['date']?.toString();

          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(22),
              border: Border.all(
                color: border,
              ),
              boxShadow: [
                BoxShadow(
                  color: navy.withOpacity(.035),
                  blurRadius: 14,
                  offset: const Offset(
                    0,
                    5,
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    16,
                    15,
                    16,
                    13,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment:
                        Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFEAF2FF,
                          ),
                          borderRadius:
                          BorderRadius.circular(
                            12,
                          ),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: blue,
                            fontSize: 14,
                            fontWeight:
                            FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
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
                                fontSize: 15,
                                fontWeight:
                                FontWeight
                                    .w900,
                              ),
                            ),
                            if (date != null &&
                                date.isNotEmpty) ...[
                              const SizedBox(
                                height: 3,
                              ),
                              Text(
                                date,
                                style:
                                const TextStyle(
                                  color:
                                  textGrey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        '${rawStops.length} places',
                        style: const TextStyle(
                          color: textGrey,
                          fontSize: 11,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                if (rawStops.isEmpty)
                  const Padding(
                    padding:
                    EdgeInsets.fromLTRB(
                      16,
                      2,
                      16,
                      16,
                    ),
                    child: Text(
                      'No places planned for this day.',
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  ...List.generate(
                    rawStops.length,
                        (stopIndex) {
                      final raw =
                      rawStops[stopIndex];

                      final Map<String, dynamic>
                      stop = raw is Map
                          ? Map<String, dynamic>.from(
                        raw,
                      )
                          : <String, dynamic>{};

                      final String name =
                      (stop['name'] ??
                          stop['place_name'] ??
                          stop['title'] ??
                          'Place ${stopIndex + 1}')
                          .toString();

                      final String time =
                      _stopTime(stop);

                      return Container(
                        margin:
                        const EdgeInsets.fromLTRB(
                          14,
                          0,
                          14,
                          10,
                        ),
                        padding:
                        const EdgeInsets.all(
                          12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFF8FAFE,
                          ),
                          borderRadius:
                          BorderRadius.circular(
                            16,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor:
                              const Color(
                                0xFFEDE7FF,
                              ),
                              child: Text(
                                '${stopIndex + 1}',
                                style:
                                const TextStyle(
                                  color: Color(
                                    0xFF7B5AE8,
                                  ),
                                  fontSize: 11,
                                  fontWeight:
                                  FontWeight
                                      .w900,
                                ),
                              ),
                            ),
                            const SizedBox(
                              width: 10,
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                                children: [
                                  Text(
                                    name,
                                    maxLines: 2,
                                    overflow:
                                    TextOverflow
                                        .ellipsis,
                                    style:
                                    const TextStyle(
                                      color: navy,
                                      fontSize: 13,
                                      fontWeight:
                                      FontWeight
                                          .w800,
                                    ),
                                  ),
                                  if (time.isNotEmpty) ...[
                                    const SizedBox(
                                      height: 4,
                                    ),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons
                                              .schedule_rounded,
                                          size: 14,
                                          color:
                                          textGrey,
                                        ),
                                        const SizedBox(
                                          width: 5,
                                        ),
                                        Expanded(
                                          child: Text(
                                            time,
                                            maxLines: 1,
                                            overflow:
                                            TextOverflow
                                                .ellipsis,
                                            style:
                                            const TextStyle(
                                              color:
                                              textGrey,
                                              fontSize:
                                              10.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    14,
                    2,
                    14,
                    14,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 43,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await onEdit();
                      },
                      icon: const Icon(
                        Icons.edit_rounded,
                        size: 17,
                      ),
                      label: const Text(
                        'Edit This Itinerary',
                      ),
                      style:
                      OutlinedButton.styleFrom(
                        foregroundColor: blue,
                        side: const BorderSide(
                          color: blue,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            17,
                          ),
                        ),
                        textStyle:
                        const TextStyle(
                          fontSize: 12,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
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

  static String _stopTime(
      Map<String, dynamic> stop,
      ) {
    final String start =
    (stop['start_time'] ??
        stop['suggested_start_time'] ??
        '')
        .toString();

    final String end =
    (stop['end_time'] ??
        stop['suggested_end_time'] ??
        '')
        .toString();

    if (start.isEmpty && end.isEmpty) {
      return '';
    }

    if (start.isNotEmpty && end.isNotEmpty) {
      return '$start – $end';
    }

    return start.isNotEmpty ? start : end;
  }
}
