import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ongoing_trip_service.dart';

class OngoingTripDetailPage extends StatefulWidget {
  final Map<String, dynamic> trip;

  const OngoingTripDetailPage({
    super.key,
    required this.trip,
  });

  @override
  State<OngoingTripDetailPage> createState() =>
      _OngoingTripDetailPageState();
}

class _OngoingTripDetailPageState
    extends State<OngoingTripDetailPage> {
  static const navy = Color(0xFF07195B);
  static const blue = Color(0xFF1478F2);
  static const green = Color(0xFF32B85E);
  static const purple = Color(0xFF9C5CFF);
  static const orange = Color(0xFFFF9D37);
  static const grey = Color(0xFF74809D);

  final service = OngoingTripService();

  bool loading = true;
  bool completing = false;
  String? error;

  List<Map<String, dynamic>> itinerary = [];
  List<Map<String, dynamic>> checkIns = [];

  int expandedDay = 0;

  String get tripId =>
      widget.trip['id']?.toString() ?? '';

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
          await service.loadItinerary(tripId);
      final checks =
          await service.loadCheckIns(tripId);

      if (!mounted) return;
      setState(() {
        itinerary = result;
        checkIns = checks;
      });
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
    final destination =
        (widget.trip['destination_city'] ??
                'Malaysia')
            .toString();
    final title =
        (widget.trip['trip_name'] ??
                '$destination Adventure')
            .toString();

    return Scaffold(
      backgroundColor:
          const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: navy,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'complete') {
                _confirmComplete();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'complete',
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.flag_rounded,
                  ),
                  title:
                      Text('Complete Trip'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: loading
            ? ListView(
                physics:
                    const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 200),
                  Center(
                    child:
                        CircularProgressIndicator(),
                  ),
                ],
              )
            : error != null
                ? _errorBody()
                : _content(),
      ),
    );
  }

  Widget _errorBody() {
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

  Widget _content() {
    final total = _allStops.length;
    final visited = _visitedCount;
    final progress = total == 0
        ? 0.0
        : (visited / total).clamp(0.0, 1.0);

    return ListView(
      physics:
          const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        18,
        8,
        18,
        32,
      ),
      children: [
        Text(
          'Continue your adventure ✨',
          style: const TextStyle(
            color: grey,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 18),
        _summary(progress, visited, total),
        const SizedBox(height: 18),
        _routeOverview(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F5FF),
            borderRadius:
                BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: blue,
                size: 18,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Suggested times only — visit attractions in any order.',
                  style: TextStyle(
                    color: navy,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...List.generate(
          itinerary.length,
          (index) => _daySection(
            itinerary[index],
            index,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            onPressed:
                completing ? null : _confirmComplete,
            icon: const Icon(
              Icons.flag_rounded,
            ),
            label:
                const Text('Complete Trip'),
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              shape:
                  RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(24),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _summary(
    double progress,
    int visited,
    int total,
  ) {
    final distance =
        _double(widget.trip['total_distance_km']);
    final cost =
        _double(widget.trip['estimated_total_cost']);

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 18,
        horizontal: 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE6EBF4),
        ),
        boxShadow: [
          BoxShadow(
            color: navy.withOpacity(.04),
            blurRadius: 14,
            offset:
                const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 70,
                  height: 70,
                  child:
                      CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    backgroundColor:
                        const Color(
                      0xFFE3E8FF,
                    ),
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight:
                        FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metric(
              '$visited / $total',
              'Attractions\nCompleted',
              Icons.hiking_rounded,
              blue,
            ),
          ),
          _divider(),
          Expanded(
            child: _metric(
              distance > 0
                  ? '${distance.toStringAsFixed(1)} km'
                  : '—',
              'Total Travel',
              Icons.directions_walk_rounded,
              purple,
            ),
          ),
          _divider(),
          Expanded(
            child: _metric(
              cost > 0
                  ? 'RM ${cost.toStringAsFixed(0)}'
                  : '—',
              'Est. Total Cost',
              Icons.wallet_rounded,
              purple,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 5),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: navy,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: grey,
            fontSize: 9.5,
            height: 1.15,
          ),
        ),
      ],
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 58,
      margin: const EdgeInsets.symmetric(
        horizontal: 5,
      ),
      color: const Color(0xFFE8ECF4),
    );
  }

  Widget _routeOverview() {
    final stops = _allStops.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFFFBED),
            Color(0xFFF5FAFF),
          ],
        ),
        borderRadius:
            BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE9E4D5),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.map_rounded,
                color: blue,
              ),
              const SizedBox(width: 8),
              const Text(
                'Today Route',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _openWholeTripMap,
                icon: const Icon(
                  Icons.map_outlined,
                  size: 17,
                ),
                label: const Text('View Map'),
              ),
            ],
          ),
          if (stops.isEmpty)
            const Padding(
              padding:
                  EdgeInsets.symmetric(
                vertical: 20,
              ),
              child: Center(
                child: Text(
                  'No itinerary stops saved yet.',
                  style: TextStyle(
                    color: grey,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            Row(
              children: List.generate(
                stops.length,
                (index) {
                  final stop = stops[index];
                  return Expanded(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor:
                              index == 0
                                  ? const Color(
                                      0xFFE7F7EB,
                                    )
                                  : const Color(
                                      0xFFEDE7FF,
                                    ),
                          child: Icon(
                            index == 0
                                ? Icons
                                    .check_rounded
                                : Icons
                                    .location_on_rounded,
                            color: index == 0
                                ? green
                                : purple,
                          ),
                        ),
                        const SizedBox(
                          height: 7,
                        ),
                        Text(
                          _placeName(stop),
                          maxLines: 1,
                          overflow:
                              TextOverflow.ellipsis,
                          textAlign:
                              TextAlign.center,
                          style:
                              const TextStyle(
                            color: navy,
                            fontSize: 10.5,
                            fontWeight:
                                FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _daySection(
    Map<String, dynamic> day,
    int dayIndex,
  ) {
    final stops =
        (day['stops'] as List? ?? const [])
            .map(
              (e) => Map<String, dynamic>.from(
                e as Map,
              ),
            )
            .toList();

    final expanded =
        expandedDay == dayIndex;

    final title =
        (day['custom_title'] ??
                day['generated_title'] ??
                day['title'] ??
                'Day ${dayIndex + 1}')
            .toString();

    return Container(
      margin:
          const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE7ECF4),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                expandedDay =
                    expanded ? -1 : dayIndex;
              });
            },
            borderRadius:
                BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: grey,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 15,
                        fontWeight:
                            FontWeight.w900,
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons
                            .keyboard_arrow_up_rounded
                        : Icons
                            .keyboard_arrow_down_rounded,
                    color: navy,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            ...List.generate(
              stops.length,
              (index) => _stopCard(
                stops[index],
                index,
              ),
            ),
          if (expanded && stops.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(
                15,
                0,
                15,
                18,
              ),
              child: Text(
                'No attractions saved for this day.',
                style: TextStyle(
                  color: grey,
                  fontSize: 11.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stopCard(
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
        stop['id']?.toString() ?? '';

    final checked =
        _isCheckedIn(placeId, itemId);

    final name = _placeName(stop);
    final time = _timeText(stop);
    final image =
        _firstString(place, const [
      'image_url',
      'image_path',
    ]);

    return Container(
      margin: const EdgeInsets.fromLTRB(
        12,
        0,
        12,
        10,
      ),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color:
            const Color(0xFFFBFCFF),
        borderRadius:
            BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius:
                BorderRadius.circular(14),
            child: SizedBox(
              width: 92,
              height: 92,
              child: image.startsWith('http')
                  ? Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (_, __, ___) =>
                              _imageFallback(),
                    )
                  : _imageFallback(),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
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
                            TextOverflow.ellipsis,
                        style:
                            const TextStyle(
                          color: navy,
                          fontSize: 13,
                          fontWeight:
                              FontWeight.w900,
                        ),
                      ),
                    ),
                    if (checked)
                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 8,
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
                            14,
                          ),
                        ),
                        child: const Text(
                          'Completed',
                          style: TextStyle(
                            color: green,
                            fontSize: 9,
                            fontWeight:
                                FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                if (time.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: grey,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        time,
                        style:
                            const TextStyle(
                          color: grey,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                if (checked)
                  const Row(
                    children: [
                      Icon(
                        Icons
                            .check_circle_rounded,
                        color: green,
                        size: 16,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Checked in',
                        style: TextStyle(
                          color: green,
                          fontSize: 10.5,
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _miniAction(
                        Icons
                            .camera_alt_rounded,
                        'Check-in',
                        () => _checkIn(
                          placeId,
                          itemId,
                        ),
                      ),
                      _miniAction(
                        Icons
                            .navigation_rounded,
                        'Navigate',
                        () => _navigate(place),
                      ),
                      _miniAction(
                        Icons.groups_rounded,
                        'Crowd',
                        () => _showCrowd(
                          placeId,
                          name,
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

  Widget _imageFallback() {
    return Container(
      color: const Color(0xFFEAF2FF),
      child: const Icon(
        Icons.landscape_rounded,
        color: blue,
        size: 38,
      ),
    );
  }

  Widget _miniAction(
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius:
          BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.circular(10),
          border: Border.all(
            color:
                const Color(0xFFE3E8F1),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: blue,
              size: 17,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: navy,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkIn(
    String placeId,
    String itemId,
  ) async {
    if (placeId.isEmpty) {
      _message(
        'This itinerary item has no place_id.',
      );
      return;
    }

    try {
      await service.checkIn(
        tripId: tripId,
        placeId: placeId,
        itineraryItemId: itemId,
      );

      await _load();
      if (!mounted) return;
      _message('Check-in saved!');
    } catch (e) {
      if (!mounted) return;
      _message('Unable to check in: $e');
    }
  }

  Future<void> _navigate(
    Map<String, dynamic> place,
  ) async {
    final lat =
        _double(place['latitude']);
    final lng =
        _double(place['longitude']);

    Uri uri;

    if (lat != 0 && lng != 0) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
      );
    } else {
      final name =
          Uri.encodeComponent(
        _firstString(
          place,
          const ['name', 'address'],
        ),
      );
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$name',
      );
    }

    if (!await launchUrl(
      uri,
      mode:
          LaunchMode.externalApplication,
    )) {
      _message('Unable to open maps.');
    }
  }

  Future<void> _openWholeTripMap() async {
    final first = _allStops.isEmpty
        ? null
        : _placeMap(_allStops.first);

    if (first == null) {
      _message('No map locations available yet.');
      return;
    }

    await _navigate(first);
  }

  Future<void> _showCrowd(
    String placeId,
    String name,
  ) async {
    final data =
        await service.loadCrowd(placeId);

    if (!mounted) return;

    final crowd = data == null
        ? 'No crowd forecast available yet.'
        : _crowdText(data);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          20,
          4,
          20,
          28,
        ),
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(
                color: navy,
                fontSize: 18,
                fontWeight:
                    FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              crowd,
              style: const TextStyle(
                color: grey,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _crowdText(
    Map<String, dynamic> data,
  ) {
    for (final key in const [
      'crowd_level',
      'level',
      'status',
      'forecast_level',
      'busyness',
    ]) {
      final value = data[key];
      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return 'Current forecast: ${value.toString()}';
      }
    }

    for (final key in const [
      'score',
      'crowd_score',
      'busyness_score',
      'forecast_score',
    ]) {
      final value = data[key];
      if (value != null) {
        return 'Current crowd score: $value';
      }
    }

    return 'Crowd forecast data is available for this place.';
  }

  Future<void> _confirmComplete() async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(
        title:
            const Text('Complete trip?'),
        content: const Text(
          'This will move the trip to Completed Trips. You can still revisit the trip later.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(
              context,
              false,
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(
              context,
              true,
            ),
            child:
                const Text('Complete'),
          ),
        ],
      ),
    );

    if (answer != true) return;

    setState(() => completing = true);

    try {
      await service.completeTrip(tripId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _message(
        'Unable to complete trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() => completing = false);
      }
    }
  }

  bool _isCheckedIn(
    String placeId,
    String itemId,
  ) {
    return checkIns.any((row) {
      final p = _firstString(
        row,
        const [
          'place_id',
          'destination_place_id',
        ],
      );
      final i = _firstString(
        row,
        const [
          'itinerary_item_id',
          'item_id',
        ],
      );

      return (placeId.isNotEmpty &&
              p == placeId) ||
          (itemId.isNotEmpty &&
              i == itemId);
    });
  }

  List<Map<String, dynamic>>
      get _allStops {
    final result =
        <Map<String, dynamic>>[];

    for (final day in itinerary) {
      final stops =
          day['stops'] as List? ??
              const [];
      for (final raw in stops) {
        result.add(
          Map<String, dynamic>.from(
            raw as Map,
          ),
        );
      }
    }

    return result;
  }

  int get _visitedCount {
    var count = 0;
    for (final stop in _allStops) {
      final place = _placeMap(stop);
      final placeId =
          (place['id'] ??
                  stop['place_id'] ??
                  '')
              .toString();
      final itemId =
          stop['id']?.toString() ?? '';
      if (_isCheckedIn(
        placeId,
        itemId,
      )) {
        count++;
      }
    }
    return count;
  }

  Map<String, dynamic> _placeMap(
    Map<String, dynamic> stop,
  ) {
    final raw = stop['place'];
    if (raw is Map) {
      return Map<String, dynamic>.from(
        raw,
      );
    }
    return stop;
  }

  String _placeName(
    Map<String, dynamic> stop,
  ) {
    final place = _placeMap(stop);
    return _firstString(
      place,
      const [
        'name',
        'place_name',
        'title',
      ],
    ).isNotEmpty
        ? _firstString(
            place,
            const [
              'name',
              'place_name',
              'title',
            ],
          )
        : 'Attraction';
  }

  String _timeText(
    Map<String, dynamic> stop,
  ) {
    final start = _firstString(
      stop,
      const [
        'start_time',
        'suggested_start_time',
        'arrival_time',
      ],
    );
    final end = _firstString(
      stop,
      const [
        'end_time',
        'suggested_end_time',
        'departure_time',
      ],
    );

    if (start.isNotEmpty &&
        end.isNotEmpty) {
      return '$start – $end';
    }
    return start;
  }

  String _firstString(
    Map<String, dynamic> map,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = map[key];
      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  double _double(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(content: Text(text)),
    );
  }
}
