import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AIItineraryPage extends StatefulWidget {
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  const AIItineraryPage({
    super.key,
    required this.preferences,
    required this.itinerary,
  });

  @override
  State<AIItineraryPage> createState() =>
      _AIItineraryPageState();
}

class _AIItineraryPageState
    extends State<AIItineraryPage> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color darkBlue =
  Color(0xFF07195B);

  static const Color primaryBlue =
  Color(0xFF1478F2);

  static const Color textGrey =
  Color(0xFF7885A3);

  static const Color lightBorder =
  Color(0xFFE6EBF3);

  final SupabaseClient supabase =
      Supabase.instance.client;

  final MapController mapController =
  MapController();

  late List<Map<String, dynamic>> days;

  int selectedDayIndex = 0;
  int? selectedStopIndex;

  bool isConfirming = false;
  bool isReplacing = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    days = widget.itinerary.map(
          (day) {
        final copied =
        Map<String, dynamic>.from(
          day,
        );

        copied['stops'] =
        List<Map<String, dynamic>>.from(
          ((day['stops'] ?? []) as List)
              .map(
                (stop) =>
            Map<String, dynamic>.from(
              stop,
            ),
          ),
        );

        return copied;
      },
    ).toList();
  }

  // ============================================================
  // PREFERENCES
  // ============================================================

  String get destination =>
      widget.preferences[
      'destination']
          ?.toString() ??
          '';

  String get city =>
      widget.preferences['city']
          ?.toString() ??
          '';

  String get state =>
      widget.preferences['state']
          ?.toString() ??
          '';

  String get travelStyle =>
      widget.preferences[
      'travel_style']
          ?.toString() ??
          '';

  int get durationDays =>
      _toInt(
        widget.preferences[
        'duration_days'],
      );

  double get budgetMin =>
      _toDouble(
        widget.preferences[
        'budget_min'],
      );

  double get budgetMax =>
      _toDouble(
        widget.preferences[
        'budget_max'],
      );

  List<String> get interests {
    final raw =
    widget.preferences['interests'];

    if (raw is List) {
      return raw
          .map(
            (e) => e.toString(),
      )
          .toList();
    }

    return [];
  }

  Map<String, dynamic>? get currentDay {
    if (days.isEmpty) {
      return null;
    }

    if (selectedDayIndex >=
        days.length) {
      selectedDayIndex =
          days.length - 1;
    }

    return days[
    selectedDayIndex];
  }

  List<Map<String, dynamic>>
  get currentStops {
    if (currentDay == null) {
      return [];
    }

    return List<Map<String, dynamic>>.from(
      currentDay!['stops'] ?? [],
    );
  }

  // ============================================================
  // TOTALS
  // ============================================================

  double get totalCost {
    double value = 0;

    for (final day in days) {
      final stops =
      List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        value += _toDouble(
          stop['entry_fee'],
        );
      }
    }

    return value;
  }

  double get totalDistance {
    double value = 0;

    for (final day in days) {
      final stops =
      List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        value += _toDouble(
          stop['distance_km'],
        );
      }
    }

    return value;
  }

  int get totalTravelMinutes {
    int value = 0;

    for (final day in days) {
      final stops =
      List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        value += _toInt(
          stop['travel_minutes'],
        );
      }
    }

    return value;
  }

  int get totalVisitMinutes {
    int value = 0;

    for (final day in days) {
      final stops =
      List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        value += _toInt(
          stop[
          'average_visit_minutes'],
        );
      }
    }

    return value;
  }

  String get formattedTotalTime {
    final int total =
        totalVisitMinutes +
            totalTravelMinutes;

    final int hours =
        total ~/ 60;

    final int minutes =
        total % 60;

    return '${hours}h ${minutes}m';
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics:
                const BouncingScrollPhysics(),

                padding:
                const EdgeInsets.fromLTRB(
                  15,
                  10,
                  15,
                  22,
                ),

                child: Column(
                  children: [
                    _buildHeader(),

                    const SizedBox(
                      height: 16,
                    ),

                    _buildPreferenceSummary(),

                    const SizedBox(
                      height: 25,
                    ),

                    _buildDayTabs(),

                    const SizedBox(
                      height: 14,
                    ),

                    if (days.isNotEmpty)
                      _buildDayCard(),

                    if (days.isNotEmpty) ...[
                      const SizedBox(
                        height: 13,
                      ),
                      _buildTotalCard(),
                    ],
                  ],
                ),
              ),
            ),

            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 92,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 10,
            child: _buildBackButton(),
          ),

          Positioned(
            left: 55,
            right: 108,
            top: 6,
            child: Column(
              children: [
                const Text(
                  'Your AI Itinerary',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 22,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  [
                    destination,
                    '$durationDays Days',
                    travelStyle,
                  ].join(' • '),

                  maxLines: 1,

                  overflow:
                  TextOverflow.ellipsis,

                  textAlign:
                  TextAlign.center,

                  style:
                  const TextStyle(
                    color: textGrey,
                    fontSize: 11.5,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: 0,
            top: 0,
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.end,
              children: [
                Container(
                  height: 42,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 13,
                  ),
                  decoration:
                  BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      24,
                    ),
                    border:
                    Border.all(
                      color:
                      lightBorder,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      Text('✨'),
                      SizedBox(
                        width: 5,
                      ),
                      Text(
                        'Step 2 of 2',
                        style:
                        TextStyle(
                          color:
                          primaryBlue,
                          fontSize:
                          12,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 9,
                ),

                Row(
                  children: [
                    _stepLine(),
                    const SizedBox(
                      width: 4,
                    ),
                    _stepLine(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor:
      Colors.black.withOpacity(
        .10,
      ),
      shape:
      const CircleBorder(),
      child: InkWell(
        customBorder:
        const CircleBorder(),
        onTap: () =>
            Navigator.pop(
              context,
            ),
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons
                .arrow_back_rounded,
            color: darkBlue,
            size: 27,
          ),
        ),
      ),
    );
  }

  Widget _stepLine() {
    return Container(
      width: 40,
      height: 5,
      decoration: BoxDecoration(
        color: primaryBlue,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
    );
  }

  // ============================================================
  // PREFERENCE SUMMARY
  // ============================================================

  Widget _buildPreferenceSummary() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(
        8,
      ),
      decoration: BoxDecoration(
        color:
        const Color(0xFFFAFBFD),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFEDF1F5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black
                .withOpacity(
              .035,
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
      child: Row(
        children: [
          Expanded(
            child: _summaryItem(
              title:
              'Destination',
              value:
              destination,
              icon:
              Icons.location_on_rounded,
              color:
              const Color(
                0xFFFF4F85,
              ),
              background:
              const Color(
                0xFFFFF0F5,
              ),
            ),
          ),

          const SizedBox(
            width: 6,
          ),

          Expanded(
            child: _summaryItem(
              title: 'Interests',
              value:
              interests.join(
                ', ',
              ),
              icon:
              Icons.favorite_rounded,
              color:
              const Color(
                0xFF9257EB,
              ),
              background:
              const Color(
                0xFFF7F0FF,
              ),
            ),
          ),

          const SizedBox(
            width: 6,
          ),

          Expanded(
            child: _summaryItem(
              title: 'Budget',
              value:
              'RM${budgetMin.toStringAsFixed(0)}–RM${budgetMax.toStringAsFixed(0)}',
              icon: Icons
                  .account_balance_wallet_rounded,
              color:
              const Color(
                0xFF35B945,
              ),
              background:
              const Color(
                0xFFF1FAEF,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryItem({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      height: 79,
      padding:
      const EdgeInsets.symmetric(
        horizontal: 8,
      ),
      decoration:
      BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(
          14,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration:
            BoxDecoration(
              color: color
                  .withOpacity(
                .12,
              ),
              shape:
              BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: color,
              size: 21,
            ),
          ),

          const SizedBox(
            width: 7,
          ),

          Expanded(
            child: Column(
              mainAxisAlignment:
              MainAxisAlignment
                  .center,
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Text(
                  title,
                  style:
                  const TextStyle(
                    color:
                    textGrey,
                    fontSize: 9,
                    fontWeight:
                    FontWeight
                        .w600,
                  ),
                ),

                const SizedBox(
                  height: 3,
                ),

                Text(
                  value,
                  maxLines: 2,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  const TextStyle(
                    color:
                    darkBlue,
                    fontSize: 11,
                    height: 1.15,
                    fontWeight:
                    FontWeight
                        .w800,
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
  // DAY TABS
  // ============================================================

  Widget _buildDayTabs() {
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        days.length,
        separatorBuilder:
            (_, __) =>
        const SizedBox(
          width: 10,
        ),
        itemBuilder: (
            context,
            index,
            ) {
          final bool selected =
              index ==
                  selectedDayIndex;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedDayIndex =
                    index;

                selectedStopIndex =
                null;
              });

              Future.delayed(
                const Duration(
                  milliseconds:
                  150,
                ),
                _fitMap,
              );
            },

            child:
            AnimatedContainer(
              duration:
              const Duration(
                milliseconds: 160,
              ),

              width: 145,

              alignment:
              Alignment.center,

              decoration:
              BoxDecoration(
                color: selected
                    ? const Color(
                  0xFFF6FAFF,
                )
                    : Colors.white,

                borderRadius:
                BorderRadius
                    .circular(
                  25,
                ),

                border:
                Border.all(
                  color: selected
                      ? primaryBlue
                      : lightBorder,

                  width: selected
                      ? 1.6
                      : 1,
                ),
              ),

              child: Row(
                mainAxisAlignment:
                MainAxisAlignment
                    .center,
                children: [
                  Icon(
                    Icons
                        .calendar_month_rounded,
                    size: 18,
                    color: selected
                        ? primaryBlue
                        : const Color(
                      0xFFA2ADC2,
                    ),
                  ),

                  const SizedBox(
                    width: 7,
                  ),

                  Text(
                    'Day ${index + 1}',
                    style:
                    TextStyle(
                      color: selected
                          ? primaryBlue
                          : const Color(
                        0xFF8994AB,
                      ),
                      fontSize: 13,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // DAY CARD
  // ============================================================

  Widget _buildDayCard() {
    final day =
    currentDay!;

    final stops =
        currentStops;

    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.fromLTRB(
        13,
        14,
        13,
        16,
      ),

      decoration:
      BoxDecoration(
        color: Colors.white,

        borderRadius:
        BorderRadius.circular(
          22,
        ),

        border: Border.all(
          color:
          const Color(
            0xFFE9EDF3,
          ),
        ),

        boxShadow: [
          BoxShadow(
            color:
            Colors.black
                .withOpacity(
              .045,
            ),
            blurRadius:
            16,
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
          Row(
            children: [
              const Text(
                '☀️',
                style:
                TextStyle(
                  fontSize: 23,
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              Expanded(
                child: Text(
                  'Day ${selectedDayIndex + 1} • ${day['title'] ?? ''}',

                  maxLines: 1,

                  overflow:
                  TextOverflow
                      .ellipsis,

                  style:
                  const TextStyle(
                    color:
                    darkBlue,
                    fontSize: 16,
                    fontWeight:
                    FontWeight
                        .w900,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 12,
          ),

          _buildMap(),

          const SizedBox(
            height: 12,
          ),

          if (stops.isEmpty)
            const Padding(
              padding:
              EdgeInsets.all(
                20,
              ),
              child: Text(
                'No places available for this day.',
              ),
            )
          else
            ...List.generate(
              stops.length,
                  (index) =>
                  _buildStopRow(
                    stops[index],
                    index,
                  ),
            ),

          if (stops.isNotEmpty) ...[
            const SizedBox(
              height: 9,
            ),

            Row(
              children: [
                Expanded(
                  child:
                  _actionButton(
                    label:
                    'Replace',
                    icon:
                    Icons.refresh_rounded,
                    color:
                    primaryBlue,
                    onTap:
                    _replaceSelected,
                  ),
                ),

                const SizedBox(
                  width: 7,
                ),

                Expanded(
                  child:
                  _actionButton(
                    label:
                    'Reorder',
                    icon:
                    Icons.swap_vert_rounded,
                    color:
                    const Color(
                      0xFF9857EB,
                    ),
                    onTap:
                    _reorder,
                  ),
                ),

                const SizedBox(
                  width: 7,
                ),

                Expanded(
                  child:
                  _actionButton(
                    label:
                    'Remove',
                    icon:
                    Icons.delete_outline_rounded,
                    color:
                    const Color(
                      0xFFFF5A70,
                    ),
                    onTap:
                    _removeSelected,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // MAP
  // ============================================================

  Widget _buildMap() {
    final validStops =
    currentStops.where(
          (stop) {
        return _toDouble(
          stop['latitude'],
        ) !=
            0 &&
            _toDouble(
              stop['longitude'],
            ) !=
                0;
      },
    ).toList();

    if (validStops.isEmpty) {
      return Container(
        height: 215,
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFF4F8FC,
          ),
          borderRadius:
          BorderRadius
              .circular(
            17,
          ),
        ),
        child: const Column(
          mainAxisAlignment:
          MainAxisAlignment
              .center,
          children: [
            Icon(
              Icons.map_outlined,
              color:
              Color(
                0xFF99A8BE,
              ),
              size: 40,
            ),
            SizedBox(
              height: 6,
            ),
            Text(
              'Map coordinates unavailable',
              style:
              TextStyle(
                color:
                textGrey,
                fontSize:
                11,
              ),
            ),
          ],
        ),
      );
    }

    final points =
    validStops
        .map(
          (stop) => LatLng(
        _toDouble(
          stop[
          'latitude'],
        ),
        _toDouble(
          stop[
          'longitude'],
        ),
      ),
    )
        .toList();

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        17,
      ),
      child: SizedBox(
        height: 225,
        child: FlutterMap(
          mapController:
          mapController,

          options: MapOptions(
            initialCenter:
            points.first,

            initialZoom:
            13,

            onMapReady: () {
              Future.delayed(
                const Duration(
                  milliseconds:
                  200,
                ),
                _fitMap,
              );
            },
          ),

          children: [
            TileLayer(
              urlTemplate:
              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

              userAgentPackageName:
              'malaysia_go_application',
            ),

            if (points.length >
                1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points:
                    points,
                    strokeWidth:
                    4,
                    color:
                    primaryBlue,
                  ),
                ],
              ),

            MarkerLayer(
              markers:
              List.generate(
                validStops
                    .length,
                    (index) {
                  final stop =
                  validStops[
                  index];

                  return Marker(
                    point:
                    LatLng(
                      _toDouble(
                        stop[
                        'latitude'],
                      ),
                      _toDouble(
                        stop[
                        'longitude'],
                      ),
                    ),

                    width: 42,
                    height: 42,

                    child:
                    GestureDetector(
                      onTap: () {
                        final realIndex =
                        currentStops
                            .indexWhere(
                              (s) =>
                          s['id'] ==
                              stop[
                              'id'],
                        );

                        if (realIndex >=
                            0) {
                          setState(
                                () {
                              selectedStopIndex =
                                  realIndex;
                            },
                          );
                        }
                      },

                      child:
                      Container(
                        alignment:
                        Alignment
                            .center,

                        decoration:
                        BoxDecoration(
                          color:
                          _markerColor(
                            index,
                          ),

                          shape:
                          BoxShape
                              .circle,

                          border:
                          Border
                              .all(
                            color:
                            Colors
                                .white,
                            width: 3,
                          ),

                          boxShadow: [
                            BoxShadow(
                              color:
                              Colors.black.withOpacity(
                                .15,
                              ),
                              blurRadius:
                              5,
                            ),
                          ],
                        ),

                        child:
                        Text(
                          '${index + 1}',

                          style:
                          const TextStyle(
                            color:
                            Colors.white,
                            fontSize:
                            14,
                            fontWeight:
                            FontWeight
                                .w900,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _fitMap() {
    final points =
    currentStops
        .where(
          (stop) =>
      _toDouble(
        stop[
        'latitude'],
      ) !=
          0 &&
          _toDouble(
            stop[
            'longitude'],
          ) !=
              0,
    )
        .map(
          (stop) => LatLng(
        _toDouble(
          stop[
          'latitude'],
        ),
        _toDouble(
          stop[
          'longitude'],
        ),
      ),
    )
        .toList();

    if (points.isEmpty) {
      return;
    }

    if (points.length == 1) {
      mapController.move(
        points.first,
        14,
      );

      return;
    }

    mapController.fitCamera(
      CameraFit.bounds(
        bounds:
        LatLngBounds.fromPoints(
          points,
        ),

        padding:
        const EdgeInsets.all(
          38,
        ),
      ),
    );
  }

  // ============================================================
  // STOP ROW
  // ============================================================

  Widget _buildStopRow(
      Map<String, dynamic> stop,
      int index,
      ) {
    final bool selected =
        selectedStopIndex ==
            index;

    final String start =
        stop['start_time']
            ?.toString() ??
            '';

    final String end =
        stop['end_time']
            ?.toString() ??
            '';

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedStopIndex =
              index;
        });
      },

      child: Container(
        margin:
        const EdgeInsets.only(
          bottom: 8,
        ),

        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment
              .start,

          children: [
            SizedBox(
              width: 50,

              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,

                    alignment:
                    Alignment
                        .center,

                    decoration:
                    BoxDecoration(
                      color:
                      _markerColor(
                        index,
                      ).withOpacity(
                        .14,
                      ),

                      shape:
                      BoxShape
                          .circle,
                    ),

                    child: Text(
                      '${index + 1}',

                      style:
                      TextStyle(
                        color:
                        _markerColor(
                          index,
                        ),

                        fontSize:
                        18,

                        fontWeight:
                        FontWeight
                            .w900,
                      ),
                    ),
                  ),

                  if (index <
                      currentStops
                          .length -
                          1)
                    Container(
                      width: 2,
                      height: 57,

                      margin:
                      const EdgeInsets
                          .symmetric(
                        vertical: 4,
                      ),

                      color:
                      const Color(
                        0xFFD9DEEA,
                      ),
                    ),
                ],
              ),
            ),

            Expanded(
              child:
              AnimatedContainer(
                duration:
                const Duration(
                  milliseconds:
                  150,
                ),

                padding:
                const EdgeInsets.fromLTRB(
                  12,
                  10,
                  9,
                  10,
                ),

                decoration:
                BoxDecoration(
                  color: selected
                      ? const Color(
                    0xFFF7FBFF,
                  )
                      : Colors.white,

                  borderRadius:
                  BorderRadius
                      .circular(
                    14,
                  ),

                  border:
                  Border.all(
                    color: selected
                        ? primaryBlue
                        : const Color(
                      0xFFE8EDF3,
                    ),

                    width: selected
                        ? 1.4
                        : 1,
                  ),
                ),

                child: Row(
                  children: [
                    Expanded(
                      child:
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,

                        children: [
                          Text(
                            stop['name']
                                ?.toString() ??
                                '',

                            maxLines:
                            1,

                            overflow:
                            TextOverflow
                                .ellipsis,

                            style:
                            const TextStyle(
                              color:
                              darkBlue,

                              fontSize:
                              13.5,

                              fontWeight:
                              FontWeight
                                  .w800,
                            ),
                          ),

                          const SizedBox(
                            height: 6,
                          ),

                          Row(
                            children: [
                              const Icon(
                                Icons
                                    .access_time_rounded,
                                color:
                                Color(
                                  0xFFA2ADC1,
                                ),
                                size:
                                14,
                              ),

                              const SizedBox(
                                width: 5,
                              ),

                              Flexible(
                                child:
                                Text(
                                  '$start – $end',

                                  style:
                                  const TextStyle(
                                    color:
                                    textGrey,
                                    fontSize:
                                    10,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(
                            height: 5,
                          ),

                          Row(
                            children: [
                              const Icon(
                                Icons
                                    .directions_car_rounded,
                                color:
                                Color(
                                  0xFFA2ADC1,
                                ),
                                size:
                                14,
                              ),

                              const SizedBox(
                                width: 5,
                              ),

                              Text(
                                _buildTravelText(
                                  stop,
                                ),

                                style:
                                const TextStyle(
                                  color:
                                  textGrey,
                                  fontSize:
                                  10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(
                      width: 8,
                    ),

                    _buildStorageImage(
                      stop[
                      'image_path'],
                    ),

                    const SizedBox(
                      width: 5,
                    ),

                    const Icon(
                      Icons
                          .chevron_right_rounded,
                      color:
                      Color(
                        0xFF838EA6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildTravelText(
      Map<String, dynamic> stop,
      ) {
    final int minutes =
    _toInt(
      stop[
      'travel_minutes'],
    );

    final double distance =
    _toDouble(
      stop[
      'distance_km'],
    );

    if (minutes <= 0 &&
        distance <= 0) {
      return 'Start';
    }

    return '$minutes min • ${distance.toStringAsFixed(1)} km';
  }

  // ============================================================
  // SUPABASE STORAGE IMAGE
  // ============================================================

  String? _getStorageImageUrl(
      dynamic rawPath,
      ) {
    String path =
        rawPath
            ?.toString()
            .trim() ??
            '';

    if (path.isEmpty) {
      return null;
    }

    if (path.startsWith(
      'http://',
    ) ||
        path.startsWith(
          'https://',
        )) {
      return path;
    }

    // Prevent:
    // place-images/place-images/penang/...
    if (path.startsWith(
      'place-images/',
    )) {
      path = path.substring(
        'place-images/'.length,
      );
    }

    return supabase.storage
        .from(
      'place-images',
    )
        .getPublicUrl(
      path,
    );
  }

  Widget _buildStorageImage(
      dynamic imagePath,
      ) {
    final String? imageUrl =
    _getStorageImageUrl(
      imagePath,
    );

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        10,
      ),

      child: SizedBox(
        width: 86,
        height: 64,

        child: imageUrl == null
            ? _imagePlaceholder()
            : Image.network(
          imageUrl,

          fit:
          BoxFit.cover,

          loadingBuilder: (
              context,
              child,
              progress,
              ) {
            if (progress ==
                null) {
              return child;
            }

            return Container(
              color:
              const Color(
                0xFFF1F4F8,
              ),
              alignment:
              Alignment
                  .center,
              child:
              const SizedBox(
                width: 18,
                height: 18,
                child:
                CircularProgressIndicator(
                  strokeWidth:
                  2,
                ),
              ),
            );
          },

          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            debugPrint(
              'IMAGE ERROR: $imageUrl',
            );

            return _imagePlaceholder();
          },
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color:
      const Color(
        0xFFF1F4F8,
      ),

      alignment:
      Alignment.center,

      child: const Icon(
        Icons
            .image_not_supported_outlined,

        color:
        Color(
          0xFF9EABBE,
        ),
      ),
    );
  }

  // ============================================================
  // COLORS
  // ============================================================

  Color _markerColor(
      int index,
      ) {
    const colors = [
      Color(
        0xFFFF5570,
      ),
      Color(
        0xFF9559EA,
      ),
      Color(
        0xFFFFA124,
      ),
      Color(
        0xFF39B94E,
      ),
      Color(
        0xFF238BF6,
      ),
    ];

    return colors[
    index %
        colors.length];
  }

  // ============================================================
  // ACTION BUTTON
  // ============================================================

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 47,

      child:
      OutlinedButton.icon(
        onPressed: onTap,

        icon: Icon(
          icon,
          size: 18,
        ),

        label: Text(
          label,
        ),

        style:
        OutlinedButton
            .styleFrom(
          foregroundColor:
          color,

          backgroundColor:
          color.withOpacity(
            .035,
          ),

          side:
          BorderSide(
            color:
            color.withOpacity(
              .22,
            ),
          ),

          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius
                .circular(
              14,
            ),
          ),

          textStyle:
          const TextStyle(
            fontSize: 10.5,
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // REMOVE
  // ============================================================

  void _removeSelected() {
    if (selectedStopIndex ==
        null) {
      _message(
        'Select a place first.',
      );

      return;
    }

    final stops =
        currentStops;

    stops.removeAt(
      selectedStopIndex!,
    );

    setState(() {
      currentDay!['stops'] =
          stops;

      selectedStopIndex =
      null;
    });

    _recalculateDay(
      stops,
    );
  }

  // ============================================================
  // REORDER
  // ============================================================

  Future<void> _reorder() async {
    final working =
    List<Map<String, dynamic>>.from(
      currentStops,
    );

    if (working.length <
        2) {
      _message(
        'At least two places are required.',
      );

      return;
    }

    final result =
    await showModalBottomSheet<
        List<Map<String, dynamic>>>(
      context: context,

      isScrollControlled:
      true,

      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top:
          Radius.circular(
            25,
          ),
        ),
      ),

      builder: (
          context,
          ) {
        return StatefulBuilder(
          builder: (
              context,
              setModalState,
              ) {
            return SafeArea(
              child: SizedBox(
                height:
                MediaQuery.of(
                  context,
                )
                    .size
                    .height *
                    .62,

                child: Column(
                  children: [
                    const SizedBox(
                      height: 15,
                    ),

                    Container(
                      width: 42,
                      height: 5,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD9DEE8,
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 15,
                    ),

                    const Text(
                      'Reorder Places',

                      style:
                      TextStyle(
                        color:
                        darkBlue,
                        fontSize:
                        18,
                        fontWeight:
                        FontWeight
                            .w900,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    Expanded(
                      child:
                      ReorderableListView
                          .builder(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal:
                          18,
                        ),

                        itemCount:
                        working
                            .length,

                        onReorder: (
                            oldIndex,
                            newIndex,
                            ) {
                          setModalState(
                                () {
                              if (newIndex >
                                  oldIndex) {
                                newIndex--;
                              }

                              final item =
                              working
                                  .removeAt(
                                oldIndex,
                              );

                              working.insert(
                                newIndex,
                                item,
                              );
                            },
                          );
                        },

                        itemBuilder: (
                            context,
                            index,
                            ) {
                          return Card(
                            key:
                            ValueKey(
                              '${working[index]['id']}-$index',
                            ),

                            child:
                            ListTile(
                              leading:
                              CircleAvatar(
                                backgroundColor:
                                _markerColor(
                                  index,
                                ).withOpacity(
                                  .14,
                                ),

                                child:
                                Text(
                                  '${index + 1}',
                                  style:
                                  TextStyle(
                                    color:
                                    _markerColor(
                                      index,
                                    ),
                                    fontWeight:
                                    FontWeight
                                        .w800,
                                  ),
                                ),
                              ),

                              title:
                              Text(
                                working[index]
                                [
                                'name']
                                    ?.toString() ??
                                    '',
                              ),

                              trailing:
                              const Icon(
                                Icons
                                    .drag_handle_rounded,
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    Padding(
                      padding:
                      const EdgeInsets
                          .all(
                        18,
                      ),

                      child:
                      SizedBox(
                        width:
                        double.infinity,
                        height:
                        50,

                        child:
                        ElevatedButton(
                          onPressed:
                              () {
                            Navigator.pop(
                              context,
                              working,
                            );
                          },

                          style:
                          ElevatedButton
                              .styleFrom(
                            backgroundColor:
                            primaryBlue,
                            foregroundColor:
                            Colors.white,
                          ),

                          child:
                          const Text(
                            'Save Order',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null) {
      return;
    }

    setState(() {
      currentDay!['stops'] =
          result;

      selectedStopIndex =
      null;
    });

    _recalculateDay(
      result,
    );
  }

  // ============================================================
  // REPLACE USING DATABASE
  // ============================================================

  Future<void> _replaceSelected() async {
    if (selectedStopIndex ==
        null) {
      _message(
        'Select a place first.',
      );

      return;
    }

    if (isReplacing) {
      return;
    }

    setState(() {
      isReplacing = true;
    });

    try {
      final response =
      await supabase
          .from('places')
          .select('''
                id,
                name,
                city,
                state,
                address,
                description,
                latitude,
                longitude,
                image_path,
                entry_fee,
                average_visit_minutes,
                rating,
                besttime_venue_id,
                is_active
              ''')
          .eq(
        'is_active',
        true,
      );

      final places =
      List<Map<String, dynamic>>.from(
        response,
      );

      final usedIds =
      <String>{};

      for (final day in days) {
        final stops =
        List<Map<String, dynamic>>.from(
          day['stops'] ?? [],
        );

        for (final stop
        in stops) {
          if (stop['id'] !=
              null) {
            usedIds.add(
              stop['id']
                  .toString(),
            );
          }
        }
      }

      final candidates =
      places.where(
            (place) {
          if (usedIds.contains(
            place['id'].toString(),
          )) {
            return false;
          }

          return _sameDestination(
            place,
          );
        },
      ).toList();

      if (candidates.isEmpty) {
        _message(
          'No alternative place found.',
        );

        return;
      }

      candidates.sort(
            (
            a,
            b,
            ) {
          return _replacementScore(
            b,
          ).compareTo(
            _replacementScore(
              a,
            ),
          );
        },
      );

      final replacement =
      _databasePlaceToStop(
        candidates.first,
      );

      final stops =
          currentStops;

      stops[
      selectedStopIndex!] =
          replacement;

      setState(() {
        currentDay!['stops'] =
            stops;
      });

      _recalculateDay(
        stops,
      );

      _message(
        'Place replaced.',
      );
    } catch (e) {
      _message(
        'Unable to replace place: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isReplacing = false;
        });
      }
    }
  }

  bool _sameDestination(
      Map<String, dynamic> place,
      ) {
    final String pCity =
        place['city']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    final String pState =
        place['state']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    if (city.isNotEmpty &&
        pCity ==
            city.toLowerCase()) {
      return true;
    }

    if (state.isNotEmpty &&
        pState ==
            state.toLowerCase()) {
      return true;
    }

    return false;
  }

  double _replacementScore(
      Map<String, dynamic> place,
      ) {
    double score =
        _toDouble(
          place['rating'],
        ) *
            10;

    final String text =
    '${place['name'] ?? ''} ${place['description'] ?? ''}'
        .toLowerCase();

    for (final interest
    in interests) {
      if (text.contains(
        interest.toLowerCase(),
      )) {
        score += 20;
      }
    }

    return score;
  }

  Map<String, dynamic>
  _databasePlaceToStop(
      Map<String, dynamic> place,
      ) {
    return {
      'id':
      place['id'],

      'name':
      place['name'],

      'city':
      place['city'],

      'state':
      place['state'],

      'address':
      place['address'],

      'description':
      place[
      'description'],

      'latitude':
      _toDouble(
        place['latitude'],
      ),

      'longitude':
      _toDouble(
        place['longitude'],
      ),

      'image_path':
      place['image_path'],

      'entry_fee':
      _toDouble(
        place['entry_fee'],
      ),

      'average_visit_minutes':
      _toInt(
        place[
        'average_visit_minutes'],
      ),

      'rating':
      _toDouble(
        place['rating'],
      ),

      'distance_km':
      0.0,

      'travel_minutes':
      0,

      'start_time':
      '',

      'end_time':
      '',
    };
  }

  // ============================================================
  // RECALCULATE DAY AFTER REORDER / REMOVE / REPLACE
  // ============================================================

  void _recalculateDay(
      List<Map<String, dynamic>> stops,
      ) {
    for (
    int index = 0;
    index < stops.length;
    index++
    ) {
      if (index == 0) {
        stops[index]
        ['distance_km'] =
        0.0;

        stops[index][
        'travel_minutes'] =
        0;

        continue;
      }

      final double distance =
      _distanceBetween(
        stops[index - 1],
        stops[index],
      );

      stops[index]
      ['distance_km'] =
          distance;

      stops[index][
      'travel_minutes'] =
          _estimateTravelMinutes(
            distance,
          );
    }

    int currentTime =
        9 * 60;

    for (final stop in stops) {
      currentTime +=
          _toInt(
            stop[
            'travel_minutes'],
          );

      final start =
          currentTime;

      int duration =
      _toInt(
        stop[
        'average_visit_minutes'],
      );

      if (duration <= 0) {
        duration = 60;
      }

      final end =
          start +
              duration;

      stop['start_time'] =
          _formatTime(
            start,
          );

      stop['end_time'] =
          _formatTime(
            end,
          );

      currentTime =
          end;
    }

    setState(() {
      currentDay!['stops'] =
          stops;
    });

    Future.delayed(
      const Duration(
        milliseconds: 120,
      ),
      _fitMap,
    );
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double _distanceBetween(
      Map<String, dynamic> a,
      Map<String, dynamic> b,
      ) {
    final double latA =
    _toDouble(
      a['latitude'],
    );

    final double lngA =
    _toDouble(
      a['longitude'],
    );

    final double latB =
    _toDouble(
      b['latitude'],
    );

    final double lngB =
    _toDouble(
      b['longitude'],
    );

    if (latA == 0 ||
        lngA == 0 ||
        latB == 0 ||
        lngB == 0) {
      return 0;
    }

    const Distance calculator =
    Distance();

    return calculator.as(
      LengthUnit.Kilometer,
      LatLng(
        latA,
        lngA,
      ),
      LatLng(
        latB,
        lngB,
      ),
    );
  }

  int _estimateTravelMinutes(
      double distanceKm,
      ) {
    if (distanceKm <= 0) {
      return 0;
    }

    const averageSpeed =
    30.0;

    final int minutes =
    ((distanceKm /
        averageSpeed) *
        60)
        .round();

    return minutes < 5
        ? 5
        : minutes;
  }

  String _formatTime(
      int totalMinutes,
      ) {
    final hour24 =
        (totalMinutes ~/ 60) %
            24;

    final minute =
        totalMinutes % 60;

    final period =
    hour24 >= 12
        ? 'PM'
        : 'AM';

    int hour =
        hour24 % 12;

    if (hour == 0) {
      hour = 12;
    }

    return '$hour:${minute.toString().padLeft(2, '0')} $period';
  }

  // ============================================================
  // TOTAL CARD
  // ============================================================

  Widget _buildTotalCard() {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF4FAFF,
        ),

        borderRadius:
        BorderRadius.circular(
          18,
        ),

        border: Border.all(
          color:
          const Color(
            0xFFD9ECFF,
          ),
        ),
      ),

      child: Row(
        children: [
          Expanded(
            child: _totalSection(
              icon: Icons
                  .account_balance_wallet_rounded,
              color:
              const Color(
                0xFF38B847,
              ),
              title:
              'Est. Total Cost',
              value:
              'RM${totalCost.toStringAsFixed(0)}',
            ),
          ),

          Container(
            width: 1,
            height: 56,
            color:
            const Color(
              0xFFDCE3EC,
            ),
          ),

          const SizedBox(
            width: 17,
          ),

          Expanded(
            child: _totalSection(
              icon:
              Icons.schedule_rounded,
              color:
              primaryBlue,
              title:
              'Est. Total Time',
              value:
              formattedTotalTime,
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalSection({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration:
          BoxDecoration(
            color:
            color.withOpacity(
              .10,
            ),
            shape:
            BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: color,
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
                title,
                style:
                const TextStyle(
                  color:
                  textGrey,
                  fontSize:
                  10,
                ),
              ),

              const SizedBox(
                height: 3,
              ),

              Text(
                value,
                style:
                const TextStyle(
                  color:
                  darkBlue,
                  fontSize:
                  17,
                  fontWeight:
                  FontWeight
                      .w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BOTTOM BAR
  // ============================================================

  Widget _buildBottomBar() {
    return Container(
      color: Colors.white,

      padding:
      const EdgeInsets.fromLTRB(
        17,
        8,
        17,
        13,
      ),

      child: SafeArea(
        top: false,

        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 55,

                child:
                OutlinedButton.icon(
                  onPressed:
                  _showBudget,

                  icon: const Icon(
                    Icons
                        .calculate_outlined,
                  ),

                  label: const Text(
                    'View Budget Plan',
                  ),

                  style:
                  OutlinedButton
                      .styleFrom(
                    foregroundColor:
                    primaryBlue,

                    side:
                    const BorderSide(
                      color:
                      primaryBlue,
                      width:
                      1.5,
                    ),

                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        28,
                      ),
                    ),

                    textStyle:
                    const TextStyle(
                      fontSize:
                      12,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(
              width: 12,
            ),

            Expanded(
              child: SizedBox(
                height: 55,

                child:
                ElevatedButton.icon(
                  onPressed:
                  isConfirming
                      ? null
                      : _confirmTrip,

                  icon: const Icon(
                    Icons
                        .auto_awesome_rounded,
                  ),

                  label:
                  isConfirming
                      ? const SizedBox(
                    width:
                    20,
                    height:
                    20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Text(
                    'Confirm Trip',
                  ),

                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    primaryBlue,

                    foregroundColor:
                    Colors.white,

                    elevation: 4,

                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        28,
                      ),
                    ),

                    textStyle:
                    const TextStyle(
                      fontSize:
                      12,
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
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
  // BUDGET MODAL
  // ============================================================

  void _showBudget() {
    showModalBottomSheet(
      context: context,

      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top:
          Radius.circular(
            24,
          ),
        ),
      ),

      builder: (
          context,
          ) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.all(
              22,
            ),

            child: Column(
              mainAxisSize:
              MainAxisSize.min,

              children: [
                const Text(
                  'Budget Plan',

                  style:
                  TextStyle(
                    color:
                    darkBlue,
                    fontSize:
                    19,
                    fontWeight:
                    FontWeight
                        .w900,
                  ),
                ),

                const SizedBox(
                  height: 22,
                ),

                _budgetRow(
                  'Attraction fees',
                  'RM${totalCost.toStringAsFixed(2)}',
                ),

                const SizedBox(
                  height: 12,
                ),

                _budgetRow(
                  'Minimum budget',
                  'RM${budgetMin.toStringAsFixed(0)}',
                ),

                const SizedBox(
                  height: 12,
                ),

                _budgetRow(
                  'Maximum budget',
                  'RM${budgetMax.toStringAsFixed(0)}',
                ),

                const SizedBox(
                  height: 12,
                ),

                _budgetRow(
                  'Remaining',
                  'RM${(budgetMax - totalCost).clamp(0, double.infinity).toStringAsFixed(2)}',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _budgetRow(
      String title,
      String value,
      ) {
    return Row(
      mainAxisAlignment:
      MainAxisAlignment
          .spaceBetween,

      children: [
        Text(
          title,
          style:
          const TextStyle(
            color:
            textGrey,
          ),
        ),

        Text(
          value,
          style:
          const TextStyle(
            color:
            darkBlue,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CONFIRM TRIP
  // ============================================================

  Future<void> _confirmTrip() async {
    if (days.isEmpty) {
      _message(
        'Your itinerary is empty.',
      );
      return;
    }

    final user =
        supabase.auth.currentUser;

    if (user == null) {
      _message(
        'Please login first.',
      );
      return;
    }

    setState(() {
      isConfirming = true;
    });

    try {
      final String destinationName =
      city.isNotEmpty
          ? city
          : state.isNotEmpty
          ? state
          : destination;

      final insertedTrip =
      await supabase
          .from('trips')
          .insert({
        'user_id':
        user.id,

        'trip_name':
        '$destinationName Trip',

        'destination_city':
        city.isNotEmpty
            ? city
            : destinationName,

        'destination_state':
        state.isNotEmpty
            ? state
            : null,

        'budget_min':
        budgetMin,

        'budget_max':
        budgetMax,

        'duration_days':
        durationDays,

        'travel_style':
        travelStyle,

        'status':
        'confirmed',

        'estimated_total_cost':
        totalCost,

        'actual_total_cost':
        null,

        'total_distance_km':
        totalDistance,

        'total_travel_minutes':
        totalTravelMinutes,
      })
          .select()
          .single();

      debugPrint(
        'TRIP SAVED = $insertedTrip',
      );

      if (!mounted) {
        return;
      }

      _message(
        'Trip confirmed successfully!',
      );

      // NEXT PAGE:
      //
      // Navigator.pushReplacement(
      //   context,
      //   MaterialPageRoute(
      //     builder: (_) => TripConfirmedPage(
      //       tripId: insertedTrip['id'],
      //     ),
      //   ),
      // );
    } catch (e) {
      _message(
        'Unable to confirm trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isConfirming = false;
        });
      }
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  int _toInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  void _message(
      String message,
      ) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content:
        Text(message),
      ),
    );
  }
}