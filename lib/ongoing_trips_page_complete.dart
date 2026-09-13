import 'package:flutter/material.dart';

import '../services/ongoing_trip_service.dart';
import 'ongoing_trip_detail_page_complete.dart';

class OngoingTripsPage extends StatefulWidget {
  const OngoingTripsPage({super.key});

  @override
  State<OngoingTripsPage> createState() =>
      _OngoingTripsPageState();
}

class _OngoingTripsPageState
    extends State<OngoingTripsPage> {
  static const navy = Color(0xFF07195B);
  static const blue = Color(0xFF1478F2);
  static const green = Color(0xFF32B85E);
  static const purple = Color(0xFF9C5CFF);
  static const grey = Color(0xFF74809D);

  final service = OngoingTripService();

  bool loading = true;
  String? error;
  List<Map<String, dynamic>> trips = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result =
          await service.loadTripsByStatus('ongoing');
      if (!mounted) return;
      setState(() => trips = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: const Text(
          'Ongoing Trips',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: navy,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _body(),
      ),
    );
  }

  Widget _body() {
    if (loading) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 180),
          Center(
            child: CircularProgressIndicator(),
          ),
        ],
      );
    }

    if (error != null) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            error!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
          TextButton(
            onPressed: _load,
            child: const Text('Try Again'),
          ),
        ],
      );
    }

    if (trips.isEmpty) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 100),
          Icon(
            Icons.luggage_rounded,
            color: Color(0xFFB9C8E5),
            size: 62,
          ),
          SizedBox(height: 16),
          Text(
            'No ongoing trips',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Start a ready trip and it will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: grey,
              fontSize: 12,
            ),
          ),
        ],
      );
    }

    return ListView(
      physics:
          const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        18,
        6,
        18,
        30,
      ),
      children: [
        const Text(
          'Choose a trip to continue your adventure ✨',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: grey,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF8EC),
              borderRadius:
                  BorderRadius.circular(20),
            ),
            child: Text(
              '🧳  ${trips.length} Active ${trips.length == 1 ? 'Trip' : 'Trips'}',
              style: const TextStyle(
                color: green,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        ...trips.map(_tripCard),
      ],
    );
  }

  Widget _tripCard(
    Map<String, dynamic> trip,
  ) {
    final destination =
        (trip['destination_city'] ??
                'Malaysia')
            .toString();

    final name =
        (trip['trip_name'] ??
                '$destination Adventure')
            .toString();

    final travelStyle =
        _titleCase(
      (trip['travel_style'] ?? 'solo').toString(),
    );

    final role =
        (trip['_membership_role'] ?? 'owner')
            .toString();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: service.loadItinerary(
        trip['id'].toString(),
      ),
      builder: (context, snapshot) {
        final itinerary =
            snapshot.data ?? const [];
        final total = _totalStops(itinerary);

        return FutureBuilder<List<Map<String, dynamic>>>(
          future: service.loadCheckIns(
            trip['id'].toString(),
          ),
          builder: (context, checkSnapshot) {
            final visited =
                checkSnapshot.data?.length ?? 0;
            final progress = total <= 0
                ? 0.0
                : (visited / total)
                    .clamp(0.0, 1.0);

            return Container(
              margin:
                  const EdgeInsets.only(bottom: 14),
              padding:
                  const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.circular(24),
                border: Border.all(
                  color:
                      const Color(0xFFE5EAF3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: navy.withOpacity(.05),
                    blurRadius: 16,
                    offset:
                        const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 108,
                        height: 108,
                        decoration: BoxDecoration(
                          gradient:
                              const LinearGradient(
                            colors: [
                              Color(0xFFDFF3FF),
                              Color(0xFFF3EEFF),
                            ],
                          ),
                          borderRadius:
                              BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.travel_explore_rounded,
                          color: blue,
                          size: 50,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 2,
                              overflow:
                                  TextOverflow.ellipsis,
                              style:
                                  const TextStyle(
                                color: navy,
                                fontSize: 17,
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _dateRange(trip),
                              style:
                                  const TextStyle(
                                color: grey,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _chip(
                                  travelStyle,
                                  blue,
                                  const Color(
                                    0xFFEAF2FF,
                                  ),
                                ),
                                _chip(
                                  'In Progress',
                                  green,
                                  const Color(
                                    0xFFEAF8EC,
                                  ),
                                ),
                                if (role != 'owner')
                                  _chip(
                                    'Shared',
                                    purple,
                                    const Color(
                                      0xFFF2EAFF,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Text(
                                  '$visited / $total places visited',
                                  style:
                                      const TextStyle(
                                    color: navy,
                                    fontSize: 11,
                                    fontWeight:
                                        FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${(progress * 100).round()}%',
                                  style:
                                      const TextStyle(
                                    color: blue,
                                    fontSize: 11,
                                    fontWeight:
                                        FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(10),
                              child:
                                  LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor:
                                    const Color(
                                  0xFFE8EDF5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 43,
                    child: OutlinedButton(
                      onPressed: () async {
                        await Navigator.of(context)
                            .push(
                          MaterialPageRoute(
                            builder: (_) =>
                                OngoingTripDetailPage(
                              trip: trip,
                            ),
                          ),
                        );
                        await _load();
                      },
                      style:
                          OutlinedButton.styleFrom(
                        foregroundColor: blue,
                        side: const BorderSide(
                          color:
                              Color(0xFFD9E5FF),
                        ),
                        shape:
                            RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(
                            16,
                          ),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Trip',
                            style: TextStyle(
                              fontWeight:
                                  FontWeight.w900,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _chip(
    String text,
    Color foreground,
    Color background,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
            BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  int _totalStops(
    List<Map<String, dynamic>> itinerary,
  ) {
    return itinerary.fold(
      0,
      (sum, day) =>
          sum +
          ((day['stops'] as List?)?.length ?? 0),
    );
  }

  String _titleCase(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() +
        value.substring(1);
  }

  String _dateRange(
    Map<String, dynamic> trip,
  ) {
    final start = DateTime.tryParse(
      trip['start_date']?.toString() ?? '',
    );
    final end = DateTime.tryParse(
      trip['end_date']?.toString() ?? '',
    );

    if (start == null) return 'Trip in progress';

    final s =
        '${_month(start.month)} ${start.day}';
    if (end == null) return s;

    return '$s – ${_month(end.month)} ${end.day}, ${end.year}';
  }

  String _month(int m) {
    const names = [
      '',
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
    return names[m];
  }
}
