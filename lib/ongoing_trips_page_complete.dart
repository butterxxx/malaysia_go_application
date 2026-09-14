
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  final Map<String, List<Map<String, dynamic>>>
  itineraryByTrip = {};
  final Map<String, List<Map<String, dynamic>>>
  checkInsByTrip = {};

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
      await service.loadTripsByStatus(
        'ongoing',
      );

      final nextItineraries =
      <String,
          List<Map<String, dynamic>>>{};

      final nextCheckIns =
      <String,
          List<Map<String, dynamic>>>{};

      // Do not render half-loaded trip cards.
      // Wait for itinerary + check-ins for every ongoing trip first.
      await Future.wait(
        result.map(
              (trip) async {
            final tripId =
                trip['id']
                    ?.toString() ??
                    '';

            if (tripId.isEmpty) {
              return;
            }

            final values =
            await Future.wait([
              service.loadItinerary(
                tripId,
              ),
              service.loadCheckIns(
                tripId,
              ),
            ]);

            nextItineraries[tripId] =
            values[0];

            nextCheckIns[tripId] =
            values[1];
          },
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        trips = result;

        itineraryByTrip
          ..clear()
          ..addAll(
            nextItineraries,
          );

        checkInsByTrip
          ..clear()
          ..addAll(
            nextCheckIns,
          );
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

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
        padding: const EdgeInsets.fromLTRB(
          24,
          120,
          24,
          24,
        ),
        children: [
          Center(
            child: Container(
              width: 92,
              height: 92,
              padding:
              const EdgeInsets.all(
                12,
              ),
              decoration: BoxDecoration(
                color:
                const Color(
                  0xFFF3F7FF,
                ),
                borderRadius:
                BorderRadius.circular(
                  28,
                ),
              ),
              child: Image.asset(
                'assets/images/tiger_ongoing_trip.png',
                fit: BoxFit.contain,
                errorBuilder:
                    (_, __, ___) {
                  return const Icon(
                    Icons
                        .travel_explore_rounded,
                    color: blue,
                    size: 48,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Loading your adventure...',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 20,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Preparing trip progress, places and check-ins',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: grey,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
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
      (trip['travel_style'] ?? 'solo')
          .toString(),
    );

    final role =
    (trip['_membership_role'] ??
        'owner')
        .toString();

    final tripId =
        trip['id']?.toString() ?? '';

    final itinerary =
        itineraryByTrip[tripId] ??
            const <Map<String, dynamic>>[];

    final checks =
        checkInsByTrip[tripId] ??
            const <Map<String, dynamic>>[];

    final total =
    _totalStops(itinerary);

    final visited =
        checks.length;

    final progress =
    total <= 0
        ? 0.0
        : (visited / total)
        .clamp(
      0.0,
      1.0,
    );

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 14,
      ),
      padding:
      const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(24),
        border: Border.all(
          color:
          const Color(
            0xFFE5EAF3,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(.05),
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
              ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  20,
                ),
                child: _buildTripCover(
                  itinerary,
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
                      BorderRadius.circular(
                        10,
                      ),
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
                  Color(
                    0xFFD9E5FF,
                  ),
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
  }


  // ============================================================
  // TRIP COVER IMAGE
  // ============================================================

  Widget _buildTripCover(
      List<Map<String, dynamic>> itinerary,
      ) {
    final String? imageUrl =
    _firstAvailablePlaceImageUrl(
      itinerary,
    );

    if (imageUrl == null ||
        imageUrl.isEmpty) {
      return _tripCoverFallback();
    }

    return Image.network(
      imageUrl,
      width: 108,
      height: 108,
      fit: BoxFit.cover,
      errorBuilder:
          (_, __, ___) {
        return _tripCoverFallback();
      },
    );
  }

  String? _firstAvailablePlaceImageUrl(
      List<Map<String, dynamic>> itinerary,
      ) {
    for (final day in itinerary) {
      final dynamic rawStops =
      day['stops'];

      if (rawStops is! List) {
        continue;
      }

      for (final rawStop in rawStops) {
        if (rawStop is! Map) {
          continue;
        }

        final stop =
        Map<String, dynamic>.from(
          rawStop,
        );

        final dynamic rawPlace =
        stop['place'];

        final dynamic rawPlaces =
        stop['places'];

        final place =
        rawPlace is Map
            ? Map<String, dynamic>.from(
          rawPlace,
        )
            : rawPlaces is Map
            ? Map<String, dynamic>.from(
          rawPlaces,
        )
            : <String, dynamic>{};

        // Prefer direct image_url.
        for (final raw in [
          stop['image_url'],
          place['image_url'],
        ]) {
          final value =
              raw?.toString().trim() ?? '';

          if (_isHttpUrl(value)) {
            return value;
          }
        }

        // Otherwise resolve image_path from Supabase Storage.
        for (final raw in [
          stop['image_path'],
          place['image_path'],
        ]) {
          final value =
              raw?.toString().trim() ?? '';

          final url =
          _resolvePlaceImageUrl(
            value,
          );

          if (url != null &&
              url.isNotEmpty) {
            return url;
          }
        }
      }
    }

    return null;
  }

  String? _resolvePlaceImageUrl(
      String rawPath,
      ) {
    String path =
    rawPath.trim();

    if (path.isEmpty ||
        path.toLowerCase() == 'null') {
      return null;
    }

    if (_isHttpUrl(path)) {
      return path;
    }

    if (path.startsWith(
      'place-images/',
    )) {
      path = path.substring(
        'place-images/'.length,
      );
    }

    if (path.isEmpty) {
      return null;
    }

    return Supabase.instance.client.storage
        .from('place-images')
        .getPublicUrl(path);
  }

  bool _isHttpUrl(
      String value,
      ) {
    return value.startsWith('http://') ||
        value.startsWith('https://');
  }

  Widget _tripCoverFallback() {
    return Container(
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

