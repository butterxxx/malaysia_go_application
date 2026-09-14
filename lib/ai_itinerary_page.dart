import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'budget_plan_page.dart';
import 'trip_confirmed_page.dart';
import 'models/itinerary_validation_result.dart';
import 'models/transport_recommendation_model.dart';
import 'models/unified_place.dart';
import 'services/ai_transport_bridge_service.dart';
import 'services/itinerary_edit_service.dart';
import 'services/place_repository.dart';
import 'services/route_optimizer_service.dart';
import 'services/trip_service.dart';

enum AIItineraryPageMode {
  create,
  editExisting,
}

class AIItineraryPage extends StatefulWidget {
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  /// create = brand-new trip, bottom action is Confirm Trip.
  /// editExisting = saved Supabase trip, bottom action is Save Changes.
  final AIItineraryPageMode mode;

  /// Required when [mode] is [AIItineraryPageMode.editExisting].
  final String? tripId;

  const AIItineraryPage({
    super.key,
    required this.preferences,
    required this.itinerary,
    this.mode = AIItineraryPageMode.create,
    this.tripId,
  });

  @override
  State<AIItineraryPage> createState() =>
      _AIItineraryPageState();
}

class _AIItineraryPageState
    extends State<AIItineraryPage> {
  final PlaceRepository placeRepository = PlaceRepository();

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

  final RouteOptimizerService routeOptimizerService =
  RouteOptimizerService();

  final ItineraryEditService itineraryEditService =
  ItineraryEditService();

  final AITransportBridgeService aiTransportBridgeService =
  AITransportBridgeService();

  final TripService tripService =
  TripService();

  final MapController mapController =
  MapController();

  late List<Map<String, dynamic>> days;

  int selectedDayIndex = 0;
  int? selectedStopIndex;

  bool isConfirming = false;
  bool isReplacing = false;
  bool isAdding = false;
  bool isMoving = false;
  bool isOptimizing = false;
  bool isRecalculating = false;

  /// True only while an already-confirmed itinerary is rebuilding
  /// its route-leg data after loading from Supabase.
  bool isHydratingSavedTrip = false;

  final List<List<Map<String, dynamic>>> _history = [];
  static const int _historyLimit = 20;

  // Repeated Optimize presses can cycle through alternative
  // feasible routes instead of returning the exact same order.
  int optimizeAlternativeIndex = 0;

  RouteOptimizationMode lastOptimizationMode =
      RouteOptimizationMode.balanced;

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

    // Performance note:
    // Do NOT call TransportRecommendationService for every leg here.
    // That service searches GTFS direct + transfer bus combinations,
    // ferry routes and walking routes. Calling it on page entry causes
    // UI jank and floods the debug terminal.
    //
    // The itinerary renders immediately from planner leg data.
    // Full public-transport recommendations are still fetched only when
    // the user explicitly opens View / Change Transportation.
    //
    // Saved Supabase itinerary_items do not currently store the route-leg
    // fields used by this page (distance_km, travel_minutes, route_geometry).
    // When editing an existing trip, rebuild those ordered road legs once so
    // every stop after the first one is not shown as "Start here".
    if (isEditingExisting) {
      WidgetsBinding.instance.addPostFrameCallback(
            (_) => _hydrateExistingRouteData(),
      );
    }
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

  String get transportPreference =>
      widget.preferences['transport_preference']
          ?.toString() ??
          'Smart / Recommended';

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

  List<Map<String, dynamic>> _stopsForDay(
      int dayIndex,
      ) {
    if (dayIndex < 0 ||
        dayIndex >= days.length) {
      return [];
    }

    return List<Map<String, dynamic>>.from(
      days[dayIndex]['stops'] ?? [],
    ).map(
          (stop) => Map<String, dynamic>.from(stop),
    ).toList();
  }

  bool _isValidDayIndex(
      int dayIndex,
      ) {
    return dayIndex >= 0 &&
        dayIndex < days.length;
  }

  bool get isEditingExisting =>
      widget.mode == AIItineraryPageMode.editExisting;

  String get existingTripId =>
      widget.tripId?.trim() ?? '';

  // ============================================================
  // TOTALS
  // ============================================================

  double get totalAttractionCost {
    double value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        value += _toDouble(stop['entry_fee']);
      }
    }

    return value;
  }

  double get totalTransportCost {
    double value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        final dynamic raw = stop['estimated_transport_cost'];
        if (raw != null) {
          value += _toDouble(raw);
        }
      }
    }

    return value;
  }

  double get totalCost => totalAttractionCost + totalTransportCost;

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

      body: Stack(
        children: [
          SafeArea(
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
                        ],
                      ],
                    ),
                  ),
                ),

                _buildBottomBar(),
              ],
            ),
          ),

          if (isHydratingSavedTrip)
            Positioned.fill(
              child: Container(
                color: Colors.white.withOpacity(.88),
                alignment: Alignment.center,
                child: Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 34,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(
                      20,
                    ),
                    border: Border.all(
                      color: lightBorder,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(
                          .08,
                        ),
                        blurRadius: 18,
                        offset: const Offset(
                          0,
                          7,
                        ),
                      ),
                    ],
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: primaryBlue,
                        ),
                      ),
                      SizedBox(
                        height: 13,
                      ),
                      Text(
                        'Loading saved itinerary...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: darkBlue,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(
                        height: 5,
                      ),
                      Text(
                        'Restoring routes and trip details',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textGrey,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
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
                Text(
                  isEditingExisting
                      ? 'Edit Itinerary'
                      : 'Your AI Itinerary',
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
                  child: Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      const Text('✨'),
                      const SizedBox(
                        width: 5,
                      ),
                      Text(
                        isEditingExisting
                            ? 'Saved Trip'
                            : 'Step 2 of 2',
                        style:
                        const TextStyle(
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
                  'Day ${selectedDayIndex + 1} • '
                      '${(day['custom_title']?.toString().trim().isNotEmpty ?? false) ? day['custom_title'] : (day['generated_title'] ?? day['title'] ?? '')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: darkBlue,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _renameDayTitle(selectedDayIndex),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 17,
                    color: primaryBlue,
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
            height: 10,
          ),

          _buildCompactMapActions(),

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

        ],
      ),
    );
  }


  // ============================================================
  // COMPACT MAP ACTIONS
  //
  // Main functions stay visible directly under the map.
  // Secondary functions are grouped inside More.
  // ============================================================

  Widget _buildCompactMapActions() {
    final bool hasSelection =
        selectedStopIndex != null &&
            selectedStopIndex! >= 0 &&
            selectedStopIndex! < currentStops.length;

    final bool busy =
        isReplacing ||
            isAdding ||
            isMoving ||
            isOptimizing ||
            isRecalculating;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 3,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFCFE),
        borderRadius: BorderRadius.circular(
          15,
        ),
        border: Border.all(
          color: const Color(0xFFE9EDF3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _compactMapAction(
              icon: Icons.add_location_alt_rounded,
              label: 'Add',
              color: const Color(0xFF16A570),
              enabled: !busy,
              onTap: _addPlace,
            ),
          ),
          Expanded(
            child: _compactMapAction(
              icon: Icons.refresh_rounded,
              label: 'Replace',
              color: primaryBlue,
              enabled: hasSelection && !busy,
              onTap: _replaceSelected,
            ),
          ),
          Expanded(
            child: _compactMapAction(
              icon: Icons.delete_outline_rounded,
              label: 'Remove',
              color: const Color(0xFFFF5A70),
              enabled: hasSelection && !busy,
              onTap: _removeSelected,
            ),
          ),
          Expanded(
            child: _compactMapAction(
              icon: Icons.auto_awesome_rounded,
              label: 'Optimize',
              color: const Color(0xFF16A570),
              enabled: currentStops.length >= 2 && !busy,
              onTap: _showOptimizeSheet,
            ),
          ),
          Expanded(
            child: _compactMapAction(
              icon: Icons.undo_rounded,
              label: 'Undo',
              color: const Color(0xFF7B879D),
              enabled: _history.isNotEmpty && !busy,
              onTap: _undoLastEdit,
            ),
          ),
          Expanded(
            child: _compactMapAction(
              icon: Icons.more_horiz_rounded,
              label: 'More',
              color: const Color(0xFF6F7B92),
              enabled: !busy,
              onTap: _showMoreActions,
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactMapAction({
    required IconData icon,
    required String label,
    required Color color,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final Color displayColor =
    enabled
        ? color
        : const Color(0xFFB8C0CF);

    return InkWell(
      borderRadius: BorderRadius.circular(
        11,
      ),
      onTap: enabled
          ? onTap
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 1,
          vertical: 8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 19,
              color: displayColor,
            ),
            const SizedBox(
              height: 4,
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: displayColor,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMoreActions() async {
    final bool hasSelection =
        selectedStopIndex != null &&
            selectedStopIndex! >= 0 &&
            selectedStopIndex! < currentStops.length;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(
            24,
          ),
        ),
      ),
      builder: (
          context,
          ) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              18,
              14,
              18,
              20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DEE8),
                    borderRadius: BorderRadius.circular(
                      10,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'More Actions',
                    style: TextStyle(
                      color: darkBlue,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                _moreActionTile(
                  icon: Icons.drive_file_move_rounded,
                  title: 'Move to another day',
                  subtitle: hasSelection
                      ? 'Move the selected place to another day.'
                      : 'Select a place first.',
                  enabled: hasSelection && days.length > 1,
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    await _moveSelected();
                  },
                ),

                _moreActionTile(
                  icon: Icons.swap_vert_rounded,
                  title: 'Reorder places',
                  subtitle:
                  'Manually arrange places for this day.',
                  enabled: currentStops.length >= 2,
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    await _reorder();
                  },
                ),

                _moreActionTile(
                  icon: Icons.directions_bus_rounded,
                  title: 'Transport',
                  subtitle: hasSelection
                      ? 'Change transport for the selected stop.'
                      : 'Select a place first.',
                  enabled: hasSelection,
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    await _changeTransport();
                  },
                ),

                _moreActionTile(
                  icon: Icons.map_rounded,
                  title: 'Change Area',
                  subtitle:
                  'Change the preferred area for this day.',
                  enabled: true,
                  onTap: () async {
                    Navigator.pop(
                      context,
                    );

                    await _changeDayArea();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _moreActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 2,
      ),
      enabled: enabled,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F7FC),
          borderRadius: BorderRadius.circular(
            12,
          ),
        ),
        child: Icon(
          icon,
          color: enabled
              ? primaryBlue
              : const Color(0xFFB8C0CF),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: enabled
              ? darkBlue
              : const Color(0xFFB8C0CF),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: textGrey,
          fontSize: 9.5,
          height: 1.25,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: enabled
            ? const Color(0xFF8792A8)
            : const Color(0xFFCCD2DD),
      ),
      onTap: enabled
          ? onTap
          : null,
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

            if (_roadPolylines().isNotEmpty)
              PolylineLayer(
                polylines:
                _roadPolylines(),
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

  List<Polyline> _roadPolylines() {
    final stops =
        currentStops;

    final List<Polyline> polylines =
    [];

    // route_geometry belongs to the INCOMING leg of each stop.
    // Stop 0 is the starting point, so its incoming geometry is ignored.
    for (int index = 1;
    index < stops.length;
    index++) {
      final points =
      _decodeRouteGeometry(
        stops[index]
        ['route_geometry'],
      );

      if (points.length <
          2) {
        continue;
      }

      polylines.add(
        Polyline(
          points: points,
          strokeWidth: 4,
          color: primaryBlue,
        ),
      );
    }

    return polylines;
  }

  List<LatLng> _decodeRouteGeometry(
      dynamic geometry,
      ) {
    if (geometry == null) {
      return [];
    }

    dynamic raw = geometry;

    // Supabase or local state may sometimes hold JSON as a string.
    if (raw is String) {
      final value =
      raw.trim();

      if (value.isEmpty) {
        return [];
      }

      try {
        raw =
            jsonDecode(
              value,
            );
      } catch (_) {
        return [];
      }
    }

    if (raw is! Map) {
      return [];
    }

    final map =
    Map<String, dynamic>.from(
      raw,
    );

    final String type =
        map['type']
            ?.toString() ??
            '';

    final dynamic coordinates =
    map['coordinates'];

    final List<LatLng> result =
    [];

    if (type ==
        'LineString' &&
        coordinates is List) {
      for (final coordinate
      in coordinates) {
        final point =
        _geoJsonCoordinateToLatLng(
          coordinate,
        );

        if (point != null) {
          result.add(point);
        }
      }

      return result;
    }

    if (type ==
        'MultiLineString' &&
        coordinates is List) {
      for (final line
      in coordinates) {
        if (line is! List) {
          continue;
        }

        for (final coordinate
        in line) {
          final point =
          _geoJsonCoordinateToLatLng(
            coordinate,
          );

          if (point != null) {
            if (result.isNotEmpty &&
                result.last.latitude ==
                    point.latitude &&
                result.last.longitude ==
                    point.longitude) {
              continue;
            }

            result.add(point);
          }
        }
      }

      return result;
    }

    // Defensive fallback if a provider wraps coordinates more deeply.
    _collectGeoJsonCoordinates(
      coordinates,
      result,
    );

    return result;
  }

  LatLng? _geoJsonCoordinateToLatLng(
      dynamic raw,
      ) {
    if (raw is! List ||
        raw.length < 2) {
      return null;
    }

    final double longitude =
    _toDouble(
      raw[0],
    );

    final double latitude =
    _toDouble(
      raw[1],
    );

    if (!_validCoordinate(
      latitude,
      longitude,
    )) {
      return null;
    }

    // GeoJSON is [longitude, latitude].
    return LatLng(
      latitude,
      longitude,
    );
  }

  void _collectGeoJsonCoordinates(
      dynamic raw,
      List<LatLng> output,
      ) {
    if (raw is! List) {
      return;
    }

    final point =
    _geoJsonCoordinateToLatLng(
      raw,
    );

    if (point != null) {
      if (output.isEmpty ||
          output.last.latitude !=
              point.latitude ||
          output.last.longitude !=
              point.longitude) {
        output.add(point);
      }

      return;
    }

    for (final child
    in raw) {
      _collectGeoJsonCoordinates(
        child,
        output,
      );
    }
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
      onTap: () async {
        setState(() {
          selectedStopIndex = index;
        });

        await _showPlaceDetailSheet(
          stop: stop,
          stopIndex: index,
        );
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

                              Expanded(
                                child:
                                Text(
                                  '$start – $end',
                                  maxLines: 1,
                                  overflow:
                                  TextOverflow.ellipsis,
                                  softWrap: false,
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
                              Icon(
                                _transportIconForStop(
                                  stop,
                                  index,
                                ),
                                color:
                                const Color(
                                  0xFFA2ADC1,
                                ),
                                size:
                                14,
                              ),

                              const SizedBox(
                                width: 5,
                              ),

                              Expanded(
                                child: Text(
                                  _buildTravelText(
                                    stop,
                                  ),
                                  maxLines: 1,
                                  overflow:
                                  TextOverflow.ellipsis,
                                  softWrap: false,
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
                        ],
                      ),
                    ),

                    const SizedBox(
                      width: 8,
                    ),

                    _buildPickerPlaceImage(
                      stop,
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
      return 'Start here';
    }

    final String mode =
        stop['transport_mode']?.toString().trim() ?? '';

    final dynamic rawCost = stop['estimated_transport_cost'];
    final String costText = rawCost == null
        ? ''
        : ' • Est. RM${_toDouble(rawCost).toStringAsFixed(2)}';

    final String modeText = mode.isEmpty || mode == 'start'
        ? ''
        : '${_transportModeLabel(mode)} • ';

    return '$modeText$minutes min • ${distance.toStringAsFixed(1)} km$costText';
  }

  String _transportModeLabel(String mode) {
    switch (mode.trim().toLowerCase()) {
      case 'walk':
      case 'walking':
        return 'Walk';
      case 'public_transport':
      case 'transit':
      case 'bus':
        return 'Public Transport';
      case 'drive':
      case 'driving':
        return 'Drive';
      case 'ferry':
        return 'Ferry';
      case 'bicycle':
      case 'cycling':
        return 'Cycle';
      default:
        return mode;
    }
  }


  IconData _transportIconForStop(
      Map<String, dynamic> stop,
      int index,
      ) {
    if (index == 0) {
      return Icons.place_rounded;
    }

    return _transportIcon(
      stop['transport_mode']?.toString() ?? '',
      stop['transport_route_summary']?.toString() ?? '',
    );
  }

  IconData _transportIcon(
      String mode,
      String routeSummary,
      ) {
    final String value =
        '${mode.toLowerCase()} ${routeSummary.toLowerCase()}';

    if (value.contains('ferry')) {
      return Icons.directions_boat_filled_rounded;
    }

    if (value.contains('walk')) {
      return Icons.directions_walk_rounded;
    }

    if (value.contains('cycle') ||
        value.contains('bicycle')) {
      return Icons.directions_bike_rounded;
    }

    if (value.contains('bus') ||
        value.contains('public_transport') ||
        value.contains('transit')) {
      return Icons.directions_bus_rounded;
    }

    if (value.contains('drive') ||
        value.contains('driving') ||
        value.contains('car')) {
      return Icons.directions_car_rounded;
    }

    return Icons.route_rounded;
  }


  Future<Map<String, dynamic>> _loadPlaceDetail(
      Map<String, dynamic> stop,
      ) async {
    final Map<String, dynamic> detail =
    Map<String, dynamic>.from(stop);

    final String id = stop['id']?.toString().trim() ?? '';
    final String sourceType =
        stop['source_type']?.toString().trim().toLowerCase() ?? '';

    if (id.isEmpty || sourceType == 'geoapify') {
      return detail;
    }

    try {
      final dynamic row = await supabase
          .from('places')
          .select('''
            id,
            name,
            address,
            address_line1,
            address_line2,
            street,
            postcode,
            city,
            state,
            country,
            latitude,
            longitude,
            area_name,
            planning_zone,
            area_group,
            place_type,
            rating,
            entry_fee,
            average_visit_minutes,
            price_tier,
            halal_status,
            signature_dish,
            dietary_tags,
            is_food_destination,
            food_role,
            local_specialty,
            opening_hours_raw,
            website,
            phone,
            image_path,
            image_url,
            image_source,
            image_attribution,
            source_url
          ''')
          .eq('id', id)
          .maybeSingle();

      if (row != null) {
        detail.addAll(
          Map<String, dynamic>.from(row),
        );
      }
    } catch (e) {
      debugPrint('PLACE DETAIL LOAD ERROR = $e');
    }

    try {
      final dynamic hours = await supabase
          .from('place_opening_hours')
          .select(
        'day_of_week, open_time, close_time, closes_next_day, is_closed',
      )
          .eq('place_id', id)
          .order('day_of_week');

      detail['opening_hours'] =
      List<Map<String, dynamic>>.from(hours ?? const []);
    } catch (e) {
      debugPrint('OPENING HOURS DETAIL LOAD ERROR = $e');
    }

    return detail;
  }

  Future<void> _openPlaceInGoogleMaps(
      Map<String, dynamic> place,
      ) async {
    final double lat = _toDouble(place['latitude']);
    final double lng = _toDouble(place['longitude']);

    final String name =
        place['name']?.toString().trim() ?? '';
    final String address =
        place['address']?.toString().trim() ?? '';

    final String query = lat != 0 && lng != 0
        ? '$lat,$lng'
        : [name, address]
        .where((value) => value.isNotEmpty)
        .join(', ');

    if (query.isEmpty) {
      _message('Map location is unavailable for this place.');
      return;
    }

    final Uri uri = Uri.https(
      'www.google.com',
      '/maps/search/',
      {
        'api': '1',
        'query': query,
      },
    );

    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      _message('Could not open Google Maps.');
    }
  }

  Future<void> _navigateToPlace(
      Map<String, dynamic> place,
      ) async {
    final double lat = _toDouble(place['latitude']);
    final double lng = _toDouble(place['longitude']);

    final String name =
        place['name']?.toString().trim() ?? '';
    final String address =
        place['address']?.toString().trim() ?? '';

    final String destination = lat != 0 && lng != 0
        ? '$lat,$lng'
        : [name, address]
        .where((value) => value.isNotEmpty)
        .join(', ');

    if (destination.isEmpty) {
      _message('Navigation location is unavailable for this place.');
      return;
    }

    // No origin is supplied, so Google Maps uses the user's current location
    // when navigation starts.
    final Uri uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'destination': destination,
        'trip_status': 'preparing',
        'travelmode': 'driving',
      },
    );

    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      _message('Could not start navigation.');
    }
  }

  Widget _placeDetailImage(
      Map<String, dynamic> detail,
      ) {
    final String imageUrl =
        detail['image_url']?.toString().trim() ?? '';

    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 92,
          height: 72,
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                _buildStorageImage(detail['image_path']),
          ),
        ),
      );
    }

    return _buildStorageImage(detail['image_path']);
  }

  Future<void> _showPlaceDetailSheet({
    required Map<String, dynamic> stop,
    required int stopIndex,
  }) async {
    final Map<String, dynamic> detail =
    await _loadPlaceDetail(stop);

    if (!mounted) return;

    final String description =
        detail['description']?.toString().trim() ?? '';
    final String address =
        detail['address']?.toString().trim() ?? '';
    final String area =
    _displayArea(detail);
    final String placeType =
        detail['place_type']?.toString().trim() ?? '';
    final String halal =
        detail['halal_status']?.toString().trim() ?? '';
    final String signatureDish =
        detail['signature_dish']?.toString().trim() ??
            detail['local_specialty']?.toString().trim() ??
            '';

    final dynamic rawEntryFee = detail['entry_fee'];
    final String entryFee = rawEntryFee == null
        ? 'Not provided'
        : 'RM${_toDouble(rawEntryFee).toStringAsFixed(2)}';

    final List<Map<String, dynamic>> hours =
    List<Map<String, dynamic>>.from(
      detail['opening_hours'] ?? const [],
    );

    final String openingHoursRaw =
        detail['opening_hours_raw']?.toString().trim() ?? '';

    final String website =
        detail['website']?.toString().trim() ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: .70,
          minChildSize: .45,
          maxChildSize: .92,
          builder: (context, scrollController) {
            return SafeArea(
              top: false,
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDE3ED),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail['name']?.toString() ?? '',
                              style: const TextStyle(
                                color: darkBlue,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (area.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                area,
                                style: const TextStyle(
                                  color: primaryBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _placeDetailImage(detail),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (description.isNotEmpty)
                    Text(
                      description,
                      style: const TextStyle(
                        color: Color(0xFF4B5874),
                        height: 1.45,
                        fontSize: 12,
                      ),
                    )
                  else
                    Text(
                      _fallbackPlaceDescription(
                        detail,
                      ),
                      style: const TextStyle(
                        color: Color(0xFF4B5874),
                        height: 1.45,
                        fontSize: 12,
                      ),
                    ),

                  const SizedBox(height: 16),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (placeType.isNotEmpty)
                        _detailChip(
                          Icons.category_rounded,
                          _prettyValue(placeType),
                        ),
                      _detailChip(
                        Icons.payments_outlined,
                        'Entry $entryFee',
                      ),
                      if (halal.isNotEmpty)
                        _detailChip(
                          Icons.verified_outlined,
                          'Halal: ${_prettyValue(halal)}',
                        ),
                      if (signatureDish.isNotEmpty)
                        _detailChip(
                          Icons.restaurant_rounded,
                          signatureDish,
                        ),
                    ],
                  ),

                  if (address.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _detailSectionTitle(
                      Icons.location_on_outlined,
                      'Location',
                    ),
                    const SizedBox(height: 7),
                    Text(
                      address,
                      style: const TextStyle(
                        color: textGrey,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _openPlaceInGoogleMaps(detail),
                          icon: const Icon(
                            Icons.map_outlined,
                            size: 17,
                          ),
                          label: const Text('Google Maps'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryBlue,
                            side: const BorderSide(
                              color: primaryBlue,
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              _navigateToPlace(detail),
                          icon: const Icon(
                            Icons.navigation_rounded,
                            size: 17,
                          ),
                          label: const Text('Navigate'),
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (hours.isNotEmpty || openingHoursRaw.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _detailSectionTitle(
                      Icons.schedule_rounded,
                      'Opening hours',
                    ),
                    const SizedBox(height: 7),
                    if (hours.isNotEmpty)
                      ...hours.take(7).map(
                            (row) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            _openingHourText(row),
                            style: const TextStyle(
                              color: textGrey,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      )
                    else
                      Text(
                        openingHoursRaw,
                        style: const TextStyle(
                          color: textGrey,
                          fontSize: 10.5,
                          height: 1.4,
                        ),
                      ),
                  ],

                  if (website.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _detailSectionTitle(
                      Icons.language_rounded,
                      'Website',
                    ),
                    const SizedBox(height: 7),
                    Text(
                      website,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: primaryBlue,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  _detailSectionTitle(
                    Icons.route_rounded,
                    stopIndex == 0
                        ? 'Getting started'
                        : 'Transportation to this stop',
                  ),
                  const SizedBox(height: 8),

                  if (stopIndex == 0)
                    const Text(
                      'This is the recommended first stop for the day.',
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 11,
                      ),
                    )
                  else
                    _incomingTransportDetailCard(
                      stop,
                      stopIndex,
                    ),

                  if (stopIndex > 0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          if (!mounted) return;
                          selectedStopIndex = stopIndex;
                          await _changeTransport();
                        },
                        icon: const Icon(
                          Icons.directions_transit_rounded,
                          size: 17,
                        ),
                        label: const Text(
                          'View / Change Transportation',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryBlue,
                          side: const BorderSide(
                            color: primaryBlue,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _incomingTransportDetailCard(
      Map<String, dynamic> stop,
      int stopIndex,
      ) {
    final String mode =
        stop['transport_mode']?.toString() ?? '';
    final String summary =
        stop['transport_route_summary']?.toString().trim() ?? '';
    final int minutes = _toInt(stop['travel_minutes']);
    final double distance = _toDouble(stop['distance_km']);
    final dynamic rawCost = stop['estimated_transport_cost'];

    final String costText = rawCost == null
        ? 'Fare unavailable'
        : 'Estimated fare RM${_toDouble(rawCost).toStringAsFixed(2)}';

    final String fromName = stopIndex > 0 &&
        stopIndex - 1 < currentStops.length
        ? currentStops[stopIndex - 1]['name']?.toString() ?? ''
        : '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: lightBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: primaryBlue.withOpacity(.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _transportIcon(
                mode,
                summary,
              ),
              color: primaryBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fromName.isEmpty
                      ? _transportModeLabel(mode)
                      : '$fromName → ${stop['name'] ?? ''}',
                  style: const TextStyle(
                    color: darkBlue,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_transportModeLabel(mode)} • '
                      '$minutes min • '
                      '${distance.toStringAsFixed(1)} km',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  costText,
                  style: const TextStyle(
                    color: primaryBlue,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (summary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    summary,
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 10,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailChip(
      IconData icon,
      String text,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: lightBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: primaryBlue,
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 180,
            ),
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: darkBlue,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailSectionTitle(
      IconData icon,
      String text,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          color: primaryBlue,
          size: 17,
        ),
        const SizedBox(width: 7),
        Text(
          text,
          style: const TextStyle(
            color: darkBlue,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  String _fallbackPlaceDescription(
      Map<String, dynamic> detail,
      ) {
    final String type =
    _prettyValue(detail['place_type']?.toString() ?? 'place');
    final String area =
    _displayArea(detail);

    if (area.isNotEmpty) {
      return 'A recommended $type in $area. '
          'This stop was selected based on your trip preferences, '
          'route feasibility and nearby itinerary flow.';
    }

    return 'A recommended $type selected for your itinerary.';
  }

  String _prettyValue(
      String value,
      ) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
      '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
    )
        .join(' ');
  }

  String _openingHourText(
      Map<String, dynamic> row,
      ) {
    const List<String> weekdays = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    final int weekday = _toInt(row['day_of_week']);
    final String day = weekday >= 1 && weekday <= 7
        ? weekdays[weekday - 1]
        : 'Day $weekday';

    if (row['is_closed'] == true) {
      return '$day • Closed';
    }

    final String open =
        row['open_time']?.toString().trim() ?? '';
    final String close =
        row['close_time']?.toString().trim() ?? '';

    if (open.isEmpty && close.isEmpty) {
      return '$day • Hours unavailable';
    }

    return '$day • $open – $close'
        '${row['closes_next_day'] == true ? ' (+1 day)' : ''}';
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
        onPressed:
        (isRecalculating ||
            isOptimizing ||
            isReplacing ||
            isAdding ||
            isMoving)
            ? null
            : onTap,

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
  // EDITING HISTORY
  // ============================================================

  void _pushHistory() {
    _history.add(
      itineraryEditService.deepCopyDays(
        days,
      ),
    );

    if (_history.length > _historyLimit) {
      _history.removeAt(0);
    }
  }

  void _undoLastEdit() {
    if (_history.isEmpty) {
      _message(
        'Nothing to undo yet.',
      );
      return;
    }

    final previous = _history.removeLast();

    setState(() {
      days = itineraryEditService.deepCopyDays(
        previous,
      );
      selectedStopIndex = null;

      if (selectedDayIndex >= days.length) {
        selectedDayIndex = days.isEmpty
            ? 0
            : days.length - 1;
      }
    });

    Future.delayed(
      const Duration(milliseconds: 120),
      _fitMap,
    );

    _message(
      'Last itinerary change undone.',
    );
  }

  // ============================================================
  // ADD PLACE + VALIDATION
  // ============================================================

  Future<void> _addPlace() async {
    if (isAdding) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;

    setState(() {
      isAdding = true;
    });

    try {
      final candidates = await _loadEditablePlaces(
        excludeUsed: true,
      );

      if (!mounted) {
        return;
      }

      if (candidates.isEmpty) {
        _message(
          'No available places were found for this destination.',
        );
        return;
      }

      setState(() {
        isAdding = false;
      });

      final chosen = await _showPlacePicker(
        title: 'Add Place',
        subtitle:
        'Choose any place. Malaysia Go will check distance, time and day capacity before adding it.',
        candidates: candidates,
      );

      if (chosen == null || !mounted) {
        return;
      }

      Map<String, dynamic> resolvedPlace = chosen;

      // External API results are enriched lazily and cached into Supabase only
      // when the user actually chooses to add them.
      if (chosen['source_type'] == 'external' ||
          (chosen['external_source'] == 'geoapify' && chosen['id'] == null)) {
        _message('Loading place details...');

        final UnifiedPlace external =
        _pickerMapToUnifiedPlace(chosen);

        resolvedPlace =
        await placeRepository.saveExternalPlace(external);

        await _attachCategories([resolvedPlace]);
      }

      if (!mounted) {
        return;
      }

      final stop = _databasePlaceToNewStop(
        resolvedPlace,
      );

      final validation = await itineraryEditService.validateAddPlace(
        days: days,
        targetDayIndex: targetDayIndex,
        place: stop,
      );

      if (!mounted) {
        return;
      }

      final action = await _showValidationDialog(
        title: 'Add ${stop['name']}?',
        validation: validation,
        primaryLabel: validation.hasWarnings
            ? 'Add Anyway'
            : 'Add & Optimize',
        allowSuggestedDay: true,
      );

      if (action == _ValidationAction.cancel) {
        return;
      }

      if (action == _ValidationAction.suggestedDay &&
          validation.suggestedDayIndex != null) {
        await _commitAddPlace(
          stop: stop,
          dayIndex: validation.suggestedDayIndex!,
        );
        return;
      }

      if (!validation.canProceed) {
        return;
      }

      await _commitAddPlace(
        stop: stop,
        dayIndex: targetDayIndex,
      );
    } catch (e) {
      _message(
        'Unable to add place: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isAdding = false;
        });
      }
    }
  }

  Future<void> _commitAddPlace({
    required Map<String, dynamic> stop,
    required int dayIndex,
  }) async {
    if (!_isValidDayIndex(dayIndex)) {
      return;
    }

    _pushHistory();

    setState(() {
      days = itineraryEditService.addPlace(
        days: days,
        dayIndex: dayIndex,
        place: stop,
      );
      selectedStopIndex = null;
    });

    await _autoOptimizeCurrentDay(
      showSuccessMessage: false,
      dayIndex: dayIndex,
    );

    _message(
      'Place added to Day ${dayIndex + 1}.',
    );
  }

  Future<List<Map<String, dynamic>>> _loadEditablePlaces({
    required bool excludeUsed,
  }) async {
    final dynamic response = await supabase
        .from('places')
        .select('''
                id,
                name,
                city,
                state,
                address,
                address_line1,
                address_line2,
                street,
                postcode,
                country,
                country_code,
                description,
                latitude,
                longitude,
                image_path,
                entry_fee,
                average_visit_minutes,
                rating,
                besttime_venue_id,
                place_type,
                price_tier,
                area_name,
            planning_zone,
            area_group,
                is_food_destination,
                food_role,
                signature_dish,
                local_specialty,
                halal_status,
                is_featured,
                popularity_score,
                external_source,
                external_place_id,
                opening_hours_raw,
                website,
                phone,
                image_url,
                image_source,
                image_attribution,
                external_categories,
                is_active
              ''')
        .eq(
      'is_active',
      true,
    );

    final places = List<Map<String, dynamic>>.from(
      response,
    );

    await _attachCategories(
      places,
    );

    final usedIds = <String>{};

    if (excludeUsed) {
      for (final day in days) {
        for (final stop in List<Map<String, dynamic>>.from(
          day['stops'] ?? [],
        )) {
          if (stop['id'] != null) {
            usedIds.add(
              stop['id'].toString(),
            );
          }
        }
      }
    }

    final List<Map<String, dynamic>> validCoordinatePlaces =
    places.where(
          (place) {
        return _validCoordinate(
          _toDouble(place['latitude']),
          _toDouble(place['longitude']),
        );
      },
    ).toList();

    final List<Map<String, dynamic>> destinationMatches =
    validCoordinatePlaces.where(
      _sameDestination,
    ).toList();

    debugPrint(
      '[AddPlace] DB active=${places.length} '
          'validCoords=${validCoordinatePlaces.length} '
          'destinationMatches=${destinationMatches.length} '
          'destination="$destination" city="$city" state="$state" '
          'inferred=${_inferredDestinationScopes().join("|")}',
    );

    return destinationMatches.where(
          (place) {
        if (excludeUsed &&
            place['id'] != null &&
            usedIds.contains(
              place['id'].toString(),
            )) {
          return false;
        }

        return true;
      },
    ).toList();
  }

  Future<Map<String, dynamic>?> _showPlacePicker({
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> candidates,
  }) async {
    final center = _currentDayCenter(currentStops);

    final List<Map<String, dynamic>> localSource =
    List<Map<String, dynamic>>.from(candidates);

    final List<Map<String, dynamic>> externalSource = [];
    Timer? searchDebounce;
    int searchGeneration = 0;

    String query = '';
    String tab = 'Nearby';
    String areaFilter = 'All';
    String interestFilter = 'All';
    String typeFilter = 'All';
    String distanceFilter = 'Any';
    bool loadingExternal = false;

    bool isFood(Map<String, dynamic> p) {
      final String text = [
        p['place_type'],
        p['name'],
        ...(p['categories'] is List ? p['categories'] as List : const []),
        ...(p['external_categories'] is List
            ? p['external_categories'] as List
            : const []),
      ].join(' ').toLowerCase();

      return p['is_food_destination'] == true ||
          text.contains('food') ||
          text.contains('restaurant') ||
          text.contains('cafe') ||
          text.contains('café') ||
          text.contains('hawker') ||
          text.contains('kopitiam') ||
          text.contains('night market');
    }

    double km(Map<String, dynamic> p) => _distanceKm(
      center.latitude,
      center.longitude,
      _toDouble(p['latitude']),
      _toDouble(p['longitude']),
    );

    List<Map<String, dynamic>> mergedSource() {
      final out = <Map<String, dynamic>>[...localSource];

      for (final candidate in externalSource) {
        final String externalId =
            candidate['external_place_id']?.toString() ?? '';

        final bool duplicate = out.any((existing) {
          if (externalId.isNotEmpty &&
              externalId ==
                  (existing['external_place_id']?.toString() ?? '')) {
            return true;
          }

          final String a =
          (existing['name']?.toString() ?? '').trim().toLowerCase();
          final String b =
          (candidate['name']?.toString() ?? '').trim().toLowerCase();

          return a == b && km(existing) < 0.2;
        });

        if (!duplicate) out.add(candidate);
      }

      return out;
    }

    List<Map<String, dynamic>> filtered() {
      Iterable<Map<String, dynamic>> values = mergedSource();

      if (query.trim().isNotEmpty) {
        final String q = query.trim().toLowerCase();

        values = values.where((p) {
          final String haystack = [
            p['name'],
            p['address'],
            p['address_line1'],
            p['address_line2'],
            p['city'],
            p['state'],
            _displayArea(p),
            p['place_type'],
            ...(p['categories'] is List ? p['categories'] as List : const []),
            ...(p['external_categories'] is List
                ? p['external_categories'] as List
                : const []),
          ].join(' ').toLowerCase();

          return haystack.contains(q);
        });
      }

      if (tab == 'Food') {
        values = values.where(isFood);
      } else if (tab == 'Attractions') {
        values = values.where((p) => !isFood(p));
      }

      if (areaFilter != 'All') {
        values = values.where(
              (p) => _displayArea(p) == areaFilter,
        );
      }

      if (interestFilter == 'Food') {
        values = values.where(isFood);
      } else if (interestFilter != 'All') {
        values = values.where((p) {
          final String cats = [
            ...(p['categories'] is List ? p['categories'] as List : const []),
            ...(p['external_categories'] is List
                ? p['external_categories'] as List
                : const []),
          ].join(' ').toLowerCase();

          return cats.contains(interestFilter.toLowerCase());
        });
      }

      if (typeFilter != 'All') {
        values = values.where(
              (p) => p['place_type']?.toString().trim() == typeFilter,
        );
      }

      final double? maxKm = switch (distanceFilter) {
        '< 1 km' => 1,
        '< 3 km' => 3,
        '< 5 km' => 5,
        _ => null,
      };

      if (maxKm != null) {
        values = values.where((p) => km(p) <= maxKm);
      }

      final result = values.toList();

      if (tab == 'Recommended') {
        result.sort((a, b) {
          final double sa =
              _toDouble(a['rating']) * 10 +
                  _toDouble(a['popularity_score']) +
                  (a['is_featured'] == true ? 20 : 0) -
                  km(a) * 2;

          final double sb =
              _toDouble(b['rating']) * 10 +
                  _toDouble(b['popularity_score']) +
                  (b['is_featured'] == true ? 20 : 0) -
                  km(b) * 2;

          return sb.compareTo(sa);
        });
      } else {
        result.sort((a, b) => km(a).compareTo(km(b)));
      }

      return result;
    }

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        // Load external nearby data once when the sheet opens.
        Future<void> loadNearby(
            void Function(void Function()) setSheetState,
            ) async {
          if (loadingExternal || externalSource.isNotEmpty) return;

          setSheetState(() => loadingExternal = true);

          try {
            final results = await placeRepository.nearbyPlaces(
              latitude: center.latitude,
              longitude: center.longitude,
              categories: const [
                'tourism.attraction',
                'catering.restaurant',
                'catering.cafe',
                'entertainment.museum',
                'commercial.shopping_mall',
              ],
              radiusMeters: 5000,
            );

            externalSource
              ..clear()
              ..addAll(
                results
                    .where((p) => !p.isFromDatabase)
                    .map(_unifiedPlaceToPickerMap),
              );
          } catch (e) {
            debugPrint('[AddPlace] nearby API failed: $e');
          } finally {
            if (mounted) {
              setSheetState(() => loadingExternal = false);
            }
          }
        }

        return StatefulBuilder(
          builder: (context, setSheetState) {
            if (externalSource.isEmpty && !loadingExternal) {
              Future.microtask(() => loadNearby(setSheetState));
            }

            final List<Map<String, dynamic>> all = mergedSource();

            final List<String> areas = all
                .map(_displayArea)
                .where((v) => v.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final List<String> types = all
                .map((p) => p['place_type']?.toString().trim() ?? '')
                .where((v) => v.isNotEmpty)
                .toSet()
                .toList()
              ..sort();

            final results = filtered();

            Widget chip(String value, String current, void Function() onTap) {
              final bool selected = value == current;

              return ChoiceChip(
                label: Text(value),
                selected: selected,
                onSelected: (_) => onTap(),
                selectedColor: primaryBlue.withValues(alpha: .12),
                side: BorderSide(
                  color: selected ? primaryBlue : lightBorder,
                ),
                labelStyle: TextStyle(
                  color: selected ? primaryBlue : darkBlue,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              );
            }

            Future<void> searchExternal(String value) async {
              searchDebounce?.cancel();

              final int generation = ++searchGeneration;

              if (value.trim().length < 2) {
                setSheetState(() {});
                return;
              }

              searchDebounce = Timer(
                const Duration(milliseconds: 450),
                    () async {
                  setSheetState(() => loadingExternal = true);

                  try {
                    final apiResults =
                    await placeRepository.searchPlaces(
                      query: value.trim(),
                      biasLatitude: center.latitude,
                      biasLongitude: center.longitude,
                      includeExternal: true,
                    );

                    if (generation != searchGeneration) return;

                    final externalMaps = apiResults
                        .where((p) => !p.isFromDatabase)
                        .map(_unifiedPlaceToPickerMap)
                        .toList();

                    for (final item in externalMaps) {
                      final id =
                          item['external_place_id']?.toString() ?? '';

                      final exists = externalSource.any(
                            (e) =>
                        id.isNotEmpty &&
                            e['external_place_id']?.toString() == id,
                      );

                      if (!exists) externalSource.add(item);
                    }
                  } catch (e) {
                    debugPrint('[AddPlace] search API failed: $e');
                  } finally {
                    if (mounted && generation == searchGeneration) {
                      setSheetState(() => loadingExternal = false);
                    }
                  }
                },
              );
            }

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * .88,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9DEE8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    color: darkBlue,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    color: textGrey,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                      child: TextField(
                        onChanged: (value) {
                          setSheetState(() => query = value);
                          searchExternal(value);
                        },
                        decoration: InputDecoration(
                          hintText: 'Search places, food, area...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: loadingExternal
                              ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF7F9FC),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 42,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        children: [
                          for (final value in const [
                            'Nearby',
                            'Recommended',
                            'Food',
                            'Attractions',
                          ]) ...[
                            chip(
                              value,
                              tab,
                                  () => setSheetState(() => tab = value),
                            ),
                            const SizedBox(width: 7),
                          ],
                        ],
                      ),
                    ),
                    ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                      title: const Text(
                        'Filters',
                        style: TextStyle(
                          color: darkBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              PopupMenuButton<String>(
                                initialValue: areaFilter,
                                onSelected: (v) =>
                                    setSheetState(() => areaFilter = v),
                                itemBuilder: (_) => [
                                  'All',
                                  ...areas,
                                ].map((v) => PopupMenuItem(
                                  value: v,
                                  child: Text(v),
                                )).toList(),
                                child: _filterPill('Area: $areaFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: interestFilter,
                                onSelected: (v) =>
                                    setSheetState(() => interestFilter = v),
                                itemBuilder: (_) => const [
                                  'All',
                                  'Food',
                                  'Culture',
                                  'Heritage',
                                  'Nature',
                                  'Adventure',
                                  'Shopping',
                                ].map((v) => PopupMenuItem(
                                  value: v,
                                  child: Text(v),
                                )).toList(),
                                child: _filterPill('Interest: $interestFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: typeFilter,
                                onSelected: (v) =>
                                    setSheetState(() => typeFilter = v),
                                itemBuilder: (_) => [
                                  'All',
                                  ...types.take(30),
                                ].map((v) => PopupMenuItem(
                                  value: v,
                                  child: Text(v),
                                )).toList(),
                                child: _filterPill('Type: $typeFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: distanceFilter,
                                onSelected: (v) =>
                                    setSheetState(() => distanceFilter = v),
                                itemBuilder: (_) => const [
                                  'Any',
                                  '< 1 km',
                                  '< 3 km',
                                  '< 5 km',
                                ].map((v) => PopupMenuItem(
                                  value: v,
                                  child: Text(v),
                                )).toList(),
                                child: _filterPill('Distance: $distanceFilter'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                      child: Row(
                        children: [
                          Text(
                            '${results.length} places',
                            style: const TextStyle(
                              color: textGrey,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            loadingExternal
                                ? 'Checking live places...'
                                : 'DB + live nearby',
                            style: const TextStyle(
                              color: textGrey,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: results.isEmpty
                          ? const Center(
                        child: Text(
                          'No places match these filters.',
                          style: TextStyle(color: textGrey),
                        ),
                      )
                          : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                        itemCount: min(results.length, 100),
                        separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final candidate = results[index];
                          final distance = km(candidate);
                          final bool food = isFood(candidate);
                          final bool external =
                              candidate['source_type'] == 'external';

                          return InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () {
                              searchDebounce?.cancel();
                              Navigator.pop(sheetContext, candidate);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: lightBorder),
                              ),
                              child: Row(
                                children: [
                                  _buildPickerPlaceImage(candidate),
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
                                                candidate['name']
                                                    ?.toString() ??
                                                    '',
                                                maxLines: 2,
                                                overflow:
                                                TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: darkBlue,
                                                  fontSize: 13,
                                                  fontWeight:
                                                  FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            if (external)
                                              Container(
                                                margin:
                                                const EdgeInsets.only(
                                                    left: 6),
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                  horizontal: 6,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: primaryBlue
                                                      .withValues(
                                                      alpha: .08),
                                                  borderRadius:
                                                  BorderRadius
                                                      .circular(8),
                                                ),
                                                child: const Text(
                                                  'LIVE',
                                                  style: TextStyle(
                                                    color: primaryBlue,
                                                    fontSize: 8,
                                                    fontWeight:
                                                    FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${food ? 'Food' : (candidate['place_type'] ?? 'Place')}'
                                              ' • ${distance.toStringAsFixed(1)} km',
                                          style: const TextStyle(
                                            color: textGrey,
                                            fontSize: 9.5,
                                          ),
                                        ),
                                        if ((candidate['address']
                                            ?.toString()
                                            .trim() ??
                                            '')
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            candidate['address']
                                                .toString(),
                                            maxLines: 2,
                                            overflow:
                                            TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: textGrey,
                                              fontSize: 9,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.add_circle_outline_rounded,
                                    color: primaryBlue,
                                  ),
                                ],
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
          },
        );
      },
    );
  }

  Map<String, dynamic> _unifiedPlaceToPickerMap(UnifiedPlace place) {
    return {
      'id': place.id,
      'name': place.name,
      'latitude': place.latitude,
      'longitude': place.longitude,
      'address': place.formattedAddress,
      'address_line1': place.addressLine1,
      'address_line2': place.addressLine2,
      'street': place.street,
      'postcode': place.postcode,
      'city': place.city,
      'state': place.state,
      'country': place.country,
      'place_type': place.placeType,
      'external_categories': place.categories,
      'categories': place.categories,
      'opening_hours_raw': place.openingHoursRaw,
      'website': place.website,
      'phone': place.phone,
      'image_path': place.imagePath,
      'image_url': place.imageUrl,
      'image_source': place.imageSource,
      'image_attribution': place.imageAttribution,
      'external_source': place.externalSource,
      'external_place_id': place.externalPlaceId,
      'rating': place.rating,
      'price_tier': place.priceTier,
      'entry_fee': place.entryFee,
      'source_type': place.isFromDatabase ? 'database' : 'external',
    };
  }

  UnifiedPlace _pickerMapToUnifiedPlace(Map<String, dynamic> place) {
    return UnifiedPlace(
      id: place['id']?.toString(),
      name: place['name']?.toString() ?? 'Unknown place',
      externalSource: place['external_source']?.toString() ?? 'geoapify',
      externalPlaceId: place['external_place_id']?.toString(),
      latitude: _toDouble(place['latitude']),
      longitude: _toDouble(place['longitude']),
      formattedAddress: place['address']?.toString(),
      addressLine1: place['address_line1']?.toString(),
      addressLine2: place['address_line2']?.toString(),
      houseNumber: place['house_number']?.toString(),
      street: place['street']?.toString(),
      postcode: place['postcode']?.toString(),
      city: place['city']?.toString(),
      state: place['state']?.toString(),
      country: place['country']?.toString(),
      countryCode: place['country_code']?.toString(),
      categories: (place['external_categories'] is List
          ? place['external_categories'] as List
          : (place['categories'] is List
          ? place['categories'] as List
          : const []))
          .map((e) => e.toString())
          .toList(),
      placeType: place['place_type']?.toString(),
      openingHoursRaw: place['opening_hours_raw']?.toString(),
      website: place['website']?.toString(),
      phone: place['phone']?.toString(),
      imagePath: place['image_path']?.toString(),
      imageUrl: place['image_url']?.toString(),
      imageSource: place['image_source']?.toString(),
      imageAttribution: place['image_attribution']?.toString(),
      wikidataId: place['wikidata_id']?.toString(),
      wikipediaUrl: place['wikipedia_url']?.toString(),
      wikimediaCommons: place['wikimedia_commons']?.toString(),
      rating: place['rating'] == null ? null : _toDouble(place['rating']),
      priceTier:
      place['price_tier'] == null ? null : _toInt(place['price_tier']),
      entryFee:
      place['entry_fee'] == null ? null : _toDouble(place['entry_fee']),
      isFromDatabase: place['source_type'] != 'external',
    );
  }

  Widget _buildPickerPlaceImage(Map<String, dynamic> place) {
    final String remote =
        place['image_url']?.toString().trim() ?? '';

    if (remote.isEmpty) {
      return _buildStorageImage(place['image_path']);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 86,
        height: 64,
        child: Image.network(
          remote,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imagePlaceholder(),
        ),
      ),
    );
  }


  Widget _filterPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: const TextStyle(
              color: darkBlue,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: textGrey,
          ),
        ],
      ),
    );
  }


  Map<String, dynamic> _databasePlaceToNewStop(
      Map<String, dynamic> place,
      ) {
    final int visit = _toInt(
      place['average_visit_minutes'],
    );

    return {
      'id': place['id'],
      'name': place['name'],
      'city': place['city'],
      'state': place['state'],
      'address': place['address'],
      'description': place['description'],
      'latitude': _toDouble(place['latitude']),
      'longitude': _toDouble(place['longitude']),
      'image_path': place['image_path'],
      'entry_fee': place['entry_fee'],
      'average_visit_minutes': visit,
      'visit_duration_minutes': visit > 0 ? visit : 90,
      'rating': place['rating'],
      'besttime_venue_id': place['besttime_venue_id'],
      'place_type': place['place_type'],
      'price_tier': place['price_tier'],
      'is_featured': place['is_featured'],
      'popularity_score': place['popularity_score'],
      'external_source': place['external_source'] ?? 'curated',
      'external_place_id': place['external_place_id'],
      'source_type': 'database',
      'categories': place['categories'] ?? <String>[],
      'category_ids': place['category_ids'] ?? <int>[],
      'distance_km': 0.0,
      'travel_minutes': 0,
      'route_geometry': null,
      'routing_source': null,
      'transport_mode': 'drive',
      'start_time': '',
      'end_time': '',
      'item_type': _isFoodPlace(place)
          ? 'lunch'
          : 'attraction',
      'predicted_crowd_score': null,
      'predicted_crowd_level': null,
    };
  }

  // ============================================================
  // MOVE PLACE BETWEEN DAYS
  // ============================================================

  Future<void> _moveSelected() async {
    if (selectedStopIndex == null) {
      _message(
        'Select a place first.',
      );
      return;
    }

    if (days.length < 2) {
      _message(
        'This trip only has one day.',
      );
      return;
    }

    if (isMoving) {
      return;
    }

    final int fromDayIndex = selectedDayIndex;
    final int stopIndex = selectedStopIndex!;
    final sourceStops = _stopsForDay(
      fromDayIndex,
    );

    if (stopIndex < 0 || stopIndex >= sourceStops.length) {
      return;
    }

    final stop = sourceStops[stopIndex];
    final int? toDayIndex = await _showMoveDayPicker(
      stop,
      fromDayIndex,
    );

    if (toDayIndex == null || !mounted) {
      return;
    }

    setState(() {
      isMoving = true;
    });

    try {
      final validation = await itineraryEditService.validateMovePlace(
        days: days,
        fromDayIndex: fromDayIndex,
        stopIndex: stopIndex,
        toDayIndex: toDayIndex,
      );

      if (!mounted) {
        return;
      }

      final action = await _showValidationDialog(
        title: 'Move ${stop['name']} to Day ${toDayIndex + 1}?',
        validation: validation,
        primaryLabel: validation.hasWarnings
            ? 'Move Anyway'
            : 'Move & Optimize',
        allowSuggestedDay: false,
      );

      if (action != _ValidationAction.proceed ||
          !validation.canProceed) {
        return;
      }

      _pushHistory();

      setState(() {
        days = itineraryEditService.movePlace(
          days: days,
          fromDayIndex: fromDayIndex,
          stopIndex: stopIndex,
          toDayIndex: toDayIndex,
        );
        selectedStopIndex = null;
      });

      await _autoOptimizeCurrentDay(
        dayIndex: fromDayIndex,
      );

      await _autoOptimizeCurrentDay(
        dayIndex: toDayIndex,
      );

      _message(
        'Moved to Day ${toDayIndex + 1}. Both days were recalculated.',
      );
    } finally {
      if (mounted) {
        setState(() {
          isMoving = false;
        });
      }
    }
  }

  Future<int?> _showMoveDayPicker(
      Map<String, dynamic> stop,
      int fromDayIndex,
      ) async {
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (
          context,
          ) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Move to Another Day',
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  stop['name']?.toString() ?? '',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 14),
                ...List.generate(
                  days.length,
                      (
                      index,
                      ) {
                    if (index == fromDayIndex) {
                      return const SizedBox.shrink();
                    }

                    final capacity = itineraryEditService.calculateDayCapacity(
                      days[index],
                    );

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(
                          context,
                          index,
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: lightBorder),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Day ${index + 1} • ${days[index]['title'] ?? ''}',
                                    style: const TextStyle(
                                      color: darkBlue,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${capacity.label} • ${(capacity.loadRatio * 100).round()}% full',
                                    style: const TextStyle(
                                      color: textGrey,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Color(0xFF98A3B8),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // TRANSPORT OVERRIDE
  // ============================================================

  Future<void> _changeTransport() async {
    if (selectedStopIndex == null) {
      _message('Select a place first.');
      return;
    }

    final int dayIndex = selectedDayIndex;
    final int stopIndex = selectedStopIndex!;
    final List<Map<String, dynamic>> stops =
    _stopsForDay(dayIndex);

    if (stopIndex <= 0 || stopIndex >= stops.length) {
      _message(
        'Select a place after the first stop to change its incoming transport.',
      );
      return;
    }

    final Map<String, dynamic> previous = stops[stopIndex - 1];
    final Map<String, dynamic> current = stops[stopIndex];

    final String? quickChoice =
    await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Transport',
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${previous['name'] ?? ''} → ${current['name'] ?? ''}',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 14),

                _quickTransportChoiceTile(
                  icon: Icons.directions_walk_rounded,
                  title: 'Walking',
                  subtitle: 'Get a walking route quickly',
                  onTap: () => Navigator.pop(context, 'walk'),
                ),
                const SizedBox(height: 8),

                _quickTransportChoiceTile(
                  icon: Icons.directions_bus_rounded,
                  title: 'Public Transport',
                  subtitle:
                  'Bus / ferry recommendations with estimated fare',
                  onTap: () => Navigator.pop(context, 'public'),
                ),
                const SizedBox(height: 8),

                _quickTransportChoiceTile(
                  icon: Icons.directions_car_rounded,
                  title: 'Driving',
                  subtitle: 'Get a driving route quickly',
                  onTap: () => Navigator.pop(context, 'drive'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (quickChoice == null || !mounted) {
      return;
    }

    _pushHistory();

    if (quickChoice == 'walk' || quickChoice == 'drive') {
      try {
        final route =
        await routeOptimizerService.geoapifyService.getRoute(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          mode: quickChoice,
        );

        current['distance_km'] = route.distanceKm;
        current['travel_minutes'] = route.travelMinutes;
        current['route_geometry'] = route.geometry;
        current['routing_source'] = route.routingSource;
        current['transport_mode'] = route.mode;
        current['estimated_transport_cost'] =
        quickChoice == 'walk' ? 0.0 : null;
        current['transport_route_summary'] =
        quickChoice == 'walk'
            ? 'Walk directly'
            : 'Drive directly';
        current['transport_payload'] = null;
      } catch (e) {
        debugPrint(
          '${quickChoice.toUpperCase()} ROUTE ERROR = $e',
        );
        current['transport_mode'] = quickChoice;
        if (quickChoice == 'walk') {
          current['estimated_transport_cost'] = 0.0;
        }
      }

      _recalculateVisitTimes(stops);

      if (!mounted || !_isValidDayIndex(dayIndex)) {
        return;
      }

      setState(() {
        days[dayIndex]['stops'] = stops;
      });

      Future.delayed(
        const Duration(milliseconds: 120),
        _fitMap,
      );
      return;
    }

    // Public transport is intentionally lazy-loaded.
    // GTFS parsing / transfer search is expensive, so it only runs
    // after the user explicitly asks for Bus/Ferry options.
    if (quickChoice == 'public') {
      final DateTime departureTime =
      _plannedDepartureDateTime(
        dayIndex: dayIndex,
        previousStop: previous,
      );

      if (!mounted) return;

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _TransportLoadingDialog(),
      );

      // Let Flutter paint the loading dialog before GTFS work begins.
      await Future<void>.delayed(
        const Duration(milliseconds: 120),
      );

      List<TransportRecommendationModel> recommendations = [];

      try {
        recommendations =
        await aiTransportBridgeService.getOptions(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          departureTime: departureTime,
        );
      } catch (e) {
        debugPrint(
          'PUBLIC TRANSPORT RECOMMENDATION ERROR = $e',
        );
      }

      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      if (!mounted) return;

      if (recommendations.isEmpty) {
        _message(
          'No bus or ferry recommendation is available for this leg.',
        );
        return;
      }

      final _TransportSelection? selection =
      await showModalBottomSheet<_TransportSelection>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        builder: (context) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                18,
                14,
                18,
                20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                  MediaQuery.of(context).size.height * .72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Public Transport',
                      style: TextStyle(
                        color: darkBlue,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${previous['name'] ?? ''} → ${current['name'] ?? ''}',
                      style: const TextStyle(
                        color: textGrey,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: recommendations
                            .take(8)
                            .map(
                              (recommendation) =>
                              _transportRecommendationTile(
                                recommendation,
                              ),
                        )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

      if (selection == null ||
          selection.recommendation == null ||
          !mounted) {
        return;
      }

      aiTransportBridgeService.applyToIncomingStop(
        stop: current,
        recommendation: selection.recommendation!,
      );

      _recalculateVisitTimes(stops);

      if (!mounted || !_isValidDayIndex(dayIndex)) {
        return;
      }

      setState(() {
        days[dayIndex]['stops'] = stops;
      });

      Future.delayed(
        const Duration(milliseconds: 120),
        _fitMap,
      );
    }
  }

  Widget _quickTransportChoiceTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF8FAFE),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: primaryBlue.withOpacity(.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: primaryBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: darkBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: textGrey,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9CA8BE),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _transportRecommendationTile(
      TransportRecommendationModel recommendation,
      ) {
    final String cost = recommendation.estimatedCost == null
        ? 'Fare unavailable'
        : 'Est. RM${recommendation.estimatedCost!.toStringAsFixed(2)}';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(
          context,
          _TransportSelection(
            recommendation: recommendation,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: lightBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              _transportIcon(
                recommendation.databaseMode,
                recommendation.routeSummary,
              ),
              color: primaryBlue,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recommendation.title,
                    style: const TextStyle(
                      color: darkBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    recommendation.routeSummary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 9.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${recommendation.totalDurationMinutes.round()} min • ${recommendation.totalDistanceKm.toStringAsFixed(1)} km • $cost',
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF8792A8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transportDriveTile() {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(
          context,
          const _TransportSelection(mode: 'drive'),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: lightBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.directions_car_rounded,
              color: primaryBlue,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Drive',
                    style: TextStyle(
                      color: darkBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Road route from the existing Geoapify routing layer. Driving fare is not provided by the Transportation module yet.',
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF8792A8),
            ),
          ],
        ),
      ),
    );
  }

  DateTime _plannedDepartureDateTime({
    required int dayIndex,
    required Map<String, dynamic> previousStop,
  }) {
    DateTime date = DateTime.now();

    final String dayDate =
        days[dayIndex]['date']?.toString().trim() ?? '';
    final DateTime? parsedDate = DateTime.tryParse(dayDate);
    if (parsedDate != null) {
      date = parsedDate;
    }

    final String rawTime =
        previousStop['end_time']?.toString().trim() ?? '';
    final RegExpMatch? match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
      caseSensitive: false,
    ).firstMatch(rawTime);

    int hour = 9;
    int minute = 0;

    if (match != null) {
      hour = int.tryParse(match.group(1) ?? '') ?? 9;
      minute = int.tryParse(match.group(2) ?? '') ?? 0;
      final String period = (match.group(3) ?? '').toUpperCase();

      if (period == 'PM' && hour < 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
    }

    return DateTime(
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }

  Widget _transportChoiceTile(
      String mode,
      String label,
      IconData icon,
      ) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(
          context,
          mode,
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: lightBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: primaryBlue,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                color: darkBlue,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CHANGE DAY AREA
  // ============================================================

  Future<void> _changeDayArea() async {
    final places = await _loadEditablePlaces(
      excludeUsed: false,
    );

    if (!mounted || places.isEmpty) {
      return;
    }

    final areas = places
        .map((place) => place['city']?.toString().trim())
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    if (areas.isEmpty) {
      _message(
        'No area data is available.',
      );
      return;
    }

    final String? area = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (
          context,
          ) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Change Day Area',
                style: TextStyle(
                  color: darkBlue,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Existing places will not be deleted automatically.',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 12),
              ...areas.map(
                    (value) => ListTile(
                  title: Text(value),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                  ),
                  onTap: () {
                    Navigator.pop(
                      context,
                      value,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (area == null || !mounted) {
      return;
    }

    final int dayIndex = selectedDayIndex;
    final stops = _stopsForDay(
      dayIndex,
    );

    final outside = stops.where(
          (stop) =>
      (stop['city']?.toString().trim().toLowerCase() ?? '') !=
          area.toLowerCase(),
    ).toList();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (
          context,
          ) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Change Day ${dayIndex + 1} to $area?',
          ),
          content: Text(
            outside.isEmpty
                ? 'All current places already match this area.'
                : '${outside.length} current place(s) are outside $area. They will be kept, but the day will become a mixed-area itinerary until you move or replace them.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child: const Text('Change Area'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    _pushHistory();

    setState(() {
      days[dayIndex]['title'] = '$area Day';
      days[dayIndex]['preferred_area'] = area;
    });

    _message(
      outside.isEmpty
          ? 'Day area changed to $area.'
          : 'Day area changed to $area. ${outside.length} place(s) are outside the preferred area.',
    );
  }

  // ============================================================
  // VALIDATION DIALOG
  // ============================================================

  Future<_ValidationAction> _showValidationDialog({
    required String title,
    required ItineraryValidationResult validation,
    required String primaryLabel,
    required bool allowSuggestedDay,
  }) async {
    final result = await showDialog<_ValidationAction>(
      context: context,
      builder: (
          context,
          ) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: darkBlue,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (validation.issues.isEmpty)
                    _validationCard(
                      severity: ValidationSeverity.info,
                      title: 'Looks good',
                      message:
                      'This change fits the selected day without a major conflict.',
                    ),
                  ...validation.issues.map(
                        (issue) => _validationCard(
                      severity: issue.severity,
                      title: issue.title,
                      message: issue.message,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Estimated impact: +${validation.addedTravelMinutes} min travel • +${validation.addedDistanceKm.toStringAsFixed(1)} km • ${(validation.projectedLoadRatio * 100).round()}% day load',
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                  if (allowSuggestedDay &&
                      validation.suggestedDayIndex != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(
                            context,
                            _ValidationAction.suggestedDay,
                          );
                        },
                        icon: const Icon(
                          Icons.calendar_month_rounded,
                        ),
                        label: Text(
                          'Use Day ${validation.suggestedDayIndex! + 1} Instead',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  _ValidationAction.cancel,
                );
              },
              child: const Text('Cancel'),
            ),
            if (validation.canProceed)
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    _ValidationAction.proceed,
                  );
                },
                child: Text(primaryLabel),
              ),
          ],
        );
      },
    );

    return result ?? _ValidationAction.cancel;
  }

  Widget _validationCard({
    required ValidationSeverity severity,
    required String title,
    required String message,
  }) {
    final Color color = switch (severity) {
      ValidationSeverity.info => primaryBlue,
      ValidationSeverity.warning => const Color(0xFFFF9A24),
      ValidationSeverity.error => const Color(0xFFE64D61),
    };

    final IconData icon = switch (severity) {
      ValidationSeverity.info => Icons.info_rounded,
      ValidationSeverity.warning => Icons.warning_amber_rounded,
      ValidationSeverity.error => Icons.error_rounded,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withOpacity(.07),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: color.withOpacity(.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 9.5,
                    height: 1.3,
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
  // REMOVE
  //
  // User removes a place.
  // The current day is then automatically route-optimized.
  // ============================================================

  Future<void> _removeSelected() async {
    if (selectedStopIndex == null) {
      _message(
        'Select a place first.',
      );
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final int removeIndex = selectedStopIndex!;
    final stops = _stopsForDay(
      targetDayIndex,
    );

    if (removeIndex < 0 ||
        removeIndex >= stops.length) {
      return;
    }

    _pushHistory();

    stops.removeAt(
      removeIndex,
    );

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    setState(() {
      days[targetDayIndex]['stops'] = stops;
      selectedStopIndex = null;
    });

    if (stops.length >= 2) {
      await _autoOptimizeCurrentDay(
        showSuccessMessage: false,
        dayIndex: targetDayIndex,
      );
    } else {
      await _recalculateOrderedDay(
        stops,
        dayIndex: targetDayIndex,
      );
    }

    _message(
      'Place removed and route updated.',
    );
  }

  // ============================================================
  // REORDER
  // ============================================================

  Future<void> _reorder() async {
    final int targetDayIndex = selectedDayIndex;

    final working =
    List<Map<String, dynamic>>.from(
      _stopsForDay(targetDayIndex),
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

    _pushHistory();

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    setState(() {
      days[targetDayIndex]['stops'] =
          result;

      if (selectedDayIndex == targetDayIndex) {
        selectedStopIndex = null;
      }
    });

    await _recalculateOrderedDay(
      result,
      dayIndex: targetDayIndex,
    );
  }

  // ============================================================
  // REPLACE
  //
  // UX:
  // 1. User selects a stop.
  // 2. Tap Replace.
  // 3. Show nearby matching alternatives.
  // 4. USER chooses the replacement.
  // 5. Automatically optimize the current day's route.
  //
  // RULES:
  // - food replaces food
  // - attraction replaces attraction
  // - attraction must match selected interests
  // - replacement stays near the current day's area
  // - places already used anywhere in the trip are excluded
  // ============================================================

  Future<void> _replaceSelected() async {
    final int targetDayIndex = selectedDayIndex;

    if (selectedStopIndex == null) {
      _message(
        'Select a place first.',
      );
      return;
    }

    if (isReplacing) {
      return;
    }

    final int replaceIndex =
    selectedStopIndex!;

    final targetStops = _stopsForDay(targetDayIndex);

    if (replaceIndex < 0 || replaceIndex >= targetStops.length) {
      return;
    }

    final Map<String, dynamic> oldStop =
    targetStops[replaceIndex];

    setState(() {
      isReplacing = true;
    });

    try {
      final bool replacingFood =
      _isFoodPlace(
        oldStop,
      );

      final _InterestResolution resolution =
      await _resolveInterestCategories();

      final dynamic response =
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
                place_type,
                price_tier,
                is_featured,
                popularity_score,
                external_source,
                external_place_id,
                is_active
              ''')
          .eq(
        'is_active',
        true,
      );

      final List<Map<String, dynamic>> places =
      List<Map<String, dynamic>>.from(
        response,
      );

      await _attachCategories(
        places,
      );

      final Set<String> usedIds = {};

      for (final day in days) {
        final List<Map<String, dynamic>> stops =
        List<Map<String, dynamic>>.from(
          day['stops'] ?? [],
        );

        for (final stop in stops) {
          if (stop['id'] != null) {
            usedIds.add(
              stop['id'].toString(),
            );
          }
        }
      }

      // The old stop itself is allowed to be excluded from
      // the used set because it is the one being replaced.
      if (oldStop['id'] != null) {
        usedIds.remove(
          oldStop['id'].toString(),
        );
      }

      final _ClusterCenter center =
      _currentDayCenter(
        targetStops,
      );

      final List<Map<String, dynamic>> candidates =
      places.where(
            (place) {
          if (place['id'] != null &&
              usedIds.contains(
                place['id'].toString(),
              )) {
            return false;
          }

          // Don't show the same place as the existing stop.
          if (oldStop['id'] != null &&
              place['id'] != null &&
              oldStop['id'].toString() ==
                  place['id'].toString()) {
            return false;
          }

          if (!_sameDestination(
            place,
          )) {
            return false;
          }

          final double lat =
          _toDouble(
            place['latitude'],
          );

          final double lng =
          _toDouble(
            place['longitude'],
          );

          if (!_validCoordinate(
            lat,
            lng,
          )) {
            return false;
          }

          final bool candidateFood =
          _isFoodPlace(
            place,
          );

          // Food must replace food.
          // Attraction must replace attraction.
          if (candidateFood !=
              replacingFood) {
            return false;
          }

          // Selected interests and distance are recommendations,
          // not hard restrictions. The user is free to choose a
          // different attraction; validation will warn about impact.
          return true;
        },
      ).toList();

      candidates.sort(
            (a, b) => _replacementScore(
          b,
          center: center,
          replacingFood: replacingFood,
          resolution: resolution,
        ).compareTo(
          _replacementScore(
            a,
            center: center,
            replacingFood: replacingFood,
            resolution: resolution,
          ),
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        isReplacing = false;
      });

      if (candidates.isEmpty) {
        _message(
          'No nearby alternatives matching this stop were found.',
        );
        return;
      }

      final Map<String, dynamic>? chosen =
      await _showReplacementPicker(
        oldStop: oldStop,
        candidates: candidates,
        center: center,
        replacingFood: replacingFood,
      );

      if (chosen == null ||
          !mounted) {
        return;
      }

      final Map<String, dynamic> replacement =
      _databasePlaceToStop(
        chosen,
        oldStop: oldStop,
      );

      final simulatedDays =
      itineraryEditService.deepCopyDays(
        days,
      );

      final simulatedStops = _stopsForDay(
        targetDayIndex,
      );

      if (replaceIndex >= simulatedStops.length) {
        return;
      }

      simulatedStops.removeAt(
        replaceIndex,
      );

      simulatedDays[targetDayIndex]['stops'] =
          simulatedStops;

      final validation = await itineraryEditService.validateAddPlace(
        days: simulatedDays,
        targetDayIndex: targetDayIndex,
        place: replacement,
      );

      if (!mounted) {
        return;
      }

      final action = await _showValidationDialog(
        title: 'Replace with ${replacement['name']}?',
        validation: validation,
        primaryLabel: validation.hasWarnings
            ? 'Replace Anyway'
            : 'Replace & Optimize',
        allowSuggestedDay: false,
      );

      if (action != _ValidationAction.proceed ||
          !validation.canProceed) {
        return;
      }

      final stops = _stopsForDay(
        targetDayIndex,
      );

      if (replaceIndex >= stops.length) {
        return;
      }

      _pushHistory();

      stops[replaceIndex] = replacement;

      if (!_isValidDayIndex(targetDayIndex)) {
        return;
      }

      setState(() {
        days[targetDayIndex]['stops'] = stops;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }
      });

      if (stops.length >= 2) {
        await _autoOptimizeCurrentDay(
          showSuccessMessage: false,
          dayIndex: targetDayIndex,
        );
      } else {
        await _recalculateOrderedDay(
          stops,
          dayIndex: targetDayIndex,
        );
      }

      _message(
        'Place replaced and route optimized.',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isReplacing = false;
        });
      }

      _message(
        'Unable to load replacement places: $e',
      );
    }
  }

  Future<Map<String, dynamic>?> _showReplacementPicker({
    required Map<String, dynamic> oldStop,
    required List<Map<String, dynamic>> candidates,
    required _ClusterCenter center,
    required bool replacingFood,
  }) async {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(26),
        ),
      ),
      builder: (
          context,
          ) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * .72,
            child: Column(
              children: [
                const SizedBox(
                  height: 12,
                ),
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DEE8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(
                  height: 14,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Choose Replacement',
                              style: TextStyle(
                                color: darkBlue,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(
                              height: 4,
                            ),
                            Text(
                              'Replacing ${oldStop['name'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: textGrey,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.pop(
                            context,
                          );
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(
                      11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F8FF),
                      borderRadius: BorderRadius.circular(
                        13,
                      ),
                    ),
                    child: Text(
                      replacingFood
                          ? 'Showing nearby food options for this day.'
                          : 'Showing recommended places first. You can still choose a different area or interest.',
                      style: const TextStyle(
                        color: Color(0xFF596886),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      18,
                      4,
                      18,
                      20,
                    ),
                    itemCount: candidates.length,
                    separatorBuilder: (
                        _,
                        __,
                        ) =>
                    const SizedBox(
                      height: 8,
                    ),
                    itemBuilder: (
                        context,
                        index,
                        ) {
                      final Map<String, dynamic> candidate =
                      candidates[index];

                      final double distance =
                      _distanceKm(
                        center.latitude,
                        center.longitude,
                        _toDouble(
                          candidate['latitude'],
                        ),
                        _toDouble(
                          candidate['longitude'],
                        ),
                      );

                      final String categoryText =
                      _replacementCategoryText(
                        candidate,
                      );

                      final dynamic rawFee =
                      candidate['entry_fee'];

                      final String feeText =
                      rawFee == null
                          ? 'Price unknown'
                          : 'RM${_toDouble(rawFee).toStringAsFixed(0)}';

                      return InkWell(
                        borderRadius: BorderRadius.circular(
                          15,
                        ),
                        onTap: () {
                          Navigator.pop(
                            context,
                            candidate,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(
                            10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(
                              15,
                            ),
                            border: Border.all(
                              color: const Color(0xFFE4EAF2),
                            ),
                          ),
                          child: Row(
                            children: [
                              _buildStorageImage(
                                candidate['image_path'],
                              ),
                              const SizedBox(
                                width: 11,
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      candidate['name']?.toString() ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: darkBlue,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    if (categoryText.isNotEmpty)
                                      Text(
                                        categoryText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: textGrey,
                                          fontSize: 9.5,
                                        ),
                                      ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          '${distance.toStringAsFixed(1)} km from day area',
                                          style: const TextStyle(
                                            color: Color(0xFF64728D),
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          feeText,
                                          style: const TextStyle(
                                            color: Color(0xFF64728D),
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(
                                width: 6,
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFF8792A8),
                              ),
                            ],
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
      },
    );
  }

  String _replacementCategoryText(
      Map<String, dynamic> place,
      ) {
    final List<String> categories =
    _toStringList(
      place['categories'],
    );

    if (categories.isNotEmpty) {
      return categories.take(3).join(
        ' • ',
      );
    }

    return place['place_type']
        ?.toString()
        .trim() ??
        '';
  }

  Future<_InterestResolution> _resolveInterestCategories() async {
    final response = await supabase
        .from('interest_categories')
        .select(
      'id, name, code, parent_category_id, is_active',
    )
        .eq(
      'is_active',
      true,
    );

    final rows = List<Map<String, dynamic>>.from(
      response,
    );

    final wanted = interests
        .map(
          (e) => e.trim().toLowerCase(),
    )
        .toSet();

    final parentIds = <int>{};
    final parentNames = <String>{};

    for (final row in rows) {
      if (row['parent_category_id'] != null) {
        continue;
      }

      final String name =
          row['name']?.toString().trim().toLowerCase() ?? '';

      final String code =
          row['code']?.toString().trim().toLowerCase() ?? '';

      if (wanted.contains(name) ||
          wanted.contains(code)) {
        parentIds.add(
          _toInt(
            row['id'],
          ),
        );

        if (name.isNotEmpty) {
          parentNames.add(
            name,
          );
        }
      }
    }

    final allowedIds = <int>{
      ...parentIds,
    };

    for (final row in rows) {
      final int parentId = _toInt(
        row['parent_category_id'],
      );

      if (parentIds.contains(
        parentId,
      )) {
        allowedIds.add(
          _toInt(
            row['id'],
          ),
        );
      }
    }

    return _InterestResolution(
      allowedCategoryIds: allowedIds,
      selectedParentNames: parentNames,
    );
  }

  Future<void> _attachCategories(
      List<Map<String, dynamic>> places,
      ) async {
    final placeIds = places
        .where(
          (place) => place['id'] != null,
    )
        .map(
          (place) => place['id'].toString(),
    )
        .toList();

    if (placeIds.isEmpty) {
      return;
    }

    try {
      final mappingResponse = await supabase
          .from('place_categories')
          .select(
        'place_id, category_id',
      )
          .inFilter(
        'place_id',
        placeIds,
      );

      final mappings = List<Map<String, dynamic>>.from(
        mappingResponse,
      );

      final categoryIds = mappings
          .map(
            (row) => _toInt(
          row['category_id'],
        ),
      )
          .where(
            (id) => id > 0,
      )
          .toSet();

      final categoryById =
      <int, Map<String, dynamic>>{};

      if (categoryIds.isNotEmpty) {
        final categoryResponse = await supabase
            .from('interest_categories')
            .select(
          'id, name, code',
        )
            .inFilter(
          'id',
          categoryIds.toList(),
        );

        for (final raw in categoryResponse) {
          final row = Map<String, dynamic>.from(
            raw,
          );

          categoryById[
          _toInt(
            row['id'],
          )
          ] = row;
        }
      }

      final idsByPlace = <String, List<int>>{};
      final namesByPlace = <String, List<String>>{};

      for (final mapping in mappings) {
        final String placeId =
        mapping['place_id'].toString();

        final int categoryId = _toInt(
          mapping['category_id'],
        );

        idsByPlace.putIfAbsent(
          placeId,
              () => [],
        );

        if (!idsByPlace[placeId]!.contains(
          categoryId,
        )) {
          idsByPlace[placeId]!.add(
            categoryId,
          );
        }

        final category =
        categoryById[categoryId];

        if (category == null) {
          continue;
        }

        namesByPlace.putIfAbsent(
          placeId,
              () => [],
        );

        final String name =
            category['name']?.toString().trim() ?? '';

        final String code =
            category['code']?.toString().trim() ?? '';

        if (name.isNotEmpty &&
            !namesByPlace[placeId]!.contains(name)) {
          namesByPlace[placeId]!.add(name);
        }

        if (code.isNotEmpty &&
            !namesByPlace[placeId]!.contains(code)) {
          namesByPlace[placeId]!.add(code);
        }
      }

      for (final place in places) {
        final String id = place['id'].toString();

        place['category_ids'] =
            idsByPlace[id] ?? <int>[];

        place['categories'] =
            namesByPlace[id] ?? <String>[];
      }
    } catch (e) {
      debugPrint(
        'Replacement category load failed: $e',
      );

      for (final place in places) {
        place['category_ids'] ??= <int>[];
        place['categories'] ??= <String>[];
      }
    }
  }

  bool _matchesSelectedInterest(
      Map<String, dynamic> place,
      _InterestResolution resolution,
      ) {
    final ids = _toIntList(
      place['category_ids'],
    );

    if (ids.any(
      resolution.allowedCategoryIds.contains,
    )) {
      return true;
    }

    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')} '
        '${place['name'] ?? ''} '
        '${place['description'] ?? ''}'
        .toLowerCase();

    for (final parent in resolution.selectedParentNames) {
      if (_matchesParentSemantic(
        searchable,
        parent,
      )) {
        return true;
      }
    }

    return false;
  }

  bool _matchesParentSemantic(
      String text,
      String parent,
      ) {
    final String value = text.toLowerCase();

    switch (parent.toLowerCase()) {
      case 'culture':
        return _containsAny(
          value,
          [
            'culture',
            'museum',
            'gallery',
            'religious',
            'temple',
            'mosque',
            'church',
          ],
        );

      case 'food':
        return _containsAny(
          value,
          [
            'food',
            'restaurant',
            'cafe',
            'café',
            'hawker',
            'food court',
            'food_court',
            'night market',
            'street food',
            'kopitiam',
            'dessert',
            'bakery',
            'breakfast',
            'brunch',
            'seafood',
            'local specialty',
            'ice cream',
            'drinks',
            'tea',
          ],
        );

      case 'nature':
        return _containsAny(
          value,
          [
            'nature',
            'natural',
            'beach',
            'park',
            'viewpoint',
            'botanical',
            'garden',
            'wildlife',
          ],
        );

      case 'heritage':
        return _containsAny(
          value,
          [
            'heritage',
            'historical',
            'historic',
            'monument',
            'fort',
            'heritage street',
            'temple',
            'mosque',
            'church',
            'religious',
            'clan',
            'jetty',
          ],
        );

      case 'adventure':
        return _containsAny(
          value,
          [
            'adventure',
            'hiking',
            'hike',
            'theme park',
            'water sports',
            'trail',
            'escape',
          ],
        );

      case 'shopping':
        return _containsAny(
          value,
          [
            'shopping',
            'mall',
            'marketplace',
            'outlet',
          ],
        );

      default:
        return value.contains(
          parent.toLowerCase(),
        );
    }
  }

  bool _sameDestination(
      Map<String, dynamic> place,
      ) {
    final String placeCity =
    _normalizeLocationText(
      place['city'],
    );

    final String placeState =
    _normalizeLocationText(
      place['state'],
    );

    final String placeCountry =
    _normalizeLocationText(
      place['country'],
    );

    final Set<String> scopes =
    _inferredDestinationScopes();

    if (scopes.isEmpty) {
      // Do not accidentally hide every place just because an old
      // saved trip is missing a city/state preference.
      return isEditingExisting;
    }

    for (final scope in scopes) {
      if (scope.isEmpty) {
        continue;
      }

      if (placeCity == scope ||
          placeState == scope) {
        return true;
      }

      // Support display destinations such as "Penang, Malaysia".
      if (scope.contains(',') ||
          scope.contains(' ')) {
        final List<String> parts =
        scope
            .split(RegExp(r'[,/]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        for (final part in parts) {
          if (part == placeCity ||
              part == placeState) {
            return true;
          }
        }
      }
    }

    // Never use country-only "Malaysia" as the primary match because
    // that would expose every destination in the country.
    final bool hasSpecificScope =
    scopes.any(
          (scope) =>
      scope.isNotEmpty &&
          scope != placeCountry &&
          scope != 'malaysia',
    );

    if (!hasSpecificScope &&
        isEditingExisting) {
      return true;
    }

    return false;
  }

  Set<String> _inferredDestinationScopes() {
    final Set<String> scopes =
    <String>{};

    void addValue(dynamic raw) {
      final String value =
      _normalizeLocationText(raw);

      if (value.isEmpty) {
        return;
      }

      scopes.add(value);

      // Destination display strings often look like:
      // "Penang, Malaysia" / "Kuala Lumpur, Malaysia".
      final List<String> commaParts =
      value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      if (commaParts.isNotEmpty) {
        // The first part is normally the useful destination scope.
        scopes.add(commaParts.first);
      }
    }

    addValue(
      widget.preferences['destination_city'],
    );
    addValue(
      widget.preferences['destination'],
    );
    addValue(
      widget.preferences['city'],
    );
    addValue(
      widget.preferences['destination_state'],
    );
    addValue(
      widget.preferences['state'],
    );

    // When reopening an existing saved trip, infer scope from the
    // actual places already in that trip. This makes Add Place work
    // even when Upcoming only passed a minimal preferences map.
    if (isEditingExisting) {
      for (final day in days) {
        final List<Map<String, dynamic>> stops =
        List<Map<String, dynamic>>.from(
          day['stops'] ?? const [],
        );

        for (final stop in stops) {
          addValue(stop['state']);

          // City can be useful for city-level destinations such as
          // Kuala Lumpur, but we prefer state when both exist.
          if (_normalizeLocationText(
            stop['state'],
          ).isEmpty) {
            addValue(stop['city']);
          }
        }
      }
    }

    scopes.remove('malaysia');

    return scopes;
  }

  String _normalizeLocationText(
      dynamic value,
      ) {
    return value
        ?.toString()
        .trim()
        .toLowerCase() ??
        '';
  }


  double _replacementScore(
      Map<String, dynamic> place, {
        required _ClusterCenter center,
        required bool replacingFood,
        required _InterestResolution resolution,
      }) {
    double score = 0;

    score += _toDouble(
      place['rating'],
    ) *
        8;

    score += _toInt(
      place['popularity_score'],
    ) *
        .25;

    if (place['is_featured'] == true) {
      score += 15;
    }

    if (replacingFood) {
      if (_isFoodPlace(place)) {
        score += 50;
      }
    } else if (_matchesSelectedInterest(
      place,
      resolution,
    )) {
      score += 50;
    }

    final double distance = _distanceKm(
      center.latitude,
      center.longitude,
      _toDouble(
        place['latitude'],
      ),
      _toDouble(
        place['longitude'],
      ),
    );

    score -= distance * 5;

    return score;
  }

  Map<String, dynamic> _databasePlaceToStop(
      Map<String, dynamic> place, {
        required Map<String, dynamic> oldStop,
      }) {
    return {
      'id': place['id'],
      'name': place['name'],
      'city': place['city'],
      'state': place['state'],
      'address': place['address'],
      'description': place['description'],
      'latitude': _toDouble(place['latitude']),
      'longitude': _toDouble(place['longitude']),
      'image_path': place['image_path'],
      'entry_fee': place['entry_fee'],
      'average_visit_minutes':
      _toInt(place['average_visit_minutes']),
      'rating': place['rating'],
      'besttime_venue_id': place['besttime_venue_id'],
      'place_type': place['place_type'],
      'price_tier': place['price_tier'],
      'is_featured': place['is_featured'],
      'popularity_score': place['popularity_score'],
      'external_source':
      place['external_source'] ?? 'curated',
      'external_place_id': place['external_place_id'],
      'source_type': 'database',
      'categories': place['categories'] ?? <String>[],
      'category_ids': place['category_ids'] ?? <int>[],
      'distance_km': 0.0,
      'travel_minutes': 0,
      'route_geometry': null,
      'routing_source': null,
      'transport_mode': 'drive',
      'start_time': '',
      'end_time': '',
      'item_type': oldStop['item_type'] ??
          (_isFoodPlace(place) ? 'lunch' : 'attraction'),
      'predicted_crowd_score': null,
      'predicted_crowd_level': null,
    };
  }

  // ============================================================
  // HYDRATE SAVED TRIP ROUTE DATA
  //
  // itinerary_items stores the stop/time/place relationship, but the
  // current schema does not contain the route-leg fields used by this UI.
  // Rebuild road legs without changing the saved stop order.
  // ============================================================

  Future<void> _hydrateExistingRouteData() async {
    if (!isEditingExisting ||
        days.isEmpty ||
        isRecalculating) {
      return;
    }

    if (mounted) {
      setState(() {
        isHydratingSavedTrip = true;
      });
    }

    bool needsHydration = false;

    for (final day in days) {
      final List<Map<String, dynamic>> stops =
      List<Map<String, dynamic>>.from(
        day['stops'] ?? const [],
      );

      for (int i = 1; i < stops.length; i++) {
        final stop = stops[i];

        if (_toInt(stop['travel_minutes']) <= 0 &&
            _toDouble(stop['distance_km']) <= 0 &&
            _validCoordinate(
              _toDouble(stop['latitude']),
              _toDouble(stop['longitude']),
            )) {
          needsHydration = true;
          break;
        }
      }

      if (needsHydration) {
        break;
      }
    }

    if (!needsHydration) {
      if (mounted) {
        setState(() {
          isHydratingSavedTrip = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        isRecalculating = true;
      });
    }

    try {
      final List<Map<String, dynamic>> rebuiltDays =
      itineraryEditService.deepCopyDays(days);

      for (int dayIndex = 0;
      dayIndex < rebuiltDays.length;
      dayIndex++) {
        final List<Map<String, dynamic>> stops =
        List<Map<String, dynamic>>.from(
          rebuiltDays[dayIndex]['stops'] ?? const [],
        );

        if (stops.length < 2) {
          continue;
        }

        final bool allCoordinatesValid =
        stops.every(
              (stop) => _validCoordinate(
            _toDouble(stop['latitude']),
            _toDouble(stop['longitude']),
          ),
        );

        if (!allCoordinatesValid) {
          continue;
        }

        final _ClusterCenter center =
        _currentDayCenter(stops);

        final List<Map<String, dynamic>> recalculated =
        await routeOptimizerService.recalculateOrderedRoute(
          stops: stops,
          mode: 'drive',
          originLatitude:
          center.latitude == 0 ? null : center.latitude,
          originLongitude:
          center.longitude == 0 ? null : center.longitude,
        );

        if (recalculated.isNotEmpty) {
          // First stop is the start point of the saved day.
          recalculated.first['distance_km'] = 0.0;
          recalculated.first['travel_minutes'] = 0;
          recalculated.first['route_geometry'] = null;
          recalculated.first['routing_source'] = null;
          recalculated.first['transport_mode'] = 'start';

          rebuiltDays[dayIndex]['stops'] =
              recalculated;
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        days = rebuiltDays;
      });

      Future.delayed(
        const Duration(milliseconds: 160),
        _fitMap,
      );
    } catch (e) {
      debugPrint(
        '[AIItineraryPage] saved route hydration failed: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isRecalculating = false;
          isHydratingSavedTrip = false;
        });
      }
    }
  }

  // ============================================================
  // REAL ROUTE RECALCULATION
  // ============================================================

  Future<void> _recalculateOrderedDay(
      List<Map<String, dynamic>> stops, {
        int? dayIndex,
      }) async {
    if (!mounted) {
      return;
    }

    final int targetDayIndex = dayIndex ?? selectedDayIndex;

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    setState(() {
      isRecalculating = true;
    });

    try {
      if (stops.isEmpty) {
        if (mounted && _isValidDayIndex(targetDayIndex)) {
          setState(() {
            days[targetDayIndex]['stops'] = stops;
          });
        }
        return;
      }

      final center = _currentDayCenter(
        stops,
      );

      final recalculated =
      await routeOptimizerService.recalculateOrderedRoute(
        stops: stops,
        mode: 'drive',
        originLatitude: center.latitude,
        originLongitude: center.longitude,
      );

      _recalculateVisitTimes(
        recalculated,
      );

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      setState(() {
        days[targetDayIndex]['stops'] = recalculated;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(
          const Duration(milliseconds: 120),
          _fitMap,
        );
      }
    } catch (e) {
      _message(
        'Unable to update route: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isRecalculating = false;
        });
      }
    }
  }

  // ============================================================
  // OPTIMIZATION UI
  // ============================================================

  Future<void> _showOptimizeSheet() async {
    if (currentStops.length < 2) {
      _message(
        'At least two places are required.',
      );
      return;
    }

    final RouteOptimizationMode? selectedMode =
    await showModalBottomSheet<RouteOptimizationMode>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(25),
        ),
      ),
      builder: (
          context,
          ) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              18,
              14,
              18,
              20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DEE8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 14),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Optimize Itinerary',
                    style: TextStyle(
                      color: darkBlue,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Meal timing is respected while flexible stops are optimized.',
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 10.5,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _optimizeChoiceTile(
                  mode: RouteOptimizationMode.balanced,
                  icon: Icons.balance_rounded,
                  subtitle: 'Balance travel time, distance and route quality.',
                ),
                _optimizeChoiceTile(
                  mode: RouteOptimizationMode.lessTravel,
                  icon: Icons.route_rounded,
                  subtitle: 'Prioritize shorter overall travel time and distance.',
                ),
                _optimizeChoiceTile(
                  mode: RouteOptimizationMode.lessWalking,
                  icon: Icons.directions_walk_rounded,
                  subtitle: 'Prefer geographically tighter stop sequences.',
                ),
                _optimizeChoiceTile(
                  mode: RouteOptimizationMode.publicTransport,
                  icon: Icons.directions_bus_rounded,
                  subtitle: 'Prefer public transport-friendly routing.',
                ),
                _optimizeChoiceTile(
                  mode: RouteOptimizationMode.foodTiming,
                  icon: Icons.restaurant_rounded,
                  subtitle: 'Keep meal structure while improving the route around meals.',
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedMode == null ||
        !mounted) {
      return;
    }

    await _optimizeCurrentDay(
      selectedMode,
    );
  }

  Widget _optimizeChoiceTile({
    required RouteOptimizationMode mode,
    required IconData icon,
    required String subtitle,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(
          context,
          mode,
        );
      },
      child: Container(
        margin: const EdgeInsets.only(
          bottom: 8,
        ),
        padding: const EdgeInsets.all(
          12,
        ),
        decoration: BoxDecoration(
          color: lastOptimizationMode == mode
              ? const Color(0xFFF3F8FF)
              : Colors.white,
          borderRadius: BorderRadius.circular(
            14,
          ),
          border: Border.all(
            color: lastOptimizationMode == mode
                ? primaryBlue
                : const Color(0xFFE5EAF2),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F6FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: primaryBlue,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mode.label,
                    style: const TextStyle(
                      color: darkBlue,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 9.5,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF909BB0),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _optimizeCurrentDay(
      RouteOptimizationMode mode,
      ) async {
    if (isOptimizing) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final beforeStops = _stopsForDay(targetDayIndex);

    if (beforeStops.length < 2) {
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
      lastOptimizationMode = mode;
    });

    try {
      final RouteOptimizationSummary summary =
      await routeOptimizerService
          .optimizeDayRouteWithSummary(
        stops: beforeStops,
        mode: 'drive',
        keepFirstStop: true,
        originLatitude: null,
        originLongitude: null,
        optimizationMode: mode,
        alternativeIndex: optimizeAlternativeIndex,
      );

      _recalculateVisitTimes(
        summary.stops,
      );

      if (!mounted) {
        return;
      }

      if (!_isValidDayIndex(targetDayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] =
            summary.stops;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }

        optimizeAlternativeIndex++;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(
          const Duration(milliseconds: 120),
          _fitMap,
        );
      }

      await _showOptimizationResult(
        summary,
      );
    } catch (e) {
      _message(
        'Unable to optimize route: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  Future<void> _showOptimizationResult(
      RouteOptimizationSummary summary,
      ) async {
    final int minuteDelta =
        summary.savedMinutes;

    final double distanceDelta =
        summary.savedDistanceKm;

    await showDialog<void>(
      context: context,
      builder: (
          context,
          ) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: primaryBlue,
              ),
              SizedBox(width: 8),
              Text(
                'Route Optimized',
                style: TextStyle(
                  color: darkBlue,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary.mode.label,
                style: const TextStyle(
                  color: textGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _optimizationResultRow(
                'Travel time',
                '${summary.beforeTravelMinutes} min',
                '${summary.afterTravelMinutes} min',
                minuteDelta > 0
                    ? '↓ $minuteDelta min'
                    : 'Alternative route',
              ),
              const SizedBox(height: 10),
              _optimizationResultRow(
                'Distance',
                '${summary.beforeDistanceKm.toStringAsFixed(1)} km',
                '${summary.afterDistanceKm.toStringAsFixed(1)} km',
                distanceDelta > 0
                    ? '↓ ${distanceDelta.toStringAsFixed(1)} km'
                    : 'Alternative route',
              ),
              const SizedBox(height: 12),
              const Text(
                'Press Optimize again if you want to try another feasible route.',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Done',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _optimizationResultRow(
      String title,
      String before,
      String after,
      String change,
      ) {
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(
            title,
            style: const TextStyle(
              color: darkBlue,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            '$before → $after',
            style: const TextStyle(
              color: textGrey,
              fontSize: 9.5,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            change,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Color(0xFF18A36A),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // AUTOMATIC OPTIMIZATION USED AFTER REPLACE / REMOVE
  // ============================================================

  Future<void> _autoOptimizeCurrentDay({
    bool showSuccessMessage = false,
    int? dayIndex,
  }) async {
    final int targetDayIndex = dayIndex ?? selectedDayIndex;

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    final stops = _stopsForDay(
      targetDayIndex,
    );

    if (stops.length < 2) {
      await _recalculateOrderedDay(
        stops,
        dayIndex: targetDayIndex,
      );
      return;
    }

    if (isOptimizing) {
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
    });

    try {
      final optimized =
      await routeOptimizerService.optimizeDayRoute(
        stops: stops,
        mode: 'drive',
        keepFirstStop: true,
        originLatitude: null,
        originLongitude: null,
        optimizationMode: RouteOptimizationMode.balanced,
        alternativeIndex: 0,
      );

      _recalculateVisitTimes(
        optimized,
      );

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      setState(() {
        days[targetDayIndex]['stops'] = optimized;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(
          const Duration(milliseconds: 120),
          _fitMap,
        );
      }

      if (showSuccessMessage) {
        _message(
          'Route optimized.',
        );
      }
    } catch (e) {
      debugPrint(
        'AUTO ROUTE OPTIMIZATION ERROR: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  void _recalculateVisitTimes(
      List<Map<String, dynamic>> stops,
      ) {
    int currentTime = 9 * 60;

    for (final stop in stops) {
      currentTime += _toInt(
        stop['travel_minutes'],
      );

      final int start = currentTime;

      int duration = _toInt(
        stop['visit_duration_minutes'],
      );

      if (duration <= 0) {
        duration = _toInt(
          stop['average_visit_minutes'],
        );
      }

      if (duration <= 0) {
        duration = _isFoodPlace(stop) ? 60 : 90;
      }

      final int end = start + duration;

      stop['start_time'] =
          _formatTime(start);

      stop['end_time'] =
          _formatTime(end);

      stop['visit_duration_minutes'] =
          duration;

      currentTime = end;
    }
  }

  String _displayArea(
      Map<String, dynamic> place,
      ) {
    final String areaName =
        place['area_name']?.toString().trim() ?? '';
    if (areaName.isNotEmpty) return areaName;

    final String legacyArea =
        place['area_group']?.toString().trim() ?? '';
    if (legacyArea.isNotEmpty) return legacyArea;

    final String locality =
        place['locality']?.toString().trim() ?? '';
    if (locality.isNotEmpty) return locality;

    return place['city']?.toString().trim() ?? '';
  }

  bool _isFoodPlace(
      Map<String, dynamic> place,
      ) {
    final String itemType =
        place['item_type']?.toString().toLowerCase() ?? '';

    if ([
      'breakfast',
      'lunch',
      'dinner',
      'snack',
    ].contains(itemType)) {
      return true;
    }

    final String searchable =
    '${place['place_type'] ?? ''} '
        '${_toStringList(place['categories']).join(' ')}'
        .toLowerCase();

    return _containsAny(
      searchable,
      [
        'food',
        'restaurant',
        'cafe',
        'café',
        'hawker',
        'food court',
        'food_court',
        'night market',
        'street food',
        'kopitiam',
        'dessert',
        'bakery',
        'breakfast',
        'brunch',
        'seafood',
        'local specialty',
        'ice cream',
        'drinks',
        'tea',
      ],
    );
  }

  _ClusterCenter _currentDayCenter(
      List<Map<String, dynamic>> stops,
      ) {
    double latTotal = 0;
    double lngTotal = 0;
    int count = 0;

    for (final stop in stops) {
      final double lat = _toDouble(
        stop['latitude'],
      );

      final double lng = _toDouble(
        stop['longitude'],
      );

      if (!_validCoordinate(
        lat,
        lng,
      )) {
        continue;
      }

      latTotal += lat;
      lngTotal += lng;
      count++;
    }

    if (count == 0) {
      return const _ClusterCenter(
        latitude: 0,
        longitude: 0,
      );
    }

    return _ClusterCenter(
      latitude: latTotal / count,
      longitude: lngTotal / count,
    );
  }

  double _replacementDistanceKm(
      Map<String, dynamic> place,
      _ClusterCenter center,
      ) {
    return _distanceKm(
      center.latitude,
      center.longitude,
      _toDouble(place['latitude']),
      _toDouble(place['longitude']),
    );
  }

  // ============================================================
  // DISTANCE / CATEGORY HELPERS
  // ============================================================

  double _distanceBetween(
      Map<String, dynamic> a,
      Map<String, dynamic> b,
      ) {
    return _distanceKm(
      _toDouble(a['latitude']),
      _toDouble(a['longitude']),
      _toDouble(b['latitude']),
      _toDouble(b['longitude']),
    );
  }

  double _distanceKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    if (!_validCoordinate(lat1, lon1) ||
        !_validCoordinate(lat2, lon2)) {
      return 0;
    }

    const double earthRadiusKm = 6371;

    final double dLat =
    _degreesToRadians(lat2 - lat1);

    final double dLon =
    _degreesToRadians(lon2 - lon1);

    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
            cos(_degreesToRadians(lat1)) *
                cos(_degreesToRadians(lat2)) *
                sin(dLon / 2) *
                sin(dLon / 2);

    final double c =
        2 *
            atan2(
              sqrt(a),
              sqrt(1 - a),
            );

    return earthRadiusKm * c;
  }

  double _degreesToRadians(
      double degrees,
      ) {
    return degrees * pi / 180;
  }

  bool _validCoordinate(
      double latitude,
      double longitude,
      ) {
    return latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180 &&
        !(latitude == 0 && longitude == 0);
  }

  bool _containsAny(
      String text,
      List<String> values,
      ) {
    final String lower = text.toLowerCase();

    for (final value in values) {
      if (lower.contains(
        value.toLowerCase(),
      )) {
        return true;
      }
    }

    return false;
  }

  List<int> _toIntList(
      dynamic value,
      ) {
    if (value is! List) {
      return [];
    }

    return value
        .map(_toInt)
        .where(
          (e) => e > 0,
    )
        .toList();
  }

  List<String> _toStringList(
      dynamic value,
      ) {
    if (value is! List) {
      return [];
    }

    return value
        .map(
          (e) => e.toString(),
    )
        .where(
          (e) => e.trim().isNotEmpty,
    )
        .toList();
  }

  String _formatTime(
      int totalMinutes,
      ) {
    final int hour24 =
        (totalMinutes ~/ 60) % 24;

    final int minute =
        totalMinutes % 60;

    final String period =
    hour24 >= 12 ? 'PM' : 'AM';

    int hour = hour24 % 12;

    if (hour == 0) {
      hour = 12;
    }

    return '$hour:'
        '${minute.toString().padLeft(2, '0')} '
        '$period';
  }

  // ============================================================
  // TOTAL CARD
  // ============================================================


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
                      : isEditingExisting
                      ? _saveChanges
                      : _confirmTrip,

                  icon: Icon(
                    isEditingExisting
                        ? Icons.save_rounded
                        : Icons.auto_awesome_rounded,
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
                      : Text(
                    isEditingExisting
                        ? 'Save Changes'
                        : 'Confirm Trip',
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

  Future<void> _renameDayTitle(int dayIndex) async {
    if (dayIndex < 0 || dayIndex >= days.length) return;

    final day = days[dayIndex];

    final String generated =
        day['generated_title']?.toString().trim() ??
            day['title']?.toString().trim() ??
            '';

    final String custom =
        day['custom_title']?.toString().trim() ?? '';

    // IMPORTANT:
    // Do not create/dispose a TextEditingController around showDialog here.
    // showDialog completes when Navigator.pop() starts the route dismissal,
    // but the dialog may still build during the closing animation. Disposing
    // the controller immediately can therefore produce:
    // "A TextEditingController was used after being disposed"
    // followed by cascading render/layout assertions.
    String draftTitle = custom.isNotEmpty ? custom : generated;

    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Rename this day',
            style: TextStyle(
              color: darkBlue,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: TextFormField(
            initialValue: draftTitle,
            autofocus: true,
            maxLength: 48,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. My George Town Day',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              draftTitle = value;
            },
            onFieldSubmitted: (value) {
              Navigator.of(dialogContext).pop(value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop('__USE_AI_TITLE__'),
              child: const Text('Use AI Title'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(draftTitle.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (!mounted || result == null) return;

    setState(() {
      if (result == '__USE_AI_TITLE__' || result.trim().isEmpty) {
        days[dayIndex]['custom_title'] = null;
      } else {
        days[dayIndex]['custom_title'] = result.trim();
      }
    });
  }


  // ============================================================
  // BUDGET PAGE
  // ============================================================

  void _showBudget() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BudgetPlanPage(
          destination: destination,
          budgetMin: budgetMin,
          budgetMax: budgetMax,
          days: days,
        ),
      ),
    );
  }

  // ============================================================
  // SAVE EXISTING TRIP
  // ============================================================

  Future<void> _saveChanges() async {
    if (!isEditingExisting) {
      return;
    }

    if (existingTripId.isEmpty) {
      _message(
        'Unable to save because this saved trip has no trip ID.',
      );
      return;
    }

    final int totalStops = days.fold<int>(
      0,
          (sum, day) {
        final dynamic rawStops = day['stops'];
        return sum +
            (rawStops is List ? rawStops.length : 0);
      },
    );

    if (totalStops == 0) {
      _message(
        'Your itinerary is empty.',
      );
      return;
    }

    if (supabase.auth.currentUser == null) {
      _message(
        'Please login first.',
      );
      return;
    }

    setState(() {
      isConfirming = true;
    });

    try {
      await tripService.updateExistingItinerary(
        tripId: existingTripId,
        itinerary: days,
        preferences: widget.preferences,
      );

      if (!mounted) {
        return;
      }

      _message(
        'Itinerary changes saved.',
      );

      // Return to UpcomingTripDetailPage.
      Navigator.of(context).pop(true);
    } catch (e) {
      _message(
        'Unable to save itinerary changes: $e',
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
  // CONFIRM TRIP
  // ============================================================

  Future<void> _confirmTrip() async {
    if (isEditingExisting) {
      await _saveChanges();
      return;
    }

    final int totalStops = days.fold<int>(
      0,
          (previous, day) {
        final dynamic rawStops =
        day['stops'];

        return previous +
            (rawStops is List
                ? rawStops.length
                : 0);
      },
    );

    if (totalStops == 0) {
      _message(
        'Your itinerary is empty.',
      );
      return;
    }

    if (supabase.auth.currentUser == null) {
      _message(
        'Please login first.',
      );
      return;
    }

    setState(() {
      isConfirming = true;
    });

    try {
      final insertedTrip =
      await tripService.confirmTrip(
        preferences: widget.preferences,
        itinerary: days,
      );

      debugPrint(
        'TRIP SAVED = $insertedTrip',
      );

      if (!mounted) {
        return;
      }

      final confirmedTrip =
      Map<String, dynamic>.from(
        insertedTrip as Map,
      );

      final result =
      await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => TripConfirmedPage(
            trip: confirmedTrip,
            preferences: widget.preferences,
            itinerary: days,
          ),
        ),
      );

      if (!mounted) {
        return;
      }

      // "edit" simply returns to this exact AI itinerary state.
      // No regeneration, so manual reorder/replace/transport changes remain.
      if (result == 'edit') {
        return;
      }

      // Wire "view_trip" / "home" to your app-level navigation
      // when those routes/pages are ready.
      if (result == 'view_trip') {
        _message('Trip saved. Open it from Ongoing Trips.');
      } else if (result == 'home') {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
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



class _TransportLoadingDialog extends StatelessWidget {
  const _TransportLoadingDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 22,
          vertical: 22,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
              ),
            ),
            SizedBox(width: 14),
            Flexible(
              child: Text(
                'Loading bus / ferry options…',
                style: TextStyle(
                  color: Color(0xFF07195B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransportSelection {
  final String? mode;
  final TransportRecommendationModel? recommendation;

  const _TransportSelection({
    this.mode,
    this.recommendation,
  });
}

enum _ValidationAction {
  cancel,
  proceed,
  suggestedDay,
}

class _InterestResolution {
  final Set<int> allowedCategoryIds;
  final Set<String> selectedParentNames;

  const _InterestResolution({
    required this.allowedCategoryIds,
    required this.selectedParentNames,
  });
}

class _ClusterCenter {
  final double latitude;
  final double longitude;

  const _ClusterCenter({
    required this.latitude,
    required this.longitude,
  });
}
