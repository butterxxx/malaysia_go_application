import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/ongoing_trip_service.dart';

class CompletedTripsPage extends StatefulWidget {
  const CompletedTripsPage({
    super.key,
  });

  @override
  State<CompletedTripsPage> createState() =>
      _CompletedTripsPageState();
}

class _CompletedTripsPageState
    extends State<CompletedTripsPage> {
  static const Color navy =
  Color(0xFF07195B);
  static const Color blue =
  Color(0xFF3478F6);
  static const Color green =
  Color(0xFF32B85E);
  static const Color purple =
  Color(0xFF7657F6);
  static const Color grey =
  Color(0xFF74809D);
  static const Color pageBg =
  Color(0xFFF8FAFF);
  static const Color border =
  Color(0xFFE6EBF4);

  final OngoingTripService service =
  OngoingTripService();

  bool loading = true;
  String? error;

  List<Map<String, dynamic>> trips = [];

  final Map<
      String,
      List<Map<String, dynamic>>>
  itineraryByTrip = {};

  final Map<
      String,
      List<Map<String, dynamic>>>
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
        'completed',
      );

      final nextItineraries = <
          String,
          List<Map<String, dynamic>>>{};

      final nextCheckIns = <
          String,
          List<Map<String, dynamic>>>{};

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
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        elevation: 0,
        foregroundColor: navy,
        centerTitle: true,
        title: const Text(
          'Completed Trips',
          style: TextStyle(
            color: navy,
            fontWeight:
            FontWeight.w900,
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
      return _loadingBody();
    }

    if (error != null) {
      return ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding:
        const EdgeInsets.all(
          24,
        ),
        children: [
          const SizedBox(height: 110),
          const Icon(
            Icons.error_outline_rounded,
            color:
            Colors.redAccent,
            size: 44,
          ),
          const SizedBox(height: 12),
          Text(
            error!,
            textAlign:
            TextAlign.center,
            style: const TextStyle(
              color:
              Colors.redAccent,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            label: const Text(
              'Try Again',
            ),
          ),
        ],
      );
    }

    if (trips.isEmpty) {
      return ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding:
        const EdgeInsets.all(
          24,
        ),
        children: const [
          SizedBox(height: 110),
          Icon(
            Icons.task_alt_rounded,
            color:
            Color(0xFFC5B4F7),
            size: 62,
          ),
          SizedBox(height: 15),
          Text(
            'No completed trips yet',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 21,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Trips you finish will be saved here.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color: grey,
              fontSize: 12,
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (
          context,
          constraints,
          ) {
        final double horizontal =
        constraints.maxWidth <
            420
            ? 14
            : 20;

        return ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          EdgeInsets.fromLTRB(
            horizontal,
            8,
            horizontal,
            30,
          ),
          children: [
            const Text(
              'Revisit your past adventures ✨',
              textAlign:
              TextAlign.center,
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
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFFF3ECFF,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    20,
                  ),
                ),
                child: Text(
                  '✅  ${trips.length} Completed ${trips.length == 1 ? 'Trip' : 'Trips'}',
                  style:
                  const TextStyle(
                    color: purple,
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ...trips.map(
              _tripCard,
            ),
          ],
        );
      },
    );
  }

  Widget _loadingBody() {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      padding:
      const EdgeInsets.fromLTRB(
        20,
        100,
        20,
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
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFF4F1FF,
              ),
              borderRadius:
              BorderRadius.circular(
                28,
              ),
            ),
            child: Image.asset(
              'assets/images/winking_tiger_traveller_mascot.png',
              fit: BoxFit.contain,
              errorBuilder:
                  (_, __, ___) {
                return const Icon(
                  Icons
                      .photo_library_rounded,
                  color: purple,
                  size: 44,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Loading your travel memories...',
          textAlign:
          TextAlign.center,
          style: TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight:
            FontWeight.w900,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Preparing completed trips, attraction photos and check-in memories',
          textAlign:
          TextAlign.center,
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
              color: purple,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tripCard(
      Map<String, dynamic> trip,
      ) {
    final String tripId =
        trip['id']?.toString() ?? '';

    final destination =
    (trip['destination_city'] ??
        'Malaysia')
        .toString();

    final name =
    (trip['trip_name'] ??
        '$destination Adventure')
        .toString();

    final itinerary =
        itineraryByTrip[tripId] ??
            const <Map<String, dynamic>>[];

    final checkIns =
        checkInsByTrip[tripId] ??
            const <Map<String, dynamic>>[];

    final int total =
    _totalStops(
      itinerary,
    );

    final int visited =
    _visitedCount(
      itinerary,
      checkIns,
    );

    final double progress =
    total <= 0
        ? 0
        : (visited / total)
        .clamp(
      0.0,
      1.0,
    );

    final String? cover =
    _firstAvailableAttractionImage(
      itinerary,
    );

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 14,
      ),
      padding:
      const EdgeInsets.all(
        14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        border: Border.all(
          color: border,
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(
              .045,
            ),
            blurRadius: 15,
            offset:
            const Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (
                context,
                constraints,
                ) {
              final bool compact =
                  constraints.maxWidth <
                      330;

              if (compact) {
                return Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    _tripCover(
                      cover,
                      width:
                      double.infinity,
                      height: 150,
                    ),
                    const SizedBox(
                      height: 12,
                    ),
                    _tripInfo(
                      trip: trip,
                      name: name,
                      visited:
                      visited,
                      total: total,
                      progress:
                      progress,
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  _tripCover(
                    cover,
                    width: 102,
                    height: 102,
                  ),
                  const SizedBox(
                    width: 13,
                  ),
                  Expanded(
                    child: _tripInfo(
                      trip: trip,
                      name: name,
                      visited:
                      visited,
                      total: total,
                      progress:
                      progress,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child:
            OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(
                  context,
                ).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CompletedTripDetailPage(
                          trip: trip,
                          preloadedItinerary:
                          itinerary,
                          preloadedCheckIns:
                          checkIns,
                        ),
                  ),
                );
              },
              icon: const Icon(
                Icons
                    .photo_library_outlined,
                size: 18,
              ),
              label: const Text(
                'View Trip Memories',
              ),
              style:
              OutlinedButton.styleFrom(
                foregroundColor:
                purple,
                side:
                const BorderSide(
                  color:
                  Color(
                    0xFFE3D8FF,
                  ),
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    16,
                  ),
                ),
                textStyle:
                const TextStyle(
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tripInfo({
    required Map<String, dynamic>
    trip,
    required String name,
    required int visited,
    required int total,
    required double progress,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow:
          TextOverflow.ellipsis,
          style: const TextStyle(
            color: navy,
            fontSize: 17,
            fontWeight:
            FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _dateRange(trip),
          style: const TextStyle(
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
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(
              child: Text(
                '$visited / $total places visited',
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 10.5,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${(progress * 100).round()}%',
              style:
              const TextStyle(
                color: purple,
                fontSize: 10.5,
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
            valueColor:
            const AlwaysStoppedAnimation<
                Color>(
              purple,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tripCover(
      String? imageUrl, {
        required double width,
        required double height,
      }) {
    if (imageUrl == null ||
        imageUrl.isEmpty) {
      return _tripCoverFallback(
        width,
        height,
      );
    }

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        18,
      ),
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder:
            (_, __, ___) {
          return _tripCoverFallback(
            width,
            height,
          );
        },
      ),
    );
  }

  Widget _tripCoverFallback(
      double width,
      double height,
      ) {
    return Container(
      width: width,
      height: height,
      decoration:
      BoxDecoration(
        gradient:
        const LinearGradient(
          colors: [
            Color(
              0xFFE2F5FF,
            ),
            Color(
              0xFFF5EEFF,
            ),
          ],
        ),
        borderRadius:
        BorderRadius.circular(
          18,
        ),
      ),
      child: const Icon(
        Icons
            .photo_camera_back_rounded,
        color: purple,
        size: 42,
      ),
    );
  }

  int _totalStops(
      List<Map<String, dynamic>>
      itinerary,
      ) {
    int total = 0;

    for (final day in itinerary) {
      total +=
          (day['stops'] as List?)
              ?.length ??
              0;
    }

    return total;
  }

  int _visitedCount(
      List<Map<String, dynamic>>
      itinerary,
      List<Map<String, dynamic>>
      checkIns,
      ) {
    final placeIds =
    <String>{};

    for (final day in itinerary) {
      final rawStops =
          day['stops'] as List? ??
              const [];

      for (final raw in rawStops) {
        if (raw is! Map) {
          continue;
        }

        final stop =
        Map<String, dynamic>.from(
          raw,
        );

        final place =
        _placeMap(stop);

        final placeId =
        (place['id'] ??
            stop['place_id'] ??
            '')
            .toString();

        if (placeId.isNotEmpty) {
          placeIds.add(placeId);
        }
      }
    }

    final checked =
    checkIns
        .map(
          (row) =>
          (row['place_id'] ??
              '')
              .toString(),
    )
        .where(
          (id) =>
      id.isNotEmpty &&
          placeIds.contains(id),
    )
        .toSet();

    return checked.length;
  }

  String? _firstAvailableAttractionImage(
      List<Map<String, dynamic>>
      itinerary,
      ) {
    for (final day in itinerary) {
      final rawStops =
          day['stops'] as List? ??
              const [];

      for (final raw in rawStops) {
        if (raw is! Map) {
          continue;
        }

        final stop =
        Map<String, dynamic>.from(
          raw,
        );

        final place =
        _placeMap(stop);

        final image =
        _resolvePlaceImageUrl(
          place,
          stop,
        );

        if (image != null &&
            image.isNotEmpty) {
          return image;
        }
      }
    }

    return null;
  }

  Map<String, dynamic> _placeMap(
      Map<String, dynamic> stop,
      ) {
    final rawPlace =
    stop['place'];

    if (rawPlace is Map) {
      return Map<String, dynamic>.from(
        rawPlace,
      );
    }

    final rawPlaces =
    stop['places'];

    if (rawPlaces is Map) {
      return Map<String, dynamic>.from(
        rawPlaces,
      );
    }

    return stop;
  }

  String? _resolvePlaceImageUrl(
      Map<String, dynamic> place,
      Map<String, dynamic> stop,
      ) {
    for (final raw in [
      place['image_url'],
      stop['image_url'],
    ]) {
      final value =
          raw?.toString().trim() ?? '';

      if (value.startsWith(
        'http://',
      ) ||
          value.startsWith(
            'https://',
          )) {
        return value;
      }
    }

    for (final raw in [
      place['image_path'],
      stop['image_path'],
    ]) {
      String path =
          raw?.toString().trim() ?? '';

      if (path.isEmpty ||
          path.toLowerCase() ==
              'null') {
        continue;
      }

      if (path.startsWith(
        'http://',
      ) ||
          path.startsWith(
            'https://',
          )) {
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
        continue;
      }

      return Supabase
          .instance.client.storage
          .from('place-images')
          .getPublicUrl(path);
    }

    return null;
  }

  Widget _chip(
      String text,
      Color foreground,
      Color background,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(
          14,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight:
          FontWeight.w800,
        ),
      ),
    );
  }

  String _titleCase(
      String value,
      ) {
    if (value.isEmpty) {
      return value;
    }

    return value[0]
        .toUpperCase() +
        value.substring(1);
  }

  String _dateRange(
      Map<String, dynamic> trip,
      ) {
    final start =
    DateTime.tryParse(
      trip['start_date']
          ?.toString() ??
          '',
    );

    final end =
    DateTime.tryParse(
      trip['end_date']
          ?.toString() ??
          '',
    );

    if (start == null) {
      return 'Completed trip';
    }

    final s =
        '${_month(start.month)} ${start.day}';

    if (end == null) {
      return s;
    }

    return '$s – ${_month(end.month)} ${end.day}, ${end.year}';
  }

  String _month(
      int m,
      ) {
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

class CompletedTripDetailPage
    extends StatefulWidget {
  final Map<String, dynamic> trip;

  final List<Map<String, dynamic>>?
  preloadedItinerary;

  final List<Map<String, dynamic>>?
  preloadedCheckIns;

  const CompletedTripDetailPage({
    super.key,
    required this.trip,
    this.preloadedItinerary,
    this.preloadedCheckIns,
  });

  @override
  State<CompletedTripDetailPage>
  createState() =>
      _CompletedTripDetailPageState();
}

class _CompletedTripDetailPageState
    extends State<
        CompletedTripDetailPage> {
  static const Color navy =
  Color(0xFF07195B);
  static const Color blue =
  Color(0xFF3478F6);
  static const Color purple =
  Color(0xFF7657F6);
  static const Color green =
  Color(0xFF32B85E);
  static const Color grey =
  Color(0xFF74809D);
  static const Color pageBg =
  Color(0xFFF8FAFF);
  static const Color border =
  Color(0xFFE6EBF4);

  final OngoingTripService service =
  OngoingTripService();

  bool loading = true;
  String? error;

  List<Map<String, dynamic>> itinerary =
  [];

  List<Map<String, dynamic>> checkIns =
  [];

  @override
  void initState() {
    super.initState();

    final preloadedItinerary =
        widget.preloadedItinerary;

    final preloadedCheckIns =
        widget.preloadedCheckIns;

    if (preloadedItinerary != null &&
        preloadedCheckIns != null) {
      itinerary =
          preloadedItinerary;

      checkIns =
          preloadedCheckIns;

      loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final tripId =
          widget.trip['id']
              ?.toString() ??
              '';

      final values =
      await Future.wait([
        service.loadItinerary(
          tripId,
        ),
        service.loadCheckIns(
          tripId,
        ),
      ]);

      if (!mounted) {
        return;
      }

      setState(() {
        itinerary =
        values[0];

        checkIns =
        values[1];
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
  Widget build(
      BuildContext context,
      ) {
    final name =
    (widget.trip['trip_name'] ??
        'Completed Trip')
        .toString();

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: Text(
          name,
          maxLines: 1,
          overflow:
          TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight:
            FontWeight.w900,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: loading
            ? _detailLoading()
            : error != null
            ? _detailError()
            : RefreshIndicator(
          onRefresh: _load,
          child:
          _detailContent(),
        ),
      ),
    );
  }

  Widget _detailLoading() {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      padding:
      const EdgeInsets.fromLTRB(
        20,
        110,
        20,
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
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFF4F1FF,
              ),
              borderRadius:
              BorderRadius.circular(
                28,
              ),
            ),
            child: Image.asset(
              'assets/images/winking_tiger_traveller_mascot.png',
              fit: BoxFit.contain,
              errorBuilder:
                  (_, __, ___) {
                return const Icon(
                  Icons
                      .photo_library_rounded,
                  color: purple,
                  size: 44,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Loading your trip memories...',
          textAlign:
          TextAlign.center,
          style: TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight:
            FontWeight.w900,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Preparing attraction photos and check-in memories',
          textAlign:
          TextAlign.center,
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
              color: purple,
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailError() {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      padding:
      const EdgeInsets.all(
        24,
      ),
      children: [
        const SizedBox(height: 120),
        const Icon(
          Icons.error_outline_rounded,
          color:
          Colors.redAccent,
          size: 44,
        ),
        const SizedBox(height: 12),
        Text(
          error!,
          textAlign:
          TextAlign.center,
          style: const TextStyle(
            color:
            Colors.redAccent,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _load,
          icon: const Icon(
            Icons.refresh_rounded,
          ),
          label:
          const Text(
            'Try Again',
          ),
        ),
      ],
    );
  }

  Widget _detailContent() {
    final int total =
        _allStops.length;

    final int visited =
        _visitedCount;

    final double progress =
    total <= 0
        ? 0
        : (visited / total)
        .clamp(
      0.0,
      1.0,
    );

    return LayoutBuilder(
      builder: (
          context,
          constraints,
          ) {
        final double horizontal =
        constraints.maxWidth <
            420
            ? 14
            : 20;

        return ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          EdgeInsets.fromLTRB(
            horizontal,
            16,
            horizontal,
            30,
          ),
          children: [
            _completedHero(
              visited,
              total,
              progress,
            ),
            const SizedBox(
              height: 18,
            ),
            ...List.generate(
              itinerary.length,
                  (dayIndex) =>
                  _dayCard(
                    itinerary[
                    dayIndex],
                    dayIndex,
                  ),
            ),
          ],
        );
      },
    );
  }

  Widget _completedHero(
      int visited,
      int total,
      double progress,
      ) {
    return Container(
      padding:
      const EdgeInsets.all(
        18,
      ),
      decoration: BoxDecoration(
        gradient:
        const LinearGradient(
          colors: [
            Color(
              0xFFF3ECFF,
            ),
            Color(
              0xFFF7FBFF,
            ),
          ],
        ),
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFE8DFFF,
          ),
        ),
      ),
      child: Column(
        children: [
          const Row(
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
                      'Revisit your itinerary and travel memories.',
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
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$visited / $total places visited',
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 11.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style:
                const TextStyle(
                  color: purple,
                  fontSize: 12,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
            child:
            LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor:
              Colors.white,
              valueColor:
              const AlwaysStoppedAnimation<
                  Color>(
                purple,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(
      Map<String, dynamic> day,
      int dayIndex,
      ) {
    final stops =
    (day['stops'] as List? ??
        const [])
        .whereType<Map>()
        .map(
          (e) =>
      Map<String, dynamic>.from(
        e,
      ),
    )
        .toList();

    final title =
    (day['custom_title'] ??
        day['generated_title'] ??
        day['title'] ??
        'Day ${dayIndex + 1}')
        .toString();

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 14,
      ),
      padding:
      const EdgeInsets.all(
        14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        border: Border.all(
          color: border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor:
                const Color(
                  0xFFF1ECFF,
                ),
                child: Text(
                  '${dayIndex + 1}',
                  style:
                  const TextStyle(
                    color: purple,
                    fontSize: 11,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${stops.length} places',
                style:
                const TextStyle(
                  color: grey,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(
            stops.length,
                (index) =>
                _memoryCard(
                  stops[index],
                  index,
                ),
          ),
        ],
      ),
    );
  }

  Widget _memoryCard(
      Map<String, dynamic> stop,
      int index,
      ) {
    final place =
    _placeMap(stop);

    final placeId =
    (place['id'] ??
        stop['place_id'] ??
        '')
        .toString();

    final itemId =
    (stop['itinerary_item_id'] ??
        stop['id'] ??
        '')
        .toString();

    final checkIn =
    _matchingCheckIn(
      placeId,
      itemId,
    );

    final checked =
        checkIn != null;

    final name =
    (place['name'] ??
        place[
        'place_name'] ??
        'Attraction')
        .toString();

    final attractionImage =
    _resolvePlaceImageUrl(
      place,
      stop,
    );

    final checkInPhoto =
        checkIn?['photo_url']
            ?.toString()
            .trim() ??
            '';

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 11,
      ),
      padding:
      const EdgeInsets.all(
        10,
      ),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFFBFCFF,
        ),
        borderRadius:
        BorderRadius.circular(
          17,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFEDF1F7,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (
            context,
            constraints,
            ) {
          final bool compact =
              constraints.maxWidth <
                  310;

          final info =
          _memoryInfo(
            name: name,
            stop: stop,
            checked: checked,
            checkIn: checkIn,
            checkInPhoto:
            checkInPhoto,
          );

          if (compact) {
            return Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                _attractionImage(
                  attractionImage,
                  width:
                  double.infinity,
                  height: 150,
                ),
                const SizedBox(
                  height: 10,
                ),
                info,
              ],
            );
          }

          return Row(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,
            children: [
              _attractionImage(
                attractionImage,
                width: 84,
                height: 84,
              ),
              const SizedBox(
                width: 11,
              ),
              Expanded(
                child: info,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _memoryInfo({
    required String name,
    required Map<String, dynamic>
    stop,
    required bool checked,
    required Map<String, dynamic>?
    checkIn,
    required String checkInPhoto,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 2,
                overflow:
                TextOverflow
                    .ellipsis,
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 12.5,
                  height: 1.15,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ),
            if (checked)
              Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 4,
                ),
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFFEAF8EC,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
                child:
                const Text(
                  'Visited',
                  style: TextStyle(
                    color: green,
                    fontSize: 8.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        if (_timeText(stop)
            .isNotEmpty) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: grey,
                size: 14,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _timeText(stop),
                  style:
                  const TextStyle(
                    color: grey,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (checked) ...[
          const SizedBox(height: 7),
          Row(
            children: [
              const Icon(
                Icons
                    .check_circle_rounded,
                color: green,
                size: 15,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _checkInTimeText(
                    checkIn,
                  ),
                  style:
                  const TextStyle(
                    color: green,
                    fontSize: 10,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (checkInPhoto
            .isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () =>
                _showPhotoPreview(
                  checkInPhoto,
                ),
            borderRadius:
            BorderRadius.circular(
              12,
            ),
            child: Container(
              width:
              double.infinity,
              padding:
              const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFF0FBF2,
                ),
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                border:
                Border.all(
                  color:
                  const Color(
                    0xFFD8F1DD,
                  ),
                ),
              ),
              child:
              const Row(
                children: [
                  Icon(
                    Icons
                        .photo_rounded,
                    color: green,
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'View Check-in Photo',
                      style:
                      TextStyle(
                        color: green,
                        fontSize: 10.5,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                  ),
                  Icon(
                    Icons
                        .arrow_forward_ios_rounded,
                    color: green,
                    size: 12,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _attractionImage(
      String? imageUrl, {
        required double width,
        required double height,
      }) {
    if (imageUrl == null ||
        imageUrl.isEmpty) {
      return _attractionFallback(
        width,
        height,
      );
    }

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        13,
      ),
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder:
            (_, __, ___) {
          return _attractionFallback(
            width,
            height,
          );
        },
      ),
    );
  }

  Widget _attractionFallback(
      double width,
      double height,
      ) {
    return Container(
      width: width,
      height: height,
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFEAF2FF,
        ),
        borderRadius:
        BorderRadius.circular(
          13,
        ),
      ),
      child: const Icon(
        Icons.landscape_rounded,
        color: blue,
        size: 32,
      ),
    );
  }

  void _showPhotoPreview(
      String photoUrl,
      ) {
    showDialog<void>(
      context: context,
      builder: (
          dialogContext,
          ) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          const EdgeInsets.all(
            18,
          ),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  22,
                ),
                child: Container(
                  color:
                  Colors.black,
                  constraints:
                  BoxConstraints(
                    maxHeight:
                    MediaQuery
                        .sizeOf(
                      dialogContext,
                    )
                        .height *
                        .78,
                    maxWidth:
                    MediaQuery
                        .sizeOf(
                      dialogContext,
                    )
                        .width *
                        .94,
                  ),
                  child:
                  InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child:
                    Image.network(
                      photoUrl,
                      fit:
                      BoxFit.contain,
                      loadingBuilder:
                          (
                          context,
                          child,
                          progress,
                          ) {
                        if (progress ==
                            null) {
                          return child;
                        }

                        return const SizedBox(
                          height: 320,
                          child:
                          Center(
                            child:
                            CircularProgressIndicator(
                              color:
                              Colors.white,
                            ),
                          ),
                        );
                      },
                      errorBuilder:
                          (
                          _,
                          __,
                          ___,
                          ) {
                        return const SizedBox(
                          height: 280,
                          child:
                          Center(
                            child:
                            Text(
                              'Unable to load photo.',
                              style:
                              TextStyle(
                                color:
                                Colors.white,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child:
                IconButton.filled(
                  onPressed: () =>
                      Navigator.pop(
                        dialogContext,
                      ),
                  icon: const Icon(
                    Icons.close_rounded,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Map<String, dynamic>>
  get _allStops {
    final result =
    <Map<String, dynamic>>[];

    for (final day in itinerary) {
      final raw =
          day['stops'] as List? ??
              const [];

      for (final item in raw) {
        if (item is Map) {
          result.add(
            Map<String, dynamic>.from(
              item,
            ),
          );
        }
      }
    }

    return result;
  }

  int get _visitedCount {
    int count = 0;

    for (final stop in _allStops) {
      final place =
      _placeMap(stop);

      final placeId =
      (place['id'] ??
          stop['place_id'] ??
          '')
          .toString();

      final itemId =
      (stop['itinerary_item_id'] ??
          stop['id'] ??
          '')
          .toString();

      if (_matchingCheckIn(
        placeId,
        itemId,
      ) !=
          null) {
        count++;
      }
    }

    return count;
  }

  Map<String, dynamic>? _matchingCheckIn(
      String placeId,
      String itemId,
      ) {
    for (final row in checkIns) {
      final rowPlace =
      (row['place_id'] ??
          row[
          'destination_place_id'] ??
          '')
          .toString();

      final rowItem =
      (row[
      'itinerary_item_id'] ??
          row['item_id'] ??
          '')
          .toString();

      if ((placeId.isNotEmpty &&
          rowPlace ==
              placeId) ||
          (itemId.isNotEmpty &&
              rowItem == itemId)) {
        return row;
      }
    }

    return null;
  }

  Map<String, dynamic> _placeMap(
      Map<String, dynamic> stop,
      ) {
    final rawPlace =
    stop['place'];

    if (rawPlace is Map) {
      return Map<String, dynamic>.from(
        rawPlace,
      );
    }

    final rawPlaces =
    stop['places'];

    if (rawPlaces is Map) {
      return Map<String, dynamic>.from(
        rawPlaces,
      );
    }

    return stop;
  }

  String? _resolvePlaceImageUrl(
      Map<String, dynamic> place,
      Map<String, dynamic> stop,
      ) {
    for (final raw in [
      place['image_url'],
      stop['image_url'],
    ]) {
      final value =
          raw?.toString().trim() ?? '';

      if (value.startsWith(
        'http://',
      ) ||
          value.startsWith(
            'https://',
          )) {
        return value;
      }
    }

    for (final raw in [
      place['image_path'],
      stop['image_path'],
    ]) {
      String path =
          raw?.toString().trim() ?? '';

      if (path.isEmpty ||
          path.toLowerCase() ==
              'null') {
        continue;
      }

      if (path.startsWith(
        'http://',
      ) ||
          path.startsWith(
            'https://',
          )) {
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
        continue;
      }

      return Supabase
          .instance.client.storage
          .from('place-images')
          .getPublicUrl(path);
    }

    return null;
  }

  String _timeText(
      Map<String, dynamic> stop,
      ) {
    final start =
    (stop['start_time'] ??
        stop[
        'suggested_start_time'] ??
        '')
        .toString();

    final end =
    (stop['end_time'] ??
        stop[
        'suggested_end_time'] ??
        '')
        .toString();

    if (start.isNotEmpty &&
        end.isNotEmpty) {
      return '${_shortTime(start)} – ${_shortTime(end)}';
    }

    return _shortTime(start);
  }

  String _shortTime(
      String value,
      ) {
    if (value.isEmpty) {
      return '';
    }

    final parts =
    value.split(':');

    if (parts.length < 2) {
      return value;
    }

    final hour =
    int.tryParse(
      parts[0],
    );

    final minute =
    int.tryParse(
      parts[1],
    );

    if (hour == null ||
        minute == null) {
      return value;
    }

    final displayHour =
    hour == 0
        ? 12
        : hour > 12
        ? hour - 12
        : hour;

    final period =
    hour >= 12
        ? 'PM'
        : 'AM';

    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  String _checkInTimeText(
      Map<String, dynamic>? row,
      ) {
    if (row == null) {
      return 'Checked in';
    }

    final raw =
    (row['checked_in_at'] ??
        row['created_at'] ??
        '')
        .toString();

    final parsed =
    DateTime.tryParse(raw);

    if (parsed == null) {
      return 'Checked in';
    }

    final local =
    parsed.toLocal();

    final displayHour =
    local.hour == 0
        ? 12
        : local.hour > 12
        ? local.hour - 12
        : local.hour;

    final period =
    local.hour >= 12
        ? 'PM'
        : 'AM';

    return 'Visited at $displayHour:${local.minute.toString().padLeft(2, '0')} $period';
  }
}
