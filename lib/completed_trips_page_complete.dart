import 'package:flutter/material.dart';

import '../services/ongoing_trip_service.dart';
import 'ongoing_trip_detail_page_complete.dart';

class CompletedTripsPage extends StatefulWidget {
  const CompletedTripsPage({super.key});

  @override
  State<CompletedTripsPage> createState() =>
      _CompletedTripsPageState();
}

class _CompletedTripsPageState
    extends State<CompletedTripsPage> {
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
          await service.loadTripsByStatus('completed');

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
        centerTitle: true,
        title: const Text(
          'Completed Trips',
          style: TextStyle(
            color: navy,
            fontWeight: FontWeight.w900,
          ),
        ),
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
            child:
                CircularProgressIndicator(),
          ),
        ],
      );
    }

    if (error != null) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding:
            const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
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
            child:
                const Text('Try Again'),
          ),
        ],
      );
    }

    if (trips.isEmpty) {
      return ListView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding:
            const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 110),
          Icon(
            Icons.task_alt_rounded,
            color: Color(0xFFC5B4F7),
            size: 62,
          ),
          SizedBox(height: 15),
          Text(
            'No completed trips yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Trips you finish will be saved here.',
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
      padding:
          const EdgeInsets.fromLTRB(
        18,
        5,
        18,
        30,
      ),
      children: [
        const Text(
          'Revisit your past adventures ✨',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: grey,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color:
                  const Color(0xFFF3ECFF),
              borderRadius:
                  BorderRadius.circular(20),
            ),
            child: Text(
              '✅  ${trips.length} Completed ${trips.length == 1 ? 'Trip' : 'Trips'}',
              style: const TextStyle(
                color: purple,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        ...trips.map(_card),
      ],
    );
  }

  Widget _card(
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

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: service.loadItinerary(
        trip['id'].toString(),
      ),
      builder: (context, itinerarySnap) {
        final itinerary =
            itinerarySnap.data ?? const [];
        final total = itinerary.fold<int>(
          0,
          (sum, day) =>
              sum +
              ((day['stops'] as List?)
                      ?.length ??
                  0),
        );

        return FutureBuilder<List<Map<String, dynamic>>>(
          future: service.loadCheckIns(
            trip['id'].toString(),
          ),
          builder: (context, checkSnap) {
            final visited =
                checkSnap.data?.length ?? 0;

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
                      const Color(0xFFE6EAF2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: navy.withOpacity(.045),
                    blurRadius: 15,
                    offset:
                        const Offset(0, 5),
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
                              Color(0xFFE2F5FF),
                              Color(0xFFF5EEFF),
                            ],
                          ),
                          borderRadius:
                              BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons
                              .photo_camera_back_rounded,
                          color: purple,
                          size: 48,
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
                            const SizedBox(height: 9),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _chip(
                                  _titleCase(
                                    (trip['travel_style'] ??
                                            'solo')
                                        .toString(),
                                  ),
                                  blue,
                                  const Color(
                                    0xFFEAF2FF,
                                  ),
                                ),
                                _chip(
                                  'Completed',
                                  green,
                                  const Color(
                                    0xFFEAF8EC,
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
                                const Text(
                                  '100%',
                                  style:
                                      TextStyle(
                                    color: blue,
                                    fontSize: 11,
                                    fontWeight:
                                        FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const ClipRRect(
                              borderRadius:
                                  BorderRadius.all(
                                Radius.circular(
                                  10,
                                ),
                              ),
                              child:
                                  LinearProgressIndicator(
                                value: 1,
                                minHeight: 6,
                                backgroundColor:
                                    Color(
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
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                CompletedTripDetailPage(
                              trip: trip,
                            ),
                          ),
                        );
                      },
                      style:
                          OutlinedButton.styleFrom(
                        foregroundColor: purple,
                        side: const BorderSide(
                          color:
                              Color(0xFFE3D8FF),
                        ),
                        shape:
                            RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(
                            16,
                          ),
                        ),
                      ),
                      child: const Text(
                        'View Trip  →',
                        style: TextStyle(
                          fontWeight:
                              FontWeight.w900,
                        ),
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
    if (start == null) return 'Completed trip';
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

class CompletedTripDetailPage extends StatefulWidget {
  final Map<String, dynamic> trip;

  const CompletedTripDetailPage({
    super.key,
    required this.trip,
  });

  @override
  State<CompletedTripDetailPage> createState() =>
      _CompletedTripDetailPageState();
}

class _CompletedTripDetailPageState
    extends State<CompletedTripDetailPage> {
  static const navy = Color(0xFF07195B);
  static const purple = Color(0xFF9C5CFF);
  static const green = Color(0xFF32B85E);
  static const grey = Color(0xFF74809D);

  final service = OngoingTripService();

  bool loading = true;
  List<Map<String, dynamic>> itinerary = [];
  List<Map<String, dynamic>> checkIns = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tripId =
        widget.trip['id'].toString();

    final days =
        await service.loadItinerary(tripId);
    final checks =
        await service.loadCheckIns(tripId);

    if (!mounted) return;

    setState(() {
      itinerary = days;
      checkIns = checks;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final name =
        (widget.trip['trip_name'] ??
                'Completed Trip')
            .toString();

    return Scaffold(
      backgroundColor:
          const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: navy,
        title: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: loading
          ? const Center(
              child:
                  CircularProgressIndicator(),
            )
          : ListView(
              padding:
                  const EdgeInsets.fromLTRB(
                18,
                16,
                18,
                30,
              ),
              children: [
                Container(
                  padding:
                      const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color:
                        const Color(
                      0xFFF3ECFF,
                    ),
                    borderRadius:
                        BorderRadius.circular(22),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons
                            .verified_rounded,
                        color: purple,
                        size: 34,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              'Trip Completed! ✨',
                              style: TextStyle(
                                color: navy,
                                fontSize: 18,
                                fontWeight:
                                    FontWeight
                                        .w900,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Revisit your completed itinerary and check-ins.',
                              style: TextStyle(
                                color: grey,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ...List.generate(
                  itinerary.length,
                  (dayIndex) {
                    final day =
                        itinerary[dayIndex];
                    final stops =
                        (day['stops']
                                    as List? ??
                                const [])
                            .map(
                              (e) => Map<
                                      String,
                                      dynamic>.from(
                                e as Map,
                              ),
                            )
                            .toList();

                    return Container(
                      margin:
                          const EdgeInsets.only(
                        bottom: 12,
                      ),
                      padding:
                          const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(
                          20,
                        ),
                        border: Border.all(
                          color:
                              const Color(
                            0xFFE6EBF4,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                        children: [
                          Text(
                            (day['custom_title'] ??
                                    day['generated_title'] ??
                                    day['title'] ??
                                    'Day ${dayIndex + 1}')
                                .toString(),
                            style:
                                const TextStyle(
                              color: navy,
                              fontSize: 15,
                              fontWeight:
                                  FontWeight.w900,
                            ),
                          ),
                          const SizedBox(
                            height: 10,
                          ),
                          ...List.generate(
                            stops.length,
                            (index) {
                              final stop =
                                  stops[index];
                              final place =
                                  stop['place']
                                          is Map
                                      ? Map<String,
                                              dynamic>.from(
                                          stop['place']
                                              as Map,
                                        )
                                      : stop;
                              final name =
                                  (place['name'] ??
                                          place[
                                              'place_name'] ??
                                          'Attraction')
                                      .toString();

                              return Padding(
                                padding:
                                    const EdgeInsets
                                        .symmetric(
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons
                                          .check_circle_rounded,
                                      color: green,
                                      size: 20,
                                    ),
                                    const SizedBox(
                                      width: 9,
                                    ),
                                    Expanded(
                                      child: Text(
                                        name,
                                        style:
                                            const TextStyle(
                                          color: navy,
                                          fontSize: 12.5,
                                          fontWeight:
                                              FontWeight
                                                  .w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
