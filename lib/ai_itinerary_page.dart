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
import 'models/transport_location_model.dart';
import 'models/transport_multi_destination_model.dart';
import 'models/transport_route_map_model.dart';
import 'models/unified_place.dart';
import 'services/ai_transport_bridge_service.dart';
import 'services/itinerary_edit_service.dart';
import 'services/transport_multi_destination_service.dart';
import 'services/place_repository.dart';
import 'services/route_optimizer_service.dart';
import 'services/trip_service.dart';
import 'widgets/transport_multi_destination_route_details_widget.dart';

enum AIItineraryPageMode { create, editExisting }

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
  State<AIItineraryPage> createState() => _AIItineraryPageState();
}

class _AIItineraryPageState extends State<AIItineraryPage> {
  final PlaceRepository placeRepository = PlaceRepository();

  // ============================================================
  // COLORS
  // ============================================================

  static const Color darkBlue = Color(0xFF07195B);

  static const Color primaryBlue = Color(0xFF1478F2);

  static const Color textGrey = Color(0xFF7885A3);

  static const Color lightBorder = Color(0xFFE6EBF3);

  final SupabaseClient supabase = Supabase.instance.client;

  final RouteOptimizerService routeOptimizerService = RouteOptimizerService();

  final ItineraryEditService itineraryEditService = ItineraryEditService();

  final AITransportBridgeService aiTransportBridgeService =
      AITransportBridgeService();

  /// Friend Transportation module integration.
  ///
  /// IMPORTANT:
  /// We consume the friend's service as-is. No changes are required inside
  /// TransportMultiDestinationService or the Transportation module widgets.
  final TransportMultiDestinationService transportMultiDestinationService =
      TransportMultiDestinationService();

  final TripService tripService = TripService();

  final MapController mapController = MapController();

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

  bool get _showBusyOverlay =>
      isHydratingSavedTrip ||
      isAdding ||
      isReplacing ||
      isMoving ||
      isOptimizing ||
      isRecalculating ||
      isConfirming;

  String get _busyTitle {
    if (isHydratingSavedTrip) {
      return isEditingExisting
          ? 'Loading saved itinerary...'
          : 'Applying transport preference...';
    }

    if (isConfirming) {
      return isEditingExisting
          ? 'Saving itinerary changes...'
          : 'Confirming your trip...';
    }

    if (isReplacing) {
      return 'Finding replacement places...';
    }

    if (isAdding) {
      return 'Loading places...';
    }

    if (isMoving) {
      return 'Updating itinerary...';
    }

    if (isOptimizing) {
      return 'Optimizing route...';
    }

    if (isRecalculating) {
      return 'Updating transportation...';
    }

    return 'Please wait...';
  }

  String get _busySubtitle {
    if (isHydratingSavedTrip) {
      return isEditingExisting
          ? 'Restoring routes while keeping your saved transportation choices'
          : 'Updating each route leg to match $transportPreference';
    }

    if (isConfirming) {
      return 'Saving your latest itinerary and transportation changes';
    }

    if (isReplacing) {
      return 'Checking nearby alternatives and itinerary fit';
    }

    if (isAdding) {
      return 'Loading database and live nearby places';
    }

    if (isMoving) {
      return 'Recalculating the affected day routes';
    }

    if (isOptimizing) {
      return 'Reordering stops, then choosing walking / public transport / driving for each leg';
    }

    if (isRecalculating) {
      return 'Choosing the most sensible transport for each itinerary leg';
    }

    return 'Updating your itinerary';
  }

  final List<List<Map<String, dynamic>>> _history = [];
  static const int _historyLimit = 20;

  // Repeated Optimize presses can cycle through alternative
  // feasible routes instead of returning the exact same order.
  int optimizeAlternativeIndex = 0;

  RouteOptimizationMode lastOptimizationMode = RouteOptimizationMode.balanced;

  // Smart transport thresholds.
  //
  // A short leg should not become Drive just because the route-order
  // optimizer itself uses driving metrics for permutation scoring.
  static const double _comfortableWalkKm = 1.20;
  static const double _maximumSmartWalkKm = 1.80;
  static const int _maximumSmartWalkMinutes = 25;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    days = widget.itinerary.map((day) {
      final copied = Map<String, dynamic>.from(day);

      copied['stops'] = List<Map<String, dynamic>>.from(
        ((day['stops'] ?? []) as List).map(
          (stop) => Map<String, dynamic>.from(stop),
        ),
      );

      return copied;
    }).toList();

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
    // When editing an existing trip, hydrate only missing route-leg data.
    // IMPORTANT: preserve any transportation already present in the loaded
    // itinerary (Walking / Public Transport / Ferry / Cycling / Drive).
    // Never rebuild the whole saved trip as Drive.
    if (isEditingExisting) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _hydrateExistingRouteData(),
      );
    } else {
      // A newly generated itinerary may contain planner route legs that were
      // calculated with driving metrics. Rebuild those incoming legs once
      // using the user's explicit Transport Preference before presenting the
      // final itinerary.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _applyCreateTransportPreference(),
      );
    }
  }

  // ============================================================
  // PREFERENCES
  // ============================================================

  String get destination => widget.preferences['destination']?.toString() ?? '';

  String get city => widget.preferences['city']?.toString() ?? '';

  String get state => widget.preferences['state']?.toString() ?? '';

  String get travelStyle =>
      widget.preferences['travel_style']?.toString() ?? '';

  String get transportPreference =>
      widget.preferences['transport_preference']?.toString() ??
      'Smart / Recommended';

  int get durationDays => _toInt(widget.preferences['duration_days']);

  double get budgetMin => _toDouble(widget.preferences['budget_min']);

  double get budgetMax => _toDouble(widget.preferences['budget_max']);

  List<String> get interests {
    final raw = widget.preferences['interests'];

    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }

    return [];
  }

  Map<String, dynamic>? get currentDay {
    if (days.isEmpty) {
      return null;
    }

    if (selectedDayIndex >= days.length) {
      selectedDayIndex = days.length - 1;
    }

    return days[selectedDayIndex];
  }

  List<Map<String, dynamic>> get currentStops {
    if (currentDay == null) {
      return [];
    }

    return List<Map<String, dynamic>>.from(currentDay!['stops'] ?? []);
  }

  List<Map<String, dynamic>> _stopsForDay(int dayIndex) {
    if (dayIndex < 0 || dayIndex >= days.length) {
      return [];
    }

    return List<Map<String, dynamic>>.from(
      days[dayIndex]['stops'] ?? [],
    ).map((stop) => Map<String, dynamic>.from(stop)).toList();
  }

  bool _isValidDayIndex(int dayIndex) {
    return dayIndex >= 0 && dayIndex < days.length;
  }

  bool get isEditingExisting => widget.mode == AIItineraryPageMode.editExisting;

  String get existingTripId => widget.tripId?.trim() ?? '';

  // ============================================================
  // TOTALS
  // ============================================================

  double get totalAttractionCost {
    double value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(day['stops'] ?? []);

      for (final stop in stops) {
        value += _toDouble(stop['entry_fee']);
      }
    }

    return value;
  }

  double get totalTransportCost {
    double value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(day['stops'] ?? []);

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
      final stops = List<Map<String, dynamic>>.from(day['stops'] ?? []);

      for (final stop in stops) {
        value += _toDouble(stop['distance_km']);
      }
    }

    return value;
  }

  int get totalTravelMinutes {
    int value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(day['stops'] ?? []);

      for (final stop in stops) {
        value += _toInt(stop['travel_minutes']);
      }
    }

    return value;
  }

  int get totalVisitMinutes {
    int value = 0;

    for (final day in days) {
      final stops = List<Map<String, dynamic>>.from(day['stops'] ?? []);

      for (final stop in stops) {
        value += _toInt(stop['average_visit_minutes']);
      }
    }

    return value;
  }

  String get formattedTotalTime {
    final int total = totalVisitMinutes + totalTravelMinutes;

    final int hours = total ~/ 60;

    final int minutes = total % 60;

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
                    physics: const BouncingScrollPhysics(),

                    padding: const EdgeInsets.fromLTRB(15, 10, 15, 22),

                    child: Column(
                      children: [
                        _buildHeader(),

                        const SizedBox(height: 16),

                        _buildDayTabs(),

                        const SizedBox(height: 14),

                        if (days.isNotEmpty) _buildDayCard(),

                        if (days.isNotEmpty) ...[const SizedBox(height: 13)],
                      ],
                    ),
                  ),
                ),

                _buildBottomBar(),
              ],
            ),
          ),

          if (_showBusyOverlay)
            Positioned.fill(
              child: Container(
                color: Colors.white.withOpacity(.88),
                alignment: Alignment.center,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 34),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: lightBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.08),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Column(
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
                      SizedBox(height: 13),
                      Text(
                        _busyTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: darkBlue,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        _busySubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textGrey, fontSize: 10.5),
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
          Positioned(left: 0, top: 10, child: _buildBackButton()),

          Positioned(
            left: 55,
            right: 108,
            top: 6,
            child: Column(
              children: [
                Text(
                  isEditingExisting ? 'Edit Itinerary' : 'Your AI Itinerary',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  [destination, '$durationDays Days', travelStyle].join(' • '),

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: 0,
            top: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: lightBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('✨'),
                      const SizedBox(width: 5),
                      Text(
                        isEditingExisting ? 'Saved Trip' : 'Step 2 of 2',
                        style: const TextStyle(
                          color: primaryBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 9),

                Row(
                  children: [
                    _stepLine(),
                    const SizedBox(width: 4),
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
      shadowColor: Colors.black.withOpacity(.10),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.pop(context),
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(Icons.arrow_back_rounded, color: darkBlue, size: 27),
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
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }

  // ============================================================
  // PREFERENCE SUMMARY
  // ============================================================

  Widget _buildPreferenceSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBFD),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDF1F5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _summaryItem(
              title: 'Destination',
              value: destination,
              icon: Icons.location_on_rounded,
              color: const Color(0xFFFF4F85),
              background: const Color(0xFFFFF0F5),
            ),
          ),

          const SizedBox(width: 6),

          Expanded(
            child: _summaryItem(
              title: 'Interests',
              value: interests.join(', '),
              icon: Icons.favorite_rounded,
              color: const Color(0xFF9257EB),
              background: const Color(0xFFF7F0FF),
            ),
          ),

          const SizedBox(width: 6),

          Expanded(
            child: _summaryItem(
              title: 'Budget',
              value:
                  'RM${budgetMin.toStringAsFixed(0)}–RM${budgetMax.toStringAsFixed(0)}',
              icon: Icons.account_balance_wallet_rounded,
              color: const Color(0xFF35B945),
              background: const Color(0xFFF1FAEF),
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
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 21),
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: darkBlue,
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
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
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final bool selected = index == selectedDayIndex;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedDayIndex = index;

                selectedStopIndex = null;
              });

              Future.delayed(const Duration(milliseconds: 150), _fitMap);
            },

            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),

              width: 145,

              alignment: Alignment.center,

              decoration: BoxDecoration(
                color: selected ? const Color(0xFFF6FAFF) : Colors.white,

                borderRadius: BorderRadius.circular(25),

                border: Border.all(
                  color: selected ? primaryBlue : lightBorder,

                  width: selected ? 1.6 : 1,
                ),
              ),

              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: selected ? primaryBlue : const Color(0xFFA2ADC2),
                  ),

                  const SizedBox(width: 7),

                  Text(
                    'Day ${index + 1}',
                    style: TextStyle(
                      color: selected ? primaryBlue : const Color(0xFF8994AB),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
    final day = currentDay!;

    final stops = currentStops;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.fromLTRB(13, 14, 13, 16),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(22),

        border: Border.all(color: const Color(0xFFE9EDF3)),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),

      child: Column(
        children: [
          Row(
            children: [
              const Text('☀️', style: TextStyle(fontSize: 23)),

              const SizedBox(width: 8),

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
                  child: Icon(Icons.edit_rounded, size: 17, color: primaryBlue),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          _buildMap(),

          const SizedBox(height: 10),

          _buildCompactMapActions(),

          const SizedBox(height: 12),

          if (stops.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No places available for this day.'),
            )
          else
            ...List.generate(
              stops.length,
              (index) => _buildStopRow(stops[index], index),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // COMPACT MAP ACTIONS
  //
  // Proposal-critical functions stay visible directly under the map:
  // Add, Replace, Remove and Optimize.
  // Secondary editing tools remain inside More.
  // ============================================================

  Widget _buildCompactMapActions() {
    final bool hasSelection =
        selectedStopIndex != null &&
        selectedStopIndex! >= 0 &&
        selectedStopIndex! < currentStops.length;

    final bool busy =
        isReplacing || isAdding || isMoving || isOptimizing || isRecalculating;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFCFE),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE9EDF3)),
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
              onTap: _optimizeCurrentDaySafe,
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
              color: const Color(0xFF64728D),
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
    final Color displayColor = enabled ? color : const Color(0xFFB8C0CF);

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: displayColor),
            const SizedBox(height: 4),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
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
                    'More Actions',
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
                    'More itinerary editing tools for the selected place or current day.',
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 10.5,
                      height: 1.35,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                _moreActionTile(
                  icon: Icons.drive_file_move_rounded,
                  title: 'Move to another day',
                  subtitle: hasSelection
                      ? 'Move the selected place to another day.'
                      : 'Select a place first.',
                  enabled: hasSelection && days.length > 1,
                  onTap: () async {
                    Navigator.pop(context);

                    await _moveSelected();
                  },
                ),

                _moreActionTile(
                  icon: Icons.swap_vert_rounded,
                  title: 'Reorder places',
                  subtitle: 'Manually arrange places for this day.',
                  enabled: currentStops.length >= 2,
                  onTap: () async {
                    Navigator.pop(context);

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
                    Navigator.pop(context);

                    await _changeTransport();
                  },
                ),

                _moreActionTile(
                  icon: Icons.map_rounded,
                  title: 'Change Area',
                  subtitle: 'Change the preferred area for this day.',
                  enabled: true,
                  onTap: () async {
                    Navigator.pop(context);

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
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      enabled: enabled,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F7FC),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: enabled ? primaryBlue : const Color(0xFFB8C0CF),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: enabled ? darkBlue : const Color(0xFFB8C0CF),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: textGrey, fontSize: 9.5, height: 1.25),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: enabled ? const Color(0xFF8792A8) : const Color(0xFFCCD2DD),
      ),
      onTap: enabled ? onTap : null,
    );
  }

  // ============================================================
  // MAP
  // ============================================================

  Widget _buildMap() {
    final validStops = currentStops.where((stop) {
      return _toDouble(stop['latitude']) != 0 &&
          _toDouble(stop['longitude']) != 0;
    }).toList();

    if (validStops.isEmpty) {
      return Container(
        height: 215,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F8FC),
          borderRadius: BorderRadius.circular(17),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map_outlined, color: Color(0xFF99A8BE), size: 40),
            SizedBox(height: 6),
            Text(
              'Map coordinates unavailable',
              style: TextStyle(color: textGrey, fontSize: 11),
            ),
          ],
        ),
      );
    }

    final points = validStops
        .map(
          (stop) =>
              LatLng(_toDouble(stop['latitude']), _toDouble(stop['longitude'])),
        )
        .toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(17),
      child: SizedBox(
        height: 225,
        child: FlutterMap(
          mapController: mapController,

          options: MapOptions(
            initialCenter: points.first,

            initialZoom: 13,

            onMapReady: () {
              Future.delayed(const Duration(milliseconds: 200), _fitMap);
            },
          ),

          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

              userAgentPackageName: 'malaysia_go_application',
            ),

            if (_roadPolylines().isNotEmpty)
              PolylineLayer(polylines: _roadPolylines()),

            MarkerLayer(
              markers: List.generate(validStops.length, (index) {
                final stop = validStops[index];

                return Marker(
                  point: LatLng(
                    _toDouble(stop['latitude']),
                    _toDouble(stop['longitude']),
                  ),

                  width: 42,
                  height: 42,

                  child: GestureDetector(
                    onTap: () {
                      final realIndex = currentStops.indexWhere(
                        (s) => s['id'] == stop['id'],
                      );

                      if (realIndex >= 0) {
                        setState(() {
                          selectedStopIndex = realIndex;
                        });
                      }
                    },

                    child: Container(
                      alignment: Alignment.center,

                      decoration: BoxDecoration(
                        color: _markerColor(index),

                        shape: BoxShape.circle,

                        border: Border.all(color: Colors.white, width: 3),

                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(.15),
                            blurRadius: 5,
                          ),
                        ],
                      ),

                      child: Text(
                        '${index + 1}',

                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  List<Polyline> _roadPolylines() {
    final stops = currentStops;

    final List<Polyline> polylines = [];

    // route_geometry belongs to the INCOMING leg of each stop.
    // Stop 0 is the starting point, so its incoming geometry is ignored.
    for (int index = 1; index < stops.length; index++) {
      final points = _decodeRouteGeometry(stops[index]['route_geometry']);

      if (points.length < 2) {
        continue;
      }

      polylines.add(
        Polyline(points: points, strokeWidth: 4, color: primaryBlue),
      );
    }

    return polylines;
  }

  List<LatLng> _decodeRouteGeometry(dynamic geometry) {
    if (geometry == null) {
      return [];
    }

    dynamic raw = geometry;

    // Supabase or local state may sometimes hold JSON as a string.
    if (raw is String) {
      final value = raw.trim();

      if (value.isEmpty) {
        return [];
      }

      try {
        raw = jsonDecode(value);
      } catch (_) {
        return [];
      }
    }

    if (raw is! Map) {
      return [];
    }

    final map = Map<String, dynamic>.from(raw);

    final String type = map['type']?.toString() ?? '';

    final dynamic coordinates = map['coordinates'];

    final List<LatLng> result = [];

    if (type == 'LineString' && coordinates is List) {
      for (final coordinate in coordinates) {
        final point = _geoJsonCoordinateToLatLng(coordinate);

        if (point != null) {
          result.add(point);
        }
      }

      return result;
    }

    if (type == 'MultiLineString' && coordinates is List) {
      for (final line in coordinates) {
        if (line is! List) {
          continue;
        }

        for (final coordinate in line) {
          final point = _geoJsonCoordinateToLatLng(coordinate);

          if (point != null) {
            if (result.isNotEmpty &&
                result.last.latitude == point.latitude &&
                result.last.longitude == point.longitude) {
              continue;
            }

            result.add(point);
          }
        }
      }

      return result;
    }

    // Defensive fallback if a provider wraps coordinates more deeply.
    _collectGeoJsonCoordinates(coordinates, result);

    return result;
  }

  LatLng? _geoJsonCoordinateToLatLng(dynamic raw) {
    if (raw is! List || raw.length < 2) {
      return null;
    }

    final double longitude = _toDouble(raw[0]);

    final double latitude = _toDouble(raw[1]);

    if (!_validCoordinate(latitude, longitude)) {
      return null;
    }

    // GeoJSON is [longitude, latitude].
    return LatLng(latitude, longitude);
  }

  void _collectGeoJsonCoordinates(dynamic raw, List<LatLng> output) {
    if (raw is! List) {
      return;
    }

    final point = _geoJsonCoordinateToLatLng(raw);

    if (point != null) {
      if (output.isEmpty ||
          output.last.latitude != point.latitude ||
          output.last.longitude != point.longitude) {
        output.add(point);
      }

      return;
    }

    for (final child in raw) {
      _collectGeoJsonCoordinates(child, output);
    }
  }

  void _fitMap() {
    final points = currentStops
        .where(
          (stop) =>
              _toDouble(stop['latitude']) != 0 &&
              _toDouble(stop['longitude']) != 0,
        )
        .map(
          (stop) =>
              LatLng(_toDouble(stop['latitude']), _toDouble(stop['longitude'])),
        )
        .toList();

    if (points.isEmpty) {
      return;
    }

    if (points.length == 1) {
      mapController.move(points.first, 14);

      return;
    }

    mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),

        padding: const EdgeInsets.all(38),
      ),
    );
  }

  // ============================================================
  // STOP ROW
  // ============================================================

  Widget _buildStopRow(Map<String, dynamic> stop, int index) {
    final bool selected = selectedStopIndex == index;

    final String start = stop['start_time']?.toString() ?? '';

    final String end = stop['end_time']?.toString() ?? '';

    return GestureDetector(
      onTap: () async {
        setState(() {
          selectedStopIndex = index;
        });

        await _showPlaceDetailSheet(stop: stop, stopIndex: index);
      },

      child: Container(
        margin: const EdgeInsets.only(bottom: 8),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            SizedBox(
              width: 50,

              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,

                    alignment: Alignment.center,

                    decoration: BoxDecoration(
                      color: _markerColor(index).withOpacity(.14),

                      shape: BoxShape.circle,
                    ),

                    child: Text(
                      '${index + 1}',

                      style: TextStyle(
                        color: _markerColor(index),

                        fontSize: 18,

                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),

                  if (index < currentStops.length - 1)
                    Container(
                      width: 2,
                      height: 57,

                      margin: const EdgeInsets.symmetric(vertical: 4),

                      color: const Color(0xFFD9DEEA),
                    ),
                ],
              ),
            ),

            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),

                padding: const EdgeInsets.fromLTRB(12, 10, 9, 10),

                decoration: BoxDecoration(
                  color: selected ? const Color(0xFFF7FBFF) : Colors.white,

                  borderRadius: BorderRadius.circular(14),

                  border: Border.all(
                    color: selected ? primaryBlue : const Color(0xFFE8EDF3),

                    width: selected ? 1.4 : 1,
                  ),
                ),

                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Text(
                            stop['name']?.toString() ?? '',

                            maxLines: 1,

                            overflow: TextOverflow.ellipsis,

                            style: const TextStyle(
                              color: darkBlue,

                              fontSize: 13.5,

                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                color: Color(0xFFA2ADC1),
                                size: 14,
                              ),

                              const SizedBox(width: 5),

                              Expanded(
                                child: Text(
                                  '$start – $end',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                  style: const TextStyle(
                                    color: textGrey,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 5),

                          Row(
                            children: [
                              Icon(
                                _transportIconForStop(stop, index),
                                color: const Color(0xFFA2ADC1),
                                size: 14,
                              ),

                              const SizedBox(width: 5),

                              Expanded(
                                child: Text(
                                  _buildTravelText(stop),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                  style: const TextStyle(
                                    color: textGrey,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    _buildPickerPlaceImage(stop),

                    const SizedBox(width: 5),

                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF838EA6),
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

  String _buildTravelText(Map<String, dynamic> stop) {
    final int minutes = _toInt(stop['travel_minutes']);

    final double distance = _toDouble(stop['distance_km']);

    if (minutes <= 0 && distance <= 0) {
      return 'Start here';
    }

    final String mode = stop['transport_mode']?.toString().trim() ?? '';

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

  IconData _transportIconForStop(Map<String, dynamic> stop, int index) {
    if (index == 0) {
      return Icons.place_rounded;
    }

    return _transportIcon(
      stop['transport_mode']?.toString() ?? '',
      stop['transport_route_summary']?.toString() ?? '',
    );
  }

  IconData _transportIcon(String mode, String routeSummary) {
    final String value = '${mode.toLowerCase()} ${routeSummary.toLowerCase()}';

    if (value.contains('ferry')) {
      return Icons.directions_boat_filled_rounded;
    }

    if (value.contains('walk')) {
      return Icons.directions_walk_rounded;
    }

    if (value.contains('cycle') || value.contains('bicycle')) {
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
    final Map<String, dynamic> detail = Map<String, dynamic>.from(stop);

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
          ''')
          .eq('id', id)
          .maybeSingle();

      if (row != null) {
        detail.addAll(Map<String, dynamic>.from(row));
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

      detail['opening_hours'] = List<Map<String, dynamic>>.from(
        hours ?? const [],
      );
    } catch (e) {
      debugPrint('OPENING HOURS DETAIL LOAD ERROR = $e');
    }

    return detail;
  }

  Future<void> _openPlaceInGoogleMaps(Map<String, dynamic> place) async {
    final double lat = _toDouble(place['latitude']);
    final double lng = _toDouble(place['longitude']);

    final String name = place['name']?.toString().trim() ?? '';
    final String address = place['address']?.toString().trim() ?? '';

    final String query = lat != 0 && lng != 0
        ? '$lat,$lng'
        : [name, address].where((value) => value.isNotEmpty).join(', ');

    if (query.isEmpty) {
      _message('Map location is unavailable for this place.');
      return;
    }

    final Uri uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });

    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      _message('Could not open Google Maps.');
    }
  }

  Future<void> _navigateToPlace(Map<String, dynamic> place) async {
    final double lat = _toDouble(place['latitude']);
    final double lng = _toDouble(place['longitude']);

    final String name = place['name']?.toString().trim() ?? '';
    final String address = place['address']?.toString().trim() ?? '';

    final String destination = lat != 0 && lng != 0
        ? '$lat,$lng'
        : [name, address].where((value) => value.isNotEmpty).join(', ');

    if (destination.isEmpty) {
      _message('Navigation location is unavailable for this place.');
      return;
    }

    // No origin is supplied, so Google Maps uses the user's current location
    // when navigation starts.
    final String selectedMode =
        place['transport_mode']?.toString().trim().toLowerCase() ?? '';

    final String googleTravelMode = _isWalkingMode(selectedMode)
        ? 'walking'
        : _isCyclingMode(selectedMode)
        ? 'bicycling'
        : _isPublicTransportMode(selectedMode)
        ? 'transit'
        : 'driving';

    final Uri uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
      'trip_status': 'preparing',
      'travelmode': googleTravelMode,
    });

    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      _message('Could not start navigation.');
    }
  }

  Widget _placeDetailImage(Map<String, dynamic> detail) {
    final String imageUrl = detail['image_url']?.toString().trim() ?? '';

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
    final Map<String, dynamic> detail = await _loadPlaceDetail(stop);

    if (!mounted) return;

    final String description = detail['description']?.toString().trim() ?? '';
    final String address = detail['address']?.toString().trim() ?? '';
    final String area = _displayArea(detail);
    final String placeType = detail['place_type']?.toString().trim() ?? '';
    final String halal = detail['halal_status']?.toString().trim() ?? '';
    final String signatureDish =
        detail['signature_dish']?.toString().trim() ??
        detail['local_specialty']?.toString().trim() ??
        '';

    final dynamic rawEntryFee = detail['entry_fee'];
    final String entryFee = rawEntryFee == null
        ? 'Not provided'
        : 'RM${_toDouble(rawEntryFee).toStringAsFixed(2)}';

    final List<Map<String, dynamic>> hours = List<Map<String, dynamic>>.from(
      detail['opening_hours'] ?? const [],
    );

    final String openingHoursRaw =
        detail['opening_hours_raw']?.toString().trim() ?? '';

    final String website = detail['website']?.toString().trim() ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                      _fallbackPlaceDescription(detail),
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
                      _detailChip(Icons.payments_outlined, 'Entry $entryFee'),
                      if (halal.isNotEmpty)
                        _detailChip(
                          Icons.verified_outlined,
                          'Halal: ${_prettyValue(halal)}',
                        ),
                      if (signatureDish.isNotEmpty)
                        _detailChip(Icons.restaurant_rounded, signatureDish),
                    ],
                  ),

                  if (address.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _detailSectionTitle(Icons.location_on_outlined, 'Location'),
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
                          onPressed: () => _openPlaceInGoogleMaps(detail),
                          icon: const Icon(Icons.map_outlined, size: 17),
                          label: const Text('Google Maps'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryBlue,
                            side: const BorderSide(color: primaryBlue),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _navigateToPlace(detail),
                          icon: const Icon(Icons.navigation_rounded, size: 17),
                          label: const Text('Navigate'),
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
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
                      ...hours
                          .take(7)
                          .map(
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
                    _detailSectionTitle(Icons.language_rounded, 'Website'),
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
                      style: TextStyle(color: textGrey, fontSize: 11),
                    )
                  else
                    _incomingTransportDetailCard(stop, stopIndex),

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
                        label: const Text('View / Change Transportation'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryBlue,
                          side: const BorderSide(color: primaryBlue),
                          padding: const EdgeInsets.symmetric(vertical: 12),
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
    final String mode = stop['transport_mode']?.toString() ?? '';
    final String summary =
        stop['transport_route_summary']?.toString().trim() ?? '';
    final int minutes = _toInt(stop['travel_minutes']);
    final double distance = _toDouble(stop['distance_km']);
    final dynamic rawCost = stop['estimated_transport_cost'];

    final String costText = rawCost == null
        ? 'Fare unavailable'
        : 'Estimated fare RM${_toDouble(rawCost).toStringAsFixed(2)}';

    final String fromName = stopIndex > 0 && stopIndex - 1 < currentStops.length
        ? currentStops[stopIndex - 1]['name']?.toString() ?? ''
        : '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lightBorder),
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
              _transportIcon(mode, summary),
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
                  style: const TextStyle(color: textGrey, fontSize: 10.5),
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

  Widget _detailChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: primaryBlue),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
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

  Widget _detailSectionTitle(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: primaryBlue, size: 17),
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

  String _fallbackPlaceDescription(Map<String, dynamic> detail) {
    final String type = _prettyValue(
      detail['place_type']?.toString() ?? 'place',
    );
    final String area = _displayArea(detail);

    if (area.isNotEmpty) {
      return 'A recommended $type in $area. '
          'This stop was selected based on your trip preferences, '
          'route feasibility and nearby itinerary flow.';
    }

    return 'A recommended $type selected for your itinerary.';
  }

  String _prettyValue(String value) {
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

  String _openingHourText(Map<String, dynamic> row) {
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

    final String open = row['open_time']?.toString().trim() ?? '';
    final String close = row['close_time']?.toString().trim() ?? '';

    if (open.isEmpty && close.isEmpty) {
      return '$day • Hours unavailable';
    }

    return '$day • $open – $close'
        '${row['closes_next_day'] == true ? ' (+1 day)' : ''}';
  }

  // ============================================================
  // SUPABASE STORAGE IMAGE
  // ============================================================

  String? _getStorageImageUrl(dynamic rawPath) {
    String path = rawPath?.toString().trim() ?? '';

    if (path.isEmpty) {
      return null;
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    // Prevent:
    // place-images/place-images/penang/...
    if (path.startsWith('place-images/')) {
      path = path.substring('place-images/'.length);
    }

    return supabase.storage.from('place-images').getPublicUrl(path);
  }

  Widget _buildStorageImage(dynamic imagePath) {
    final String? imageUrl = _getStorageImageUrl(imagePath);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),

      child: SizedBox(
        width: 86,
        height: 64,

        child: imageUrl == null
            ? _imagePlaceholder()
            : Image.network(
                imageUrl,

                fit: BoxFit.cover,

                loadingBuilder: (context, child, progress) {
                  if (progress == null) {
                    return child;
                  }

                  return Container(
                    color: const Color(0xFFF1F4F8),
                    alignment: Alignment.center,
                    child: const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },

                errorBuilder: (context, error, stackTrace) {
                  debugPrint('IMAGE ERROR: $imageUrl');

                  return _imagePlaceholder();
                },
              ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFF1F4F8),

      alignment: Alignment.center,

      child: const Icon(
        Icons.image_not_supported_outlined,

        color: Color(0xFF9EABBE),
      ),
    );
  }

  // ============================================================
  // COLORS
  // ============================================================

  Color _markerColor(int index) {
    const colors = [
      Color(0xFFFF5570),
      Color(0xFF9559EA),
      Color(0xFFFFA124),
      Color(0xFF39B94E),
      Color(0xFF238BF6),
    ];

    return colors[index % colors.length];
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

      child: OutlinedButton.icon(
        onPressed:
            (isRecalculating ||
                isOptimizing ||
                isReplacing ||
                isAdding ||
                isMoving)
            ? null
            : onTap,

        icon: Icon(icon, size: 18),

        label: Text(label),

        style: OutlinedButton.styleFrom(
          foregroundColor: color,

          backgroundColor: color.withOpacity(.035),

          side: BorderSide(color: color.withOpacity(.22)),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),

          textStyle: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EDITING HISTORY
  // ============================================================

  void _pushHistory() {
    _history.add(itineraryEditService.deepCopyDays(days));

    if (_history.length > _historyLimit) {
      _history.removeAt(0);
    }
  }

  void _undoLastEdit() {
    if (_history.isEmpty) {
      _message('Nothing to undo yet.');
      return;
    }

    final previous = _history.removeLast();

    setState(() {
      days = itineraryEditService.deepCopyDays(previous);
      selectedStopIndex = null;

      if (selectedDayIndex >= days.length) {
        selectedDayIndex = days.isEmpty ? 0 : days.length - 1;
      }
    });

    Future.delayed(const Duration(milliseconds: 120), _fitMap);

    _message('Last itinerary change undone.');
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
      final candidates = await _loadEditablePlaces(excludeUsed: true);

      if (!mounted) {
        return;
      }

      if (candidates.isEmpty) {
        _message('No available places were found for this destination.');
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

        final UnifiedPlace external = _pickerMapToUnifiedPlace(chosen);

        resolvedPlace = await placeRepository.saveExternalPlace(external);

        await _attachCategories([resolvedPlace]);
      }

      if (!mounted) {
        return;
      }

      final stop = _databasePlaceToNewStop(resolvedPlace);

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
        primaryLabel: validation.hasWarnings ? 'Add Anyway' : 'Add Place',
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

      await _commitAddPlace(stop: stop, dayIndex: targetDayIndex);
    } catch (e) {
      _message('Unable to add place: $e');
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

    await _recalculateOrderedDay(_stopsForDay(dayIndex), dayIndex: dayIndex);

    _message(
      'Place added to Day ${dayIndex + 1}. Route and transportation updated.',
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
        .eq('is_active', true);

    final places = List<Map<String, dynamic>>.from(response);

    await _attachCategories(places);

    final usedIds = <String>{};

    if (excludeUsed) {
      for (final day in days) {
        for (final stop in List<Map<String, dynamic>>.from(
          day['stops'] ?? [],
        )) {
          if (stop['id'] != null) {
            usedIds.add(stop['id'].toString());
          }
        }
      }
    }

    final List<Map<String, dynamic>> validCoordinatePlaces = places.where((
      place,
    ) {
      return _validCoordinate(
        _toDouble(place['latitude']),
        _toDouble(place['longitude']),
      );
    }).toList();

    final List<Map<String, dynamic>> destinationMatches = validCoordinatePlaces
        .where(_sameDestination)
        .toList();

    debugPrint(
      '[AddPlace] DB active=${places.length} '
      'validCoords=${validCoordinatePlaces.length} '
      'destinationMatches=${destinationMatches.length} '
      'destination="$destination" city="$city" state="$state" '
      'inferred=${_inferredDestinationScopes().join("|")}',
    );

    return destinationMatches.where((place) {
      if (excludeUsed &&
          place['id'] != null &&
          usedIds.contains(place['id'].toString())) {
        return false;
      }

      return true;
    }).toList();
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
              externalId == (existing['external_place_id']?.toString() ?? '')) {
            return true;
          }

          final String a = (existing['name']?.toString() ?? '')
              .trim()
              .toLowerCase();
          final String b = (candidate['name']?.toString() ?? '')
              .trim()
              .toLowerCase();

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
        values = values.where((p) => _displayArea(p) == areaFilter);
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

            final List<String> areas =
                all
                    .map(_displayArea)
                    .where((v) => v.isNotEmpty)
                    .toSet()
                    .toList()
                  ..sort();

            final List<String> types =
                all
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
                side: BorderSide(color: selected ? primaryBlue : lightBorder),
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
                    final apiResults = await placeRepository.searchPlaces(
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
                      final id = item['external_place_id']?.toString() ?? '';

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
                                itemBuilder: (_) => ['All', ...areas]
                                    .map(
                                      (v) => PopupMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                                child: _filterPill('Area: $areaFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: interestFilter,
                                onSelected: (v) =>
                                    setSheetState(() => interestFilter = v),
                                itemBuilder: (_) =>
                                    const [
                                          'All',
                                          'Food',
                                          'Culture',
                                          'Heritage',
                                          'Nature',
                                          'Adventure',
                                          'Shopping',
                                        ]
                                        .map(
                                          (v) => PopupMenuItem(
                                            value: v,
                                            child: Text(v),
                                          ),
                                        )
                                        .toList(),
                                child: _filterPill('Interest: $interestFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: typeFilter,
                                onSelected: (v) =>
                                    setSheetState(() => typeFilter = v),
                                itemBuilder: (_) => ['All', ...types.take(30)]
                                    .map(
                                      (v) => PopupMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                                child: _filterPill('Type: $typeFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: distanceFilter,
                                onSelected: (v) =>
                                    setSheetState(() => distanceFilter = v),
                                itemBuilder: (_) =>
                                    const ['Any', '< 1 km', '< 3 km', '< 5 km']
                                        .map(
                                          (v) => PopupMenuItem(
                                            value: v,
                                            child: Text(v),
                                          ),
                                        )
                                        .toList(),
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
                                                            left: 6,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: primaryBlue
                                                            .withValues(
                                                              alpha: .08,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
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
      categories:
          (place['external_categories'] is List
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
      priceTier: place['price_tier'] == null
          ? null
          : _toInt(place['price_tier']),
      entryFee: place['entry_fee'] == null
          ? null
          : _toDouble(place['entry_fee']),
      isFromDatabase: place['source_type'] != 'external',
    );
  }

  Widget _buildPickerPlaceImage(Map<String, dynamic> place) {
    final String remote = place['image_url']?.toString().trim() ?? '';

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

  Map<String, dynamic> _databasePlaceToNewStop(Map<String, dynamic> place) {
    final int visit = _toInt(place['average_visit_minutes']);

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
      'planner_priority': place['planner_priority'],
      'is_food_destination': place['is_food_destination'],
      'food_role': place['food_role'],
      'signature_dish': place['signature_dish'],
      'local_specialty': place['local_specialty'],
      'locality': place['locality'],
      'area_name': place['area_name'],
      'planning_zone': place['planning_zone'],
      'area_group': place['area_group'],
      'halal_status': place['halal_status'],
      'external_source': place['external_source'] ?? 'curated',
      'external_place_id': place['external_place_id'],
      'source_type': 'database',
      'categories': place['categories'] ?? <String>[],
      'category_ids': place['category_ids'] ?? <int>[],
      'distance_km': 0.0,
      'travel_minutes': 0,
      'route_geometry': null,
      'routing_source': null,
      'transport_mode': '',
      'start_time': '',
      'end_time': '',
      'item_type': _isFoodPlace(place) ? 'lunch' : 'attraction',
      'predicted_crowd_score': null,
      'predicted_crowd_level': null,
    };
  }

  // ============================================================
  // MOVE PLACE BETWEEN DAYS
  // ============================================================

  Future<void> _moveSelected() async {
    if (selectedStopIndex == null) {
      _message('Select a place first.');
      return;
    }

    if (days.length < 2) {
      _message('This trip only has one day.');
      return;
    }

    if (isMoving) {
      return;
    }

    final int fromDayIndex = selectedDayIndex;
    final int stopIndex = selectedStopIndex!;
    final sourceStops = _stopsForDay(fromDayIndex);

    if (stopIndex < 0 || stopIndex >= sourceStops.length) {
      return;
    }

    final stop = sourceStops[stopIndex];
    final int? toDayIndex = await _showMoveDayPicker(stop, fromDayIndex);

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
        primaryLabel: validation.hasWarnings ? 'Move Anyway' : 'Move Place',
        allowSuggestedDay: false,
      );

      if (action != _ValidationAction.proceed || !validation.canProceed) {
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

      await _recalculateOrderedDay(
        _stopsForDay(fromDayIndex),
        dayIndex: fromDayIndex,
      );

      await _recalculateOrderedDay(
        _stopsForDay(toDayIndex),
        dayIndex: toDayIndex,
      );

      _message(
        'Moved to Day ${toDayIndex + 1}. Both days kept their current order and transportation was recalculated.',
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  style: const TextStyle(color: textGrey, fontSize: 10.5),
                ),
                const SizedBox(height: 14),
                ...List.generate(days.length, (index) {
                  if (index == fromDayIndex) {
                    return const SizedBox.shrink();
                  }

                  final capacity = itineraryEditService.calculateDayCapacity(
                    days[index],
                  );

                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(context, index);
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
                }),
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

    final List<Map<String, dynamic>> stops = _stopsForDay(dayIndex);

    if (stopIndex <= 0 || stopIndex >= stops.length) {
      _message(
        'Select a place after the first stop to change its incoming transport.',
      );
      return;
    }

    final Map<String, dynamic> previous = stops[stopIndex - 1];

    final Map<String, dynamic> current = stops[stopIndex];

    if (!_hasValidStopCoordinate(previous) ||
        !_hasValidStopCoordinate(current)) {
      _message(
        'Transportation options need valid coordinates for both places.',
      );
      return;
    }

    final DateTime departureTime = _plannedDepartureDateTime(
      dayIndex: dayIndex,
      previousStop: previous,
    );

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _TransportLoadingDialog(),
    );

    await Future<void>.delayed(const Duration(milliseconds: 120));

    List<TransportRecommendationModel> recommendations =
        <TransportRecommendationModel>[];

    try {
      recommendations = await aiTransportBridgeService.getOptions(
        fromLatitude: _toDouble(previous['latitude']),
        fromLongitude: _toDouble(previous['longitude']),
        toLatitude: _toDouble(current['latitude']),
        toLongitude: _toDouble(current['longitude']),
        departureTime: departureTime,
      );
    } catch (e) {
      debugPrint('TRANSPORT OPTIONS ERROR = $e');
    }

    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }

    if (!mounted) {
      return;
    }

    if (recommendations.isEmpty) {
      _message('No transportation recommendation is available for this leg.');
      return;
    }

    final TransportLocationModel from = _stopToTransportLocation(previous);

    final TransportLocationModel to = _stopToTransportLocation(current);

    TransportRecommendationModel selected = recommendations.first;

    final String existingRecommendationId =
        (current['transport_recommendation_id'] ?? '').toString().trim();

    if (existingRecommendationId.isNotEmpty) {
      for (final TransportRecommendationModel option in recommendations) {
        if (option.id == existingRecommendationId) {
          selected = option;
          break;
        }
      }
    } else {
      final TransportRecommendationModel? recommended = aiTransportBridgeService
          .recommend(options: recommendations, preference: transportPreference);

      if (recommended != null) {
        selected = recommended;
      }
    }

    TransportRouteMapData? selectedMapData;

    try {
      selectedMapData = await transportMultiDestinationService
          .buildRecommendationMap(from: from, to: to, recommendation: selected);
    } catch (e) {
      debugPrint('INITIAL TRANSPORT MAP ERROR = $e');
    }

    if (!mounted) {
      return;
    }

    final TransportMultiDestinationLeg baseLeg = TransportMultiDestinationLeg(
      index: stopIndex - 1,
      from: from,
      to: to,
      recommendations: recommendations,
      selectedRecommendation: selected,
      selectedMapData: selectedMapData,
    );

    final _FriendTransportSelection? result =
        await _showFriendTransportSelection(
          leg: baseLeg,
          initialSelected: selected,
          initialMapData: selectedMapData,
        );

    if (result == null || !mounted) {
      return;
    }

    _pushHistory();

    aiTransportBridgeService.applyToIncomingStop(
      stop: current,
      recommendation: result.recommendation,
    );

    // This leg was explicitly chosen by the user.
    current['transport_manual_override'] = true;
    current['routing_source'] = 'transportation_module';

    if (result.mapData != null) {
      current['route_geometry'] = _transportMapDataToGeoJson(result.mapData!);
    }

    _recalculateVisitTimes(stops);

    if (!mounted || !_isValidDayIndex(dayIndex)) {
      return;
    }

    setState(() {
      days[dayIndex]['stops'] = stops;
    });

    Future.delayed(const Duration(milliseconds: 120), _fitMap);

    _message('Transportation updated for ${current['name'] ?? 'this stop'}.');
  }

  Future<_FriendTransportSelection?> _showFriendTransportSelection({
    required TransportMultiDestinationLeg leg,
    required TransportRecommendationModel initialSelected,
    required TransportRouteMapData? initialMapData,
  }) async {
    TransportRecommendationModel selected = initialSelected;

    TransportRouteMapData? mapData = initialMapData;

    bool loadingMap = false;

    final MapController transportMapController = MapController();

    void fitTransportRoute() {
      if (mapData == null || mapData!.allPoints.isEmpty) {
        return;
      }

      final List<LatLng> points = mapData!.allPoints
          .map((point) => LatLng(point.latitude, point.longitude))
          .toList();

      if (points.length == 1) {
        transportMapController.move(points.first, 15);
        return;
      }

      transportMapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(28),
        ),
      );
    }

    final _FriendTransportSelection?
    selection = await showModalBottomSheet<_FriendTransportSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final TransportMultiDestinationLeg displayLeg = leg.copyWith(
              selectedRecommendation: selected,
              selectedMapData: mapData,
            );

            return SizedBox(
              height: MediaQuery.sizeOf(context).height * .88,
              child: TransportMultiDestinationRouteDetailsWidget(
                leg: displayLeg,
                selected: selected,
                mapData: mapData,
                mapController: transportMapController,
                loadingMap: loadingMap,
                locating: false,
                onMapReady: () {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    fitTransportRoute();
                  });
                },
                onFitRoute: fitTransportRoute,
                onCurrentLocation: () async {
                  _message(
                    'Current-location navigation stays in the Transportation module. This planner preview focuses on the selected itinerary leg.',
                  );
                },
                onRecommendationSelected:
                    (TransportRecommendationModel recommendation) async {
                      setSheetState(() {
                        selected = recommendation;
                        loadingMap = true;
                      });

                      try {
                        final TransportRouteMapData nextMap =
                            await transportMultiDestinationService
                                .buildRecommendationMap(
                                  from: leg.from,
                                  to: leg.to,
                                  recommendation: recommendation,
                                );

                        if (!mounted) {
                          return;
                        }

                        setSheetState(() {
                          mapData = nextMap;
                        });
                      } catch (e) {
                        debugPrint('CHANGE TRANSPORT MAP ERROR = $e');
                      } finally {
                        if (mounted) {
                          setSheetState(() {
                            loadingMap = false;
                          });

                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            fitTransportRoute();
                          });
                        }
                      }
                    },
                onConfirm: () {
                  Navigator.pop(
                    sheetContext,
                    _FriendTransportSelection(
                      recommendation: selected,
                      mapData: mapData,
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );

    transportMapController.dispose();

    return selection;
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: lightBorder),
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
                child: Icon(icon, color: primaryBlue, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      style: const TextStyle(color: textGrey, fontSize: 9.5),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA8BE)),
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
          _TransportSelection(recommendation: recommendation),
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
                    style: const TextStyle(color: textGrey, fontSize: 9.5),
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
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF8792A8)),
          ],
        ),
      ),
    );
  }

  Widget _transportDriveTile() {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(context, const _TransportSelection(mode: 'drive'));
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
            Icon(Icons.directions_car_rounded, color: primaryBlue),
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
                    style: TextStyle(color: textGrey, fontSize: 9.5),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Color(0xFF8792A8)),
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

    final String dayDate = days[dayIndex]['date']?.toString().trim() ?? '';
    final DateTime? parsedDate = DateTime.tryParse(dayDate);
    if (parsedDate != null) {
      date = parsedDate;
    }

    final String rawTime = previousStop['end_time']?.toString().trim() ?? '';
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

    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  Widget _transportChoiceTile(String mode, String label, IconData icon) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.pop(context, mode);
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
            Icon(icon, color: primaryBlue),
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
    final places = await _loadEditablePlaces(excludeUsed: false);

    if (!mounted || places.isEmpty) {
      _message('No places are available for this destination.');
      return;
    }

    final Set<String> areaSet = places
        .map(_displayArea)
        .where((value) => value.trim().isNotEmpty)
        .toSet();

    final List<String> areas = areaSet.toList()..sort();

    if (areas.isEmpty) {
      _message('No area data is available for this destination.');
      return;
    }

    final String? area = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                  'Choose the preferred area for this day. You can replace places outside the selected area.',
                  style: TextStyle(
                    color: textGrey,
                    fontSize: 10.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: areas.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Color(0xFFEFF2F6)),
                    itemBuilder: (context, index) {
                      final String value = areas[index];

                      final int count = places.where((place) {
                        return _displayArea(place).trim().toLowerCase() ==
                            value.toLowerCase();
                      }).length;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF6FF),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.map_rounded,
                            color: primaryBlue,
                            size: 19,
                          ),
                        ),
                        title: Text(
                          value,
                          style: const TextStyle(
                            color: darkBlue,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          '$count available place${count == 1 ? '' : 's'}',
                          style: const TextStyle(
                            color: textGrey,
                            fontSize: 9.5,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8A96AC),
                        ),
                        onTap: () => Navigator.pop(context, value),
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

    if (area == null || !mounted) {
      return;
    }

    final int dayIndex = selectedDayIndex;
    final List<Map<String, dynamic>> stops = _stopsForDay(dayIndex);

    final List<int> outsideIndexes = <int>[];

    for (int index = 0; index < stops.length; index++) {
      final String stopArea = _displayArea(stops[index]).trim().toLowerCase();

      if (stopArea != area.trim().toLowerCase()) {
        outsideIndexes.add(index);
      }
    }

    if (outsideIndexes.isEmpty) {
      _pushHistory();

      setState(() {
        days[dayIndex]['preferred_area'] = area;
        days[dayIndex]['custom_title'] = '$area Day';
      });

      _message('Day ${dayIndex + 1} already fits $area.');
      return;
    }

    final _AreaChangeAction?
    action = await showModalBottomSheet<_AreaChangeAction>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  'Update This Day?',
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${outsideIndexes.length} place${outsideIndexes.length == 1 ? '' : 's'} '
                  'are outside $area.',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 10.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                _quickTransportChoiceTile(
                  icon: Icons.find_replace_rounded,
                  title: 'Replace Outside-Area Places',
                  subtitle:
                      'Keep the current order, but replace places that do not match $area.',
                  onTap: () {
                    Navigator.pop(
                      context,
                      _AreaChangeAction.replaceOutsidePlaces,
                    );
                  },
                ),
                const SizedBox(height: 8),
                _quickTransportChoiceTile(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Keep Current Places',
                  subtitle:
                      'Only set $area as the preferred area. Existing places stay unchanged.',
                  onTap: () {
                    Navigator.pop(context, _AreaChangeAction.keepCurrentPlaces);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (action == null || !mounted) {
      return;
    }

    if (action == _AreaChangeAction.keepCurrentPlaces) {
      _pushHistory();

      setState(() {
        days[dayIndex]['preferred_area'] = area;
        days[dayIndex]['custom_title'] = '$area Day';
      });

      _message('Preferred area changed to $area. Existing places were kept.');
      return;
    }

    setState(() {
      isReplacing = true;
      isRecalculating = true;
    });

    try {
      final List<Map<String, dynamic>> workingStops = _stopsForDay(dayIndex);

      final Set<String> usedIds = <String>{};

      for (int d = 0; d < days.length; d++) {
        final List<Map<String, dynamic>> dayStops = _stopsForDay(d);
        for (final stop in dayStops) {
          final String id = stop['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) {
            usedIds.add(id);
          }
        }
      }

      int replacedCount = 0;

      for (final int stopIndex in outsideIndexes) {
        if (stopIndex < 0 || stopIndex >= workingStops.length) {
          continue;
        }

        final Map<String, dynamic> oldStop = workingStops[stopIndex];
        final bool oldIsFood = _isFoodPlace(oldStop);

        final List<Map<String, dynamic>> candidates = places.where((place) {
          final String candidateArea = _displayArea(place).trim().toLowerCase();

          if (candidateArea != area.trim().toLowerCase()) {
            return false;
          }

          if (!_hasValidStopCoordinate(place)) {
            return false;
          }

          if (_isFoodPlace(place) != oldIsFood) {
            return false;
          }

          final String id = place['id']?.toString().trim() ?? '';

          if (id.isNotEmpty && usedIds.contains(id)) {
            return false;
          }

          return true;
        }).toList();

        if (candidates.isEmpty) {
          continue;
        }

        candidates.sort((a, b) {
          final double scoreA =
              _toDouble(a['rating']) * 10 +
              _toDouble(a['popularity_score']) +
              (a['is_featured'] == true ? 15 : 0);

          final double scoreB =
              _toDouble(b['rating']) * 10 +
              _toDouble(b['popularity_score']) +
              (b['is_featured'] == true ? 15 : 0);

          return scoreB.compareTo(scoreA);
        });

        final Map<String, dynamic> chosen = candidates.first;

        final Map<String, dynamic> replacement = _databasePlaceToStop(
          chosen,
          oldStop: oldStop,
        );

        final String oldId = oldStop['id']?.toString().trim() ?? '';
        if (oldId.isNotEmpty) {
          usedIds.remove(oldId);
        }

        final String newId = replacement['id']?.toString().trim() ?? '';
        if (newId.isNotEmpty) {
          usedIds.add(newId);
        }

        workingStops[stopIndex] = replacement;
        replacedCount++;
      }

      if (!mounted || !_isValidDayIndex(dayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[dayIndex]['preferred_area'] = area;
        days[dayIndex]['custom_title'] = '$area Day';
        days[dayIndex]['stops'] = workingStops;
        selectedStopIndex = null;
      });

      await _recalculateOrderedDay(workingStops, dayIndex: dayIndex);

      if (!mounted) {
        return;
      }

      final int unresolvedCount = outsideIndexes.length - replacedCount;

      if (replacedCount == 0) {
        _message(
          'Area changed to $area, but no suitable replacements were available.',
        );
      } else if (unresolvedCount > 0) {
        _message(
          '$replacedCount place${replacedCount == 1 ? '' : 's'} replaced for $area. '
          '$unresolvedCount place${unresolvedCount == 1 ? '' : 's'} could not be replaced.',
        );
      } else {
        _message(
          'Day ${dayIndex + 1} updated to $area. '
          '$replacedCount place${replacedCount == 1 ? '' : 's'} replaced.',
        );
      }
    } catch (e) {
      debugPrint('CHANGE AREA ERROR = $e');
      _message('Unable to update this day area: $e');
    } finally {
      if (mounted) {
        setState(() {
          isReplacing = false;
          isRecalculating = false;
        });
      }
    }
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
      builder: (context) {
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
                        icon: const Icon(Icons.calendar_month_rounded),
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
                Navigator.pop(context, _ValidationAction.cancel);
              },
              child: const Text('Cancel'),
            ),
            if (validation.canProceed)
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context, _ValidationAction.proceed);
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
        border: Border.all(color: color.withOpacity(.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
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
  // Keep the user's current stop order. Only recalculate route-leg data,
  // transportation and visit times.
  // ============================================================

  Future<void> _removeSelected() async {
    if (selectedStopIndex == null) {
      _message('Select a place first.');
      return;
    }

    if (isReplacing || isRecalculating) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final int removeIndex = selectedStopIndex!;
    final List<Map<String, dynamic>> stops = _stopsForDay(targetDayIndex);

    if (removeIndex < 0 || removeIndex >= stops.length) {
      return;
    }

    final Map<String, dynamic> removedStop = Map<String, dynamic>.from(
      stops[removeIndex],
    );

    _pushHistory();

    stops.removeAt(removeIndex);

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    setState(() {
      days[targetDayIndex]['stops'] = stops;
      selectedStopIndex = null;
    });

    await _recalculateOrderedDay(stops, dayIndex: targetDayIndex);

    if (!mounted) {
      return;
    }

    _message(
      'Place removed. Looking for a suitable replacement based on your preferences...',
    );

    await _offerSmartReplacementAfterRemoval(
      removedStop: removedStop,
      removedIndex: removeIndex,
      dayIndex: targetDayIndex,
    );
  }

  Future<void> _offerSmartReplacementAfterRemoval({
    required Map<String, dynamic> removedStop,
    required int removedIndex,
    required int dayIndex,
  }) async {
    if (!_isValidDayIndex(dayIndex)) {
      return;
    }

    setState(() {
      isReplacing = true;
    });

    try {
      final bool replacingFood = _isFoodPlace(removedStop);

      final _InterestResolution resolution = await _resolveInterestCategories();

      final dynamic response = await supabase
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
                planner_priority,
                is_food_destination,
                food_role,
                signature_dish,
                local_specialty,
                locality,
                area_name,
                planning_zone,
                area_group,
                halal_status,
                external_source,
                external_place_id,
                is_active,
                routing_enabled
              ''')
          .eq('is_active', true)
          .eq('routing_enabled', true);

      final List<Map<String, dynamic>> places = List<Map<String, dynamic>>.from(
        response,
      );

      await _attachCategories(places);

      final Set<String> usedIds = <String>{};

      for (final day in days) {
        final List<Map<String, dynamic>> dayStops =
            List<Map<String, dynamic>>.from(day['stops'] ?? const []);

        for (final stop in dayStops) {
          final String id = stop['id']?.toString().trim() ?? '';

          if (id.isNotEmpty) {
            usedIds.add(id);
          }
        }
      }

      final List<Map<String, dynamic>> currentStops = _stopsForDay(dayIndex);

      final _ClusterCenter center = currentStops.isNotEmpty
          ? _currentDayCenter(currentStops)
          : _ClusterCenter(
              latitude: _toDouble(removedStop['latitude']),
              longitude: _toDouble(removedStop['longitude']),
            );

      final List<Map<String, dynamic>> candidates = places.where((place) {
        final String id = place['id']?.toString().trim() ?? '';

        if (id.isNotEmpty && usedIds.contains(id)) {
          return false;
        }

        if (removedStop['id'] != null &&
            place['id'] != null &&
            removedStop['id'].toString() == place['id'].toString()) {
          return false;
        }

        if (!_sameDestination(place)) {
          return false;
        }

        final double lat = _toDouble(place['latitude']);
        final double lng = _toDouble(place['longitude']);

        if (!_validCoordinate(lat, lng)) {
          return false;
        }

        if (_isFoodPlace(place) != replacingFood) {
          return false;
        }

        return true;
      }).toList();

      candidates.sort(
        (a, b) =>
            _replacementScore(
              b,
              center: center,
              replacingFood: replacingFood,
              resolution: resolution,
              oldStop: removedStop,
            ).compareTo(
              _replacementScore(
                a,
                center: center,
                replacingFood: replacingFood,
                resolution: resolution,
                oldStop: removedStop,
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
          'Place removed. No suitable replacement was found, so the day was kept without it.',
        );
        return;
      }

      final bool? wantsReplacement = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          final Map<String, dynamic> top = candidates.first;
          final String area = _displayArea(top);
          final String category = _replacementCategoryText(top);

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9DEE8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: primaryBlue,
                        size: 22,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Smart Replacement Found',
                          style: TextStyle(
                            color: darkBlue,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Based on your interests, current day area, place type and nearby route, this is the best match for ${removedStop['name'] ?? 'the removed place'}.',
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7FAFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: lightBorder),
                    ),
                    child: Row(
                      children: [
                        _buildPickerPlaceImage(top),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                top['name']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: darkBlue,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  if (area.isNotEmpty) area,
                                  if (category.isNotEmpty) category,
                                ].join(' • '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: textGrey,
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(sheetContext, true),
                      icon: const Icon(Icons.find_replace_rounded),
                      label: const Text(
                        'Choose Replacement',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(sheetContext, false),
                      child: const Text(
                        'Keep Day Without Replacement',
                        style: TextStyle(
                          color: textGrey,
                          fontWeight: FontWeight.w700,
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

      if (!mounted || wantsReplacement != true) {
        _message(
          'Place removed. The current day was kept without a replacement.',
        );
        return;
      }

      final Map<String, dynamic>? chosen = await _showReplacementPicker(
        oldStop: removedStop,
        candidates: candidates,
        center: center,
        replacingFood: replacingFood,
      );

      if (chosen == null || !mounted) {
        _message('Place removed. No replacement was selected.');
        return;
      }

      final Map<String, dynamic> replacement = _databasePlaceToStop(
        chosen,
        oldStop: removedStop,
      );

      final List<Map<String, dynamic>> simulatedDays = itineraryEditService
          .deepCopyDays(days);

      final ItineraryValidationResult validation = await itineraryEditService
          .validateAddPlace(
            days: simulatedDays,
            targetDayIndex: dayIndex,
            place: replacement,
          );

      if (!mounted) {
        return;
      }

      final _ValidationAction action = await _showValidationDialog(
        title: 'Add ${replacement['name']} as replacement?',
        validation: validation,
        primaryLabel: validation.hasWarnings
            ? 'Replace Anyway'
            : 'Use Replacement',
        allowSuggestedDay: false,
      );

      if (action != _ValidationAction.proceed || !validation.canProceed) {
        _message('Place removed. Replacement was not applied.');
        return;
      }

      final List<Map<String, dynamic>> updatedStops = _stopsForDay(dayIndex);

      final int insertIndex = removedIndex.clamp(0, updatedStops.length);

      updatedStops.insert(insertIndex, replacement);

      if (!_isValidDayIndex(dayIndex)) {
        return;
      }

      setState(() {
        days[dayIndex]['stops'] = updatedStops;
        selectedStopIndex = null;
      });

      await _recalculateOrderedDay(updatedStops, dayIndex: dayIndex);

      _message(
        '${replacement['name']} was added as the smart replacement. '
        'The stop position was preserved and the route was recalculated.',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isReplacing = false;
        });
      }

      debugPrint('SMART REMOVE REPLACEMENT ERROR = $e');

      _message(
        'Place removed, but replacement suggestions could not be loaded.',
      );
    }
  }

  // ============================================================
  // REORDER
  // ============================================================

  Future<void> _reorder() async {
    final int targetDayIndex = selectedDayIndex;

    final working = List<Map<String, dynamic>>.from(
      _stopsForDay(targetDayIndex),
    );

    if (working.length < 2) {
      _message('At least two places are required.');

      return;
    }

    final result = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,

      isScrollControlled: true,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),

      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * .62,

                child: Column(
                  children: [
                    const SizedBox(height: 15),

                    Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9DEE8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),

                    const SizedBox(height: 15),

                    const Text(
                      'Reorder Places',

                      style: TextStyle(
                        color: darkBlue,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Expanded(
                      child: ReorderableListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 18),

                        itemCount: working.length,

                        onReorder: (oldIndex, newIndex) {
                          setModalState(() {
                            if (newIndex > oldIndex) {
                              newIndex--;
                            }

                            final item = working.removeAt(oldIndex);

                            working.insert(newIndex, item);
                          });
                        },

                        itemBuilder: (context, index) {
                          return Card(
                            key: ValueKey('${working[index]['id']}-$index'),

                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: _markerColor(
                                  index,
                                ).withOpacity(.14),

                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: _markerColor(index),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),

                              title: Text(
                                working[index]['name']?.toString() ?? '',
                              ),

                              trailing: const Icon(Icons.drag_handle_rounded),
                            ),
                          );
                        },
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(18),

                      child: SizedBox(
                        width: double.infinity,
                        height: 50,

                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context, working);
                          },

                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                          ),

                          child: const Text('Save Order'),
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
      days[targetDayIndex]['stops'] = result;

      if (selectedDayIndex == targetDayIndex) {
        selectedStopIndex = null;
      }
    });

    await _recalculateOrderedDay(result, dayIndex: targetDayIndex);
  }

  // ============================================================
  // REPLACE
  //
  // UX:
  // 1. User selects a stop.
  // 2. Tap Replace.
  // 3. Show nearby matching alternatives.
  // 4. USER chooses the replacement.
  // 5. Keep the current stop order and recalculate route/transport only.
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
      _message('Select a place first.');
      return;
    }

    if (isReplacing) {
      return;
    }

    final int replaceIndex = selectedStopIndex!;

    final targetStops = _stopsForDay(targetDayIndex);

    if (replaceIndex < 0 || replaceIndex >= targetStops.length) {
      return;
    }

    final Map<String, dynamic> oldStop = targetStops[replaceIndex];

    setState(() {
      isReplacing = true;
    });

    try {
      final bool replacingFood = _isFoodPlace(oldStop);

      final _InterestResolution resolution = await _resolveInterestCategories();

      final dynamic response = await supabase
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
                planner_priority,
                is_food_destination,
                food_role,
                signature_dish,
                local_specialty,
                locality,
                area_name,
                planning_zone,
                area_group,
                halal_status,
                external_source,
                external_place_id,
                is_active,
                routing_enabled
              ''')
          .eq('is_active', true)
          .eq('routing_enabled', true);

      final List<Map<String, dynamic>> places = List<Map<String, dynamic>>.from(
        response,
      );

      await _attachCategories(places);

      final Set<String> usedIds = {};

      for (final day in days) {
        final List<Map<String, dynamic>> stops =
            List<Map<String, dynamic>>.from(day['stops'] ?? []);

        for (final stop in stops) {
          if (stop['id'] != null) {
            usedIds.add(stop['id'].toString());
          }
        }
      }

      // The old stop itself is allowed to be excluded from
      // the used set because it is the one being replaced.
      if (oldStop['id'] != null) {
        usedIds.remove(oldStop['id'].toString());
      }

      final _ClusterCenter center = _currentDayCenter(targetStops);

      final List<Map<String, dynamic>> candidates = places.where((place) {
        if (place['id'] != null && usedIds.contains(place['id'].toString())) {
          return false;
        }

        // Don't show the same place as the existing stop.
        if (oldStop['id'] != null &&
            place['id'] != null &&
            oldStop['id'].toString() == place['id'].toString()) {
          return false;
        }

        if (!_sameDestination(place)) {
          return false;
        }

        final double lat = _toDouble(place['latitude']);

        final double lng = _toDouble(place['longitude']);

        if (!_validCoordinate(lat, lng)) {
          return false;
        }

        final bool candidateFood = _isFoodPlace(place);

        // Food must replace food.
        // Attraction must replace attraction.
        if (candidateFood != replacingFood) {
          return false;
        }

        // Selected interests and distance are recommendations,
        // not hard restrictions. The user is free to choose a
        // different attraction; validation will warn about impact.
        return true;
      }).toList();

      candidates.sort(
        (a, b) =>
            _replacementScore(
              b,
              center: center,
              replacingFood: replacingFood,
              resolution: resolution,
              oldStop: oldStop,
            ).compareTo(
              _replacementScore(
                a,
                center: center,
                replacingFood: replacingFood,
                resolution: resolution,
                oldStop: oldStop,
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
        _message('No nearby alternatives matching this stop were found.');
        return;
      }

      final Map<String, dynamic>? chosen = await _showReplacementPicker(
        oldStop: oldStop,
        candidates: candidates,
        center: center,
        replacingFood: replacingFood,
      );

      if (chosen == null || !mounted) {
        return;
      }

      final Map<String, dynamic> replacement = _databasePlaceToStop(
        chosen,
        oldStop: oldStop,
      );

      final simulatedDays = itineraryEditService.deepCopyDays(days);

      final simulatedStops = _stopsForDay(targetDayIndex);

      if (replaceIndex >= simulatedStops.length) {
        return;
      }

      simulatedStops.removeAt(replaceIndex);

      simulatedDays[targetDayIndex]['stops'] = simulatedStops;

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
            : 'Replace Place',
        allowSuggestedDay: false,
      );

      if (action != _ValidationAction.proceed || !validation.canProceed) {
        return;
      }

      final stops = _stopsForDay(targetDayIndex);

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

      await _recalculateOrderedDay(stops, dayIndex: targetDayIndex);

      _message(
        'Place replaced. Route and transportation updated without changing the stop order.',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          isReplacing = false;
        });
      }

      _message('Unable to load replacement places: $e');
    }
  }

  Future<Map<String, dynamic>?> _showReplacementPicker({
    required Map<String, dynamic> oldStop,
    required List<Map<String, dynamic>> candidates,
    required _ClusterCenter center,
    required bool replacingFood,
  }) async {
    final List<Map<String, dynamic>> localSource =
        List<Map<String, dynamic>>.from(candidates);

    final List<Map<String, dynamic>> externalSource = <Map<String, dynamic>>[];

    Timer? searchDebounce;
    int searchGeneration = 0;

    String query = '';
    String tab = 'Recommended';
    String areaFilter = _displayArea(oldStop).trim().isNotEmpty
        ? _displayArea(oldStop).trim()
        : 'All';
    String interestFilter = 'All';
    String typeFilter = 'All';
    String distanceFilter = 'Any';
    bool loadingExternal = false;

    bool isFood(Map<String, dynamic> p) => _isFoodPlace(p);

    double km(Map<String, dynamic> p) => _distanceKm(
      center.latitude,
      center.longitude,
      _toDouble(p['latitude']),
      _toDouble(p['longitude']),
    );

    List<Map<String, dynamic>> mergedSource() {
      final List<Map<String, dynamic>> out = <Map<String, dynamic>>[
        ...localSource,
      ];

      for (final Map<String, dynamic> candidate in externalSource) {
        final String externalId =
            candidate['external_place_id']?.toString().trim() ?? '';

        final bool duplicate = out.any((existing) {
          if (externalId.isNotEmpty &&
              externalId ==
                  (existing['external_place_id']?.toString().trim() ?? '')) {
            return true;
          }

          final String a = (existing['name']?.toString() ?? '')
              .trim()
              .toLowerCase();
          final String b = (candidate['name']?.toString() ?? '')
              .trim()
              .toLowerCase();

          return a == b && km(existing) < 0.2;
        });

        if (!duplicate) {
          out.add(candidate);
        }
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

      // Preserve replacement role unless the user explicitly searches/browses.
      // Food replaces food and attraction replaces attraction.
      values = values.where((p) => isFood(p) == replacingFood);

      if (areaFilter != 'All') {
        values = values.where(
          (p) =>
              _displayArea(p).trim().toLowerCase() ==
              areaFilter.trim().toLowerCase(),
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
            p['place_type'],
            p['name'],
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

      final List<Map<String, dynamic>> result = values.toList();

      if (tab == 'Recommended') {
        final String oldArea = _displayArea(oldStop).trim().toLowerCase();

        result.sort((a, b) {
          double score(Map<String, dynamic> p) {
            double value =
                _toDouble(p['rating']) * 10 +
                _toDouble(p['popularity_score']) +
                (p['is_featured'] == true ? 20 : 0) -
                km(p) * 2.5;

            final String area = _displayArea(p).trim().toLowerCase();

            if (oldArea.isNotEmpty && area == oldArea) {
              value += 60;
            }

            if (_sameDestination(p)) {
              value += 25;
            }

            return value;
          }

          return score(b).compareTo(score(a));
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
        Future<void> loadNearby(
          void Function(void Function()) setSheetState,
        ) async {
          if (loadingExternal || externalSource.isNotEmpty) {
            return;
          }

          setSheetState(() => loadingExternal = true);

          try {
            final List<UnifiedPlace> results = await placeRepository
                .nearbyPlaces(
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
            debugPrint('[Replace] nearby API failed: $e');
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

            final List<String> areas =
                all
                    .map(_displayArea)
                    .where((v) => v.trim().isNotEmpty)
                    .toSet()
                    .toList()
                  ..sort();

            final List<String> types =
                all
                    .map((p) => p['place_type']?.toString().trim() ?? '')
                    .where((v) => v.isNotEmpty)
                    .toSet()
                    .toList()
                  ..sort();

            // If old area is no longer available in this candidate set,
            // fall back to All so the picker does not look empty.
            if (areaFilter != 'All' && !areas.contains(areaFilter)) {
              areaFilter = 'All';
            }

            final List<Map<String, dynamic>> results = filtered();

            Widget chip(String value, String current, void Function() onTap) {
              final bool selected = value == current;

              return ChoiceChip(
                label: Text(value),
                selected: selected,
                onSelected: (_) => onTap(),
                selectedColor: primaryBlue.withValues(alpha: .12),
                side: BorderSide(color: selected ? primaryBlue : lightBorder),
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
                    final List<UnifiedPlace> apiResults = await placeRepository
                        .searchPlaces(
                          query: value.trim(),
                          biasLatitude: center.latitude,
                          biasLongitude: center.longitude,
                          includeExternal: true,
                        );

                    if (generation != searchGeneration) {
                      return;
                    }

                    final List<Map<String, dynamic>> externalMaps = apiResults
                        .where((p) => !p.isFromDatabase)
                        .map(_unifiedPlaceToPickerMap)
                        .toList();

                    for (final Map<String, dynamic> item in externalMaps) {
                      final String id =
                          item['external_place_id']?.toString() ?? '';

                      final bool exists = externalSource.any(
                        (e) =>
                            id.isNotEmpty &&
                            e['external_place_id']?.toString() == id,
                      );

                      if (!exists) {
                        externalSource.add(item);
                      }
                    }
                  } catch (e) {
                    debugPrint('[Replace] search API failed: $e');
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
                                const Text(
                                  'Choose Replacement',
                                  style: TextStyle(
                                    color: darkBlue,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Replacing ${oldStop['name'] ?? ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: textGrey,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              searchDebounce?.cancel();
                              Navigator.pop(sheetContext);
                            },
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
                          hintText: 'Search replacement place...',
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
                            'Recommended',
                            'Nearby',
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
                                itemBuilder: (_) => ['All', ...areas]
                                    .map(
                                      (v) => PopupMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                                child: _filterPill('Area: $areaFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: interestFilter,
                                onSelected: (v) =>
                                    setSheetState(() => interestFilter = v),
                                itemBuilder: (_) =>
                                    const [
                                          'All',
                                          'Food',
                                          'Culture',
                                          'Heritage',
                                          'Nature',
                                          'Adventure',
                                          'Shopping',
                                        ]
                                        .map(
                                          (v) => PopupMenuItem(
                                            value: v,
                                            child: Text(v),
                                          ),
                                        )
                                        .toList(),
                                child: _filterPill('Interest: $interestFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: typeFilter,
                                onSelected: (v) =>
                                    setSheetState(() => typeFilter = v),
                                itemBuilder: (_) => ['All', ...types.take(30)]
                                    .map(
                                      (v) => PopupMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                                child: _filterPill('Type: $typeFilter'),
                              ),
                              PopupMenuButton<String>(
                                initialValue: distanceFilter,
                                onSelected: (v) =>
                                    setSheetState(() => distanceFilter = v),
                                itemBuilder: (_) =>
                                    const ['Any', '< 1 km', '< 3 km', '< 5 km']
                                        .map(
                                          (v) => PopupMenuItem(
                                            value: v,
                                            child: Text(v),
                                          ),
                                        )
                                        .toList(),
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
                                : 'Recommended area first',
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
                                'No replacement places match these filters.',
                                style: TextStyle(color: textGrey),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                              itemCount: min(results.length, 100),
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final Map<String, dynamic> candidate =
                                    results[index];

                                final double distance = km(candidate);
                                final bool external =
                                    candidate['source_type'] == 'external';
                                final String area = _displayArea(candidate);
                                final String categoryText =
                                    _replacementCategoryText(candidate);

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
                                                            left: 6,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: primaryBlue
                                                            .withValues(
                                                              alpha: .08,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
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
                                                [
                                                  if (area.isNotEmpty) area,
                                                  if (categoryText.isNotEmpty)
                                                    categoryText,
                                                ].join(' • '),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: textGrey,
                                                  fontSize: 9.5,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${distance.toStringAsFixed(1)} km from current day area',
                                                style: const TextStyle(
                                                  color: Color(0xFF64728D),
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.swap_horiz_rounded,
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

  String _replacementCategoryText(Map<String, dynamic> place) {
    final List<String> categories = _toStringList(place['categories']);

    if (categories.isNotEmpty) {
      return categories.take(3).join(' • ');
    }

    return place['place_type']?.toString().trim() ?? '';
  }

  Future<_InterestResolution> _resolveInterestCategories() async {
    final response = await supabase
        .from('interest_categories')
        .select('id, name, code, parent_category_id, is_active')
        .eq('is_active', true);

    final rows = List<Map<String, dynamic>>.from(response);

    final wanted = interests.map((e) => e.trim().toLowerCase()).toSet();

    final parentIds = <int>{};
    final parentNames = <String>{};

    for (final row in rows) {
      if (row['parent_category_id'] != null) {
        continue;
      }

      final String name = row['name']?.toString().trim().toLowerCase() ?? '';

      final String code = row['code']?.toString().trim().toLowerCase() ?? '';

      if (wanted.contains(name) || wanted.contains(code)) {
        parentIds.add(_toInt(row['id']));

        if (name.isNotEmpty) {
          parentNames.add(name);
        }
      }
    }

    final allowedIds = <int>{...parentIds};

    for (final row in rows) {
      final int parentId = _toInt(row['parent_category_id']);

      if (parentIds.contains(parentId)) {
        allowedIds.add(_toInt(row['id']));
      }
    }

    return _InterestResolution(
      allowedCategoryIds: allowedIds,
      selectedParentNames: parentNames,
    );
  }

  Future<void> _attachCategories(List<Map<String, dynamic>> places) async {
    final placeIds = places
        .where((place) => place['id'] != null)
        .map((place) => place['id'].toString())
        .toList();

    if (placeIds.isEmpty) {
      return;
    }

    try {
      final mappingResponse = await supabase
          .from('place_categories')
          .select('place_id, category_id')
          .inFilter('place_id', placeIds);

      final mappings = List<Map<String, dynamic>>.from(mappingResponse);

      final categoryIds = mappings
          .map((row) => _toInt(row['category_id']))
          .where((id) => id > 0)
          .toSet();

      final categoryById = <int, Map<String, dynamic>>{};

      if (categoryIds.isNotEmpty) {
        final categoryResponse = await supabase
            .from('interest_categories')
            .select('id, name, code')
            .inFilter('id', categoryIds.toList());

        for (final raw in categoryResponse) {
          final row = Map<String, dynamic>.from(raw);

          categoryById[_toInt(row['id'])] = row;
        }
      }

      final idsByPlace = <String, List<int>>{};
      final namesByPlace = <String, List<String>>{};

      for (final mapping in mappings) {
        final String placeId = mapping['place_id'].toString();

        final int categoryId = _toInt(mapping['category_id']);

        idsByPlace.putIfAbsent(placeId, () => []);

        if (!idsByPlace[placeId]!.contains(categoryId)) {
          idsByPlace[placeId]!.add(categoryId);
        }

        final category = categoryById[categoryId];

        if (category == null) {
          continue;
        }

        namesByPlace.putIfAbsent(placeId, () => []);

        final String name = category['name']?.toString().trim() ?? '';

        final String code = category['code']?.toString().trim() ?? '';

        if (name.isNotEmpty && !namesByPlace[placeId]!.contains(name)) {
          namesByPlace[placeId]!.add(name);
        }

        if (code.isNotEmpty && !namesByPlace[placeId]!.contains(code)) {
          namesByPlace[placeId]!.add(code);
        }
      }

      for (final place in places) {
        final String id = place['id'].toString();

        place['category_ids'] = idsByPlace[id] ?? <int>[];

        place['categories'] = namesByPlace[id] ?? <String>[];
      }
    } catch (e) {
      debugPrint('Replacement category load failed: $e');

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
    final ids = _toIntList(place['category_ids']);

    if (ids.any(resolution.allowedCategoryIds.contains)) {
      return true;
    }

    final String searchable =
        '${place['place_type'] ?? ''} '
                '${_toStringList(place['categories']).join(' ')} '
                '${place['name'] ?? ''} '
                '${place['description'] ?? ''}'
            .toLowerCase();

    for (final parent in resolution.selectedParentNames) {
      if (_matchesParentSemantic(searchable, parent)) {
        return true;
      }
    }

    return false;
  }

  bool _matchesParentSemantic(String text, String parent) {
    final String value = text.toLowerCase();

    switch (parent.toLowerCase()) {
      case 'culture':
        return _containsAny(value, [
          'culture',
          'museum',
          'gallery',
          'religious',
          'temple',
          'mosque',
          'church',
        ]);

      case 'food':
        return _containsAny(value, [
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
        ]);

      case 'nature':
        return _containsAny(value, [
          'nature',
          'natural',
          'beach',
          'park',
          'viewpoint',
          'botanical',
          'garden',
          'wildlife',
        ]);

      case 'heritage':
        return _containsAny(value, [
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
        ]);

      case 'adventure':
        return _containsAny(value, [
          'adventure',
          'hiking',
          'hike',
          'theme park',
          'water sports',
          'trail',
          'escape',
        ]);

      case 'shopping':
        return _containsAny(value, [
          'shopping',
          'mall',
          'marketplace',
          'outlet',
        ]);

      default:
        return value.contains(parent.toLowerCase());
    }
  }

  bool _sameDestination(Map<String, dynamic> place) {
    final String placeCity = _normalizeLocationText(place['city']);

    final String placeState = _normalizeLocationText(place['state']);

    final String placeCountry = _normalizeLocationText(place['country']);

    final Set<String> scopes = _inferredDestinationScopes();

    if (scopes.isEmpty) {
      // Do not accidentally hide every place just because an old
      // saved trip is missing a city/state preference.
      return isEditingExisting;
    }

    for (final scope in scopes) {
      if (scope.isEmpty) {
        continue;
      }

      if (placeCity == scope || placeState == scope) {
        return true;
      }

      // Support display destinations such as "Penang, Malaysia".
      if (scope.contains(',') || scope.contains(' ')) {
        final List<String> parts = scope
            .split(RegExp(r'[,/]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        for (final part in parts) {
          if (part == placeCity || part == placeState) {
            return true;
          }
        }
      }
    }

    // Never use country-only "Malaysia" as the primary match because
    // that would expose every destination in the country.
    final bool hasSpecificScope = scopes.any(
      (scope) =>
          scope.isNotEmpty && scope != placeCountry && scope != 'malaysia',
    );

    if (!hasSpecificScope && isEditingExisting) {
      return true;
    }

    return false;
  }

  Set<String> _inferredDestinationScopes() {
    final Set<String> scopes = <String>{};

    void addValue(dynamic raw) {
      final String value = _normalizeLocationText(raw);

      if (value.isEmpty) {
        return;
      }

      scopes.add(value);

      // Destination display strings often look like:
      // "Penang, Malaysia" / "Kuala Lumpur, Malaysia".
      final List<String> commaParts = value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      if (commaParts.isNotEmpty) {
        // The first part is normally the useful destination scope.
        scopes.add(commaParts.first);
      }
    }

    addValue(widget.preferences['destination_city']);
    addValue(widget.preferences['destination']);
    addValue(widget.preferences['city']);
    addValue(widget.preferences['destination_state']);
    addValue(widget.preferences['state']);

    // When reopening an existing saved trip, infer scope from the
    // actual places already in that trip. This makes Add Place work
    // even when Upcoming only passed a minimal preferences map.
    if (isEditingExisting) {
      for (final day in days) {
        final List<Map<String, dynamic>> stops =
            List<Map<String, dynamic>>.from(day['stops'] ?? const []);

        for (final stop in stops) {
          addValue(stop['state']);

          // City can be useful for city-level destinations such as
          // Kuala Lumpur, but we prefer state when both exist.
          if (_normalizeLocationText(stop['state']).isEmpty) {
            addValue(stop['city']);
          }
        }
      }
    }

    scopes.remove('malaysia');

    return scopes;
  }

  String _normalizeLocationText(dynamic value) {
    return value?.toString().trim().toLowerCase() ?? '';
  }

  double _replacementScore(
    Map<String, dynamic> place, {
    required _ClusterCenter center,
    required bool replacingFood,
    required _InterestResolution resolution,
    Map<String, dynamic>? oldStop,
  }) {
    double score = 0;

    score += _toDouble(place['rating']) * 8;

    score += _toInt(place['popularity_score']) * .25;

    if (place['is_featured'] == true) {
      score += 15;
    }

    if (replacingFood) {
      if (_isFoodPlace(place)) {
        score += 50;
      }
    } else if (_matchesSelectedInterest(place, resolution)) {
      score += 50;
    }

    final String oldArea = oldStop == null
        ? ''
        : _displayArea(oldStop).trim().toLowerCase();

    final String candidateArea = _displayArea(place).trim().toLowerCase();

    if (oldArea.isNotEmpty && candidateArea == oldArea) {
      score += 45;
    }

    final String style = travelStyle.trim().toLowerCase();

    final String searchable =
        '${place['place_type'] ?? ''} '
                '${_toStringList(place['categories']).join(' ')} '
                '${place['name'] ?? ''} '
                '${place['description'] ?? ''}'
            .toLowerCase();

    if (style == 'friends' &&
        _containsAny(searchable, [
          'adventure',
          'activity',
          'night market',
          'shopping',
          'market',
          'food',
          'beach',
          'viewpoint',
        ])) {
      score += 12;
    } else if (style == 'family' &&
        _containsAny(searchable, [
          'family',
          'kids',
          'park',
          'museum',
          'garden',
          'aquarium',
          'zoo',
        ])) {
      score += 12;
    } else if (style == 'couple' &&
        _containsAny(searchable, [
          'scenic',
          'viewpoint',
          'sunset',
          'garden',
          'cafe',
          'café',
          'art',
          'heritage',
        ])) {
      score += 12;
    } else if (style == 'solo' &&
        _containsAny(searchable, [
          'museum',
          'heritage',
          'gallery',
          'market',
          'cafe',
          'viewpoint',
        ])) {
      score += 8;
    }

    final double distance = _distanceKm(
      center.latitude,
      center.longitude,
      _toDouble(place['latitude']),
      _toDouble(place['longitude']),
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
      'average_visit_minutes': _toInt(place['average_visit_minutes']),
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
      'transport_mode': '',
      'start_time': '',
      'end_time': '',
      'item_type':
          oldStop['item_type'] ??
          (_isFoodPlace(place) ? 'lunch' : 'attraction'),
      'predicted_crowd_score': null,
      'predicted_crowd_level': null,
    };
  }

  // ============================================================
  // APPLY CREATE-MODE TRANSPORT PREFERENCE
  //
  // The planner may use driving metrics to build the initial stop sequence.
  // That must not force the UI to display Drive when the user explicitly
  // selected Public Transport / Walking / Driving.
  // ============================================================

  Future<void> _applyCreateTransportPreference() async {
    if (isEditingExisting || days.isEmpty || isRecalculating) {
      return;
    }

    if (mounted) {
      setState(() {
        isHydratingSavedTrip = true;
        isRecalculating = true;
      });
    }

    try {
      final List<Map<String, dynamic>> rebuiltDays = itineraryEditService
          .deepCopyDays(days);

      for (int dayIndex = 0; dayIndex < rebuiltDays.length; dayIndex++) {
        final List<Map<String, dynamic>> stops =
            List<Map<String, dynamic>>.from(
              rebuiltDays[dayIndex]['stops'] ?? const [],
            ).map((stop) => Map<String, dynamic>.from(stop)).toList();

        if (stops.isEmpty) {
          continue;
        }

        stops.first['distance_km'] = 0.0;
        stops.first['travel_minutes'] = 0;
        stops.first['route_geometry'] = null;
        stops.first['routing_source'] = null;
        stops.first['transport_mode'] = 'start';
        stops.first['transport_route_summary'] = 'Start here';
        stops.first['estimated_transport_cost'] = 0.0;
        stops.first['transport_payload'] = null;
        stops.first['transport_recommendation_id'] = null;
        stops.first['transport_manual_override'] = false;

        for (int index = 1; index < stops.length; index++) {
          final Map<String, dynamic> previous = stops[index - 1];
          final Map<String, dynamic> current = stops[index];

          if (!_hasValidStopCoordinate(previous) ||
              !_hasValidStopCoordinate(current)) {
            continue;
          }

          // Clear planner-selected transport before resolving this new leg.
          // This prevents a pre-generated Drive value from surviving when
          // the user chose Prefer Public Transport / Prefer Walking.
          current['distance_km'] = 0.0;
          current['travel_minutes'] = 0;
          current['route_geometry'] = null;
          current['routing_source'] = null;
          current['transport_mode'] = '';
          current['transport_route_summary'] = '';
          current['estimated_transport_cost'] = null;
          current['transport_payload'] = null;
          current['transport_recommendation_id'] = null;
          current['transport_manual_override'] = false;

          await _applySmartTransportForLeg(
            dayIndex: dayIndex,
            previous: previous,
            current: current,
          );
        }

        _recalculateVisitTimes(stops);
        rebuiltDays[dayIndex]['stops'] = stops;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        days = rebuiltDays;
      });

      Future.delayed(const Duration(milliseconds: 160), _fitMap);
    } catch (e) {
      debugPrint('[AIItineraryPage] create transport preference failed: $e');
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
  // HYDRATE SAVED TRIP ROUTE DATA
  //
  // itinerary_items stores the stop/time/place relationship, but the
  // current schema does not contain the route-leg fields used by this UI.
  // Rebuild road legs without changing the saved stop order.
  // ============================================================

  Future<void> _hydrateExistingRouteData() async {
    if (!isEditingExisting || days.isEmpty || isRecalculating) {
      return;
    }

    if (mounted) {
      setState(() {
        isHydratingSavedTrip = true;
        isRecalculating = true;
      });
    }

    try {
      final List<Map<String, dynamic>> rebuiltDays = itineraryEditService
          .deepCopyDays(days);

      for (int dayIndex = 0; dayIndex < rebuiltDays.length; dayIndex++) {
        final List<Map<String, dynamic>> stops =
            List<Map<String, dynamic>>.from(
              rebuiltDays[dayIndex]['stops'] ?? const [],
            ).map((stop) => Map<String, dynamic>.from(stop)).toList();

        if (stops.isEmpty) {
          continue;
        }

        // Stop 0 is always the start of the day.
        stops.first['distance_km'] = 0.0;
        stops.first['travel_minutes'] = 0;
        stops.first['route_geometry'] = null;
        stops.first['routing_source'] = null;
        stops.first['transport_mode'] = 'start';
        stops.first['transport_route_summary'] = 'Start here';
        stops.first['estimated_transport_cost'] = 0.0;

        for (int index = 1; index < stops.length; index++) {
          final Map<String, dynamic> previous = stops[index - 1];

          final Map<String, dynamic> current = stops[index];

          if (!_hasValidStopCoordinate(previous) ||
              !_hasValidStopCoordinate(current)) {
            continue;
          }

          final String savedMode = (current['transport_mode'] ?? '')
              .toString()
              .trim()
              .toLowerCase();

          final bool alreadyHasUsefulLegData =
              _toInt(current['travel_minutes']) > 0 ||
              _toDouble(current['distance_km']) > 0 ||
              current['route_geometry'] != null;

          // CRITICAL:
          // Do NOT replace an already-saved Walking / Public Transport /
          // Ferry / Cycling selection with Drive when Edit Itinerary opens.
          if (alreadyHasUsefulLegData &&
              savedMode.isNotEmpty &&
              savedMode != 'start') {
            continue;
          }

          if (savedMode.isEmpty || savedMode == 'start') {
            await _applySmartTransportForLeg(
              dayIndex: dayIndex,
              previous: previous,
              current: current,
            );
          } else {
            await _rebuildIncomingTransportLeg(
              dayIndex: dayIndex,
              previous: previous,
              current: current,
              preferredMode: savedMode,
            );
          }
        }

        _recalculateVisitTimes(stops);
        rebuiltDays[dayIndex]['stops'] = stops;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        days = rebuiltDays;
      });

      Future.delayed(const Duration(milliseconds: 160), _fitMap);
    } catch (e) {
      debugPrint('[AIItineraryPage] saved route hydration failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          isRecalculating = false;
          isHydratingSavedTrip = false;
        });
      }
    }
  }

  bool _isPublicTransportMode(String mode) {
    final String value = mode.trim().toLowerCase();

    return value == 'public_transport' ||
        value == 'public transport' ||
        value == 'transit' ||
        value == 'bus' ||
        value == 'ferry' ||
        value.contains('public') ||
        value.contains('bus') ||
        value.contains('ferry') ||
        value.contains('transit');
  }

  bool _isWalkingMode(String mode) {
    final String value = mode.trim().toLowerCase();

    return value == 'walk' || value == 'walking' || value.contains('walk');
  }

  bool _isCyclingMode(String mode) {
    final String value = mode.trim().toLowerCase();

    return value == 'cycle' ||
        value == 'cycling' ||
        value == 'bicycle' ||
        value.contains('cycle') ||
        value.contains('bicycle');
  }

  Future<void> _rebuildIncomingTransportLeg({
    required int dayIndex,
    required Map<String, dynamic> previous,
    required Map<String, dynamic> current,
    required String preferredMode,
  }) async {
    if (!_hasValidStopCoordinate(previous) ||
        !_hasValidStopCoordinate(current)) {
      return;
    }

    final String normalizedMode = preferredMode.trim().toLowerCase();

    // Walking is cheap to rebuild directly and should never be converted
    // to Drive just because the route geometry was missing.
    if (_isWalkingMode(normalizedMode)) {
      try {
        final route = await routeOptimizerService.geoapifyService.getRoute(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          mode: 'walk',
        );

        current['distance_km'] = route.distanceKm;
        current['travel_minutes'] = route.travelMinutes;
        current['route_geometry'] = route.geometry;
        current['routing_source'] = route.routingSource;
        current['transport_mode'] = 'walk';
        current['estimated_transport_cost'] = 0.0;
        current['transport_route_summary'] = 'Walk directly';
        return;
      } catch (e) {
        debugPrint('WALK HYDRATION ERROR = $e');
      }
    }

    // Public transport / ferry / cycling should be rebuilt from the
    // Transportation module, not silently changed to Drive.
    if (_isPublicTransportMode(normalizedMode) ||
        _isCyclingMode(normalizedMode)) {
      try {
        final DateTime departureTime = _plannedDepartureDateTime(
          dayIndex: dayIndex,
          previousStop: previous,
        );

        final List<TransportRecommendationModel> options =
            await aiTransportBridgeService.getOptions(
              fromLatitude: _toDouble(previous['latitude']),
              fromLongitude: _toDouble(previous['longitude']),
              toLatitude: _toDouble(current['latitude']),
              toLongitude: _toDouble(current['longitude']),
              departureTime: departureTime,
            );

        final TransportRecommendationModel? selected =
            _pickSavedTransportRecommendation(
              current: current,
              options: options,
              preferredMode: normalizedMode,
            );

        if (selected != null) {
          aiTransportBridgeService.applyToIncomingStop(
            stop: current,
            recommendation: selected,
          );

          current['routing_source'] = 'transportation_module';

          try {
            final TransportRouteMapData mapData =
                await transportMultiDestinationService.buildRecommendationMap(
                  from: _stopToTransportLocation(previous),
                  to: _stopToTransportLocation(current),
                  recommendation: selected,
                );

            current['route_geometry'] = _transportMapDataToGeoJson(mapData);
          } catch (e) {
            debugPrint('TRANSPORT MAP HYDRATION ERROR = $e');
          }

          return;
        }
      } catch (e) {
        debugPrint('PUBLIC TRANSPORT HYDRATION ERROR = $e');
      }
    }

    // Default only when there is genuinely no saved transport mode.
    // A saved Walking/Public Transport choice never reaches this branch
    // unless its provider failed and there was no usable recommendation.
    try {
      final route = await routeOptimizerService.geoapifyService.getRoute(
        fromLatitude: _toDouble(previous['latitude']),
        fromLongitude: _toDouble(previous['longitude']),
        toLatitude: _toDouble(current['latitude']),
        toLongitude: _toDouble(current['longitude']),
        mode: 'drive',
      );

      current['distance_km'] = route.distanceKm;
      current['travel_minutes'] = route.travelMinutes;
      current['route_geometry'] = route.geometry;
      current['routing_source'] = route.routingSource;

      if (normalizedMode.isEmpty ||
          normalizedMode == 'start' ||
          normalizedMode == 'drive' ||
          normalizedMode == 'driving') {
        current['transport_mode'] = 'drive';
        current['transport_route_summary'] = 'Drive directly';
      } else {
        // Keep the user's saved label even if only the road geometry could
        // be rebuilt. This prevents Edit Itinerary from visually becoming
        // "all Drive".
        current['transport_mode'] = preferredMode;
      }
    } catch (e) {
      debugPrint('DRIVE FALLBACK HYDRATION ERROR = $e');

      if (normalizedMode.isNotEmpty && normalizedMode != 'start') {
        current['transport_mode'] = preferredMode;
      }
    }
  }

  TransportRecommendationModel? _pickSavedTransportRecommendation({
    required Map<String, dynamic> current,
    required List<TransportRecommendationModel> options,
    required String preferredMode,
  }) {
    if (options.isEmpty) {
      return null;
    }

    final String savedId = (current['transport_recommendation_id'] ?? '')
        .toString()
        .trim();

    if (savedId.isNotEmpty) {
      for (final option in options) {
        if (option.id == savedId) {
          return option;
        }
      }
    }

    final String wanted = preferredMode.trim().toLowerCase();

    for (final option in options) {
      final String searchable =
          '${option.databaseMode} '
                  '${option.title} '
                  '${option.routeSummary}'
              .toLowerCase();

      if (_isWalkingMode(wanted) && searchable.contains('walk')) {
        return option;
      }

      if (_isCyclingMode(wanted) &&
          (searchable.contains('cycle') || searchable.contains('bicycle'))) {
        return option;
      }

      if (wanted.contains('ferry') && searchable.contains('ferry')) {
        return option;
      }

      if (_isPublicTransportMode(wanted) &&
          (searchable.contains('bus') ||
              searchable.contains('public') ||
              searchable.contains('transit') ||
              searchable.contains('ferry'))) {
        return option;
      }

      if (option.databaseMode.trim().toLowerCase() == wanted) {
        return option;
      }
    }

    return aiTransportBridgeService.recommend(
          options: options,
          preference: transportPreference,
        ) ??
        options.first;
  }

  void _copySavedTransportPreferenceToStop({
    required Map<String, dynamic> source,
    required Map<String, dynamic> target,
  }) {
    const List<String> keys = <String>[
      'transport_mode',
      'transport_recommendation_id',
      'transport_route_summary',
      'transport_payload',
      'estimated_transport_cost',
      'routing_source',
    ];

    for (final String key in keys) {
      if (source.containsKey(key)) {
        target[key] = source[key];
      }
    }
  }

  Map<String, dynamic>? _findMatchingOldStop(
    List<Map<String, dynamic>> oldStops,
    Map<String, dynamic> target,
  ) {
    final String id = (target['id'] ?? '').toString().trim();

    if (id.isNotEmpty) {
      for (final oldStop in oldStops) {
        if ((oldStop['id'] ?? '').toString().trim() == id) {
          return oldStop;
        }
      }
    }

    final String externalId = (target['external_place_id'] ?? '')
        .toString()
        .trim();

    if (externalId.isNotEmpty) {
      for (final oldStop in oldStops) {
        if ((oldStop['external_place_id'] ?? '').toString().trim() ==
            externalId) {
          return oldStop;
        }
      }
    }

    final String name = (target['name'] ?? '').toString().trim().toLowerCase();

    for (final oldStop in oldStops) {
      final bool sameName =
          (oldStop['name'] ?? '').toString().trim().toLowerCase() == name;

      final bool sameCoordinate =
          (_toDouble(oldStop['latitude']) - _toDouble(target['latitude']))
                  .abs() <
              0.00001 &&
          (_toDouble(oldStop['longitude']) - _toDouble(target['longitude']))
                  .abs() <
              0.00001;

      if (sameName && sameCoordinate) {
        return oldStop;
      }
    }

    return null;
  }

  bool _recommendationLooksLikeWalking(TransportRecommendationModel option) {
    final String value =
        '${option.databaseMode} ${option.title} ${option.routeSummary}'
            .toLowerCase();

    return value.contains('walk');
  }

  bool _recommendationLooksLikePublicTransport(
    TransportRecommendationModel option,
  ) {
    final String value =
        '${option.databaseMode} ${option.title} ${option.routeSummary}'
            .toLowerCase();

    return value.contains('public') ||
        value.contains('transit') ||
        value.contains('bus') ||
        value.contains('ferry');
  }

  bool _recommendationLooksLikeDriving(TransportRecommendationModel option) {
    final String value =
        '${option.databaseMode} ${option.title} ${option.routeSummary}'
            .toLowerCase();

    return value.contains('drive') ||
        value.contains('driving') ||
        value.contains('car');
  }

  TransportRecommendationModel? _chooseSmartTransportRecommendation({
    required List<TransportRecommendationModel> options,
    required double straightLineKm,
  }) {
    if (options.isEmpty) {
      return null;
    }

    TransportRecommendationModel? walking;
    TransportRecommendationModel? driving;
    TransportRecommendationModel? publicTransport;

    for (final option in options) {
      if (walking == null && _recommendationLooksLikeWalking(option)) {
        walking = option;
      }
      if (driving == null && _recommendationLooksLikeDriving(option)) {
        driving = option;
      }
      if (publicTransport == null &&
          _recommendationLooksLikePublicTransport(option)) {
        publicTransport = option;
      }
    }

    if (_prefersDriving) {
      return driving ??
          aiTransportBridgeService.recommend(
            options: options,
            preference: transportPreference,
          ) ??
          options.first;
    }

    if (_prefersWalking) {
      return walking ??
          aiTransportBridgeService.recommend(
            options: options,
            preference: transportPreference,
          ) ??
          options.first;
    }

    if (_prefersPublicTransport) {
      if (publicTransport != null) {
        return publicTransport;
      }

      // Do not silently turn an explicit Public Transport preference into
      // Drive. If transit is unavailable, Walking is the safer fallback.
      if (walking != null) {
        return walking;
      }

      final TransportRecommendationModel? recommended = aiTransportBridgeService
          .recommend(options: options, preference: transportPreference);

      if (recommended != null &&
          !_recommendationLooksLikeDriving(recommended)) {
        return recommended;
      }

      for (final option in options) {
        if (!_recommendationLooksLikeDriving(option)) {
          return option;
        }
      }

      // No non-driving option exists at all. Return null so the route fallback
      // logic can decide what to do instead of pretending Drive is transit.
      return null;
    }

    if (_prefersLowestCost) {
      return aiTransportBridgeService.recommend(
            options: options,
            preference: transportPreference,
          ) ??
          walking ??
          publicTransport ??
          options.first;
    }

    if (walking != null && straightLineKm <= _comfortableWalkKm) {
      return walking;
    }

    if (walking != null &&
        straightLineKm <= _maximumSmartWalkKm &&
        walking.totalDurationMinutes.round() <= _maximumSmartWalkMinutes) {
      return walking;
    }

    final TransportRecommendationModel? recommended = aiTransportBridgeService
        .recommend(options: options, preference: transportPreference);

    if (recommended != null) {
      return recommended;
    }

    return publicTransport ?? options.first;
  }

  Future<void> _applySmartTransportForLeg({
    required int dayIndex,
    required Map<String, dynamic> previous,
    required Map<String, dynamic> current,
  }) async {
    if (!_hasValidStopCoordinate(previous) ||
        !_hasValidStopCoordinate(current)) {
      return;
    }

    final double straightLineKm = _distanceBetween(previous, current);

    final DateTime departureTime = _plannedDepartureDateTime(
      dayIndex: dayIndex,
      previousStop: previous,
    );

    List<TransportRecommendationModel> options =
        <TransportRecommendationModel>[];

    try {
      options = await aiTransportBridgeService.getOptions(
        fromLatitude: _toDouble(previous['latitude']),
        fromLongitude: _toDouble(previous['longitude']),
        toLatitude: _toDouble(current['latitude']),
        toLongitude: _toDouble(current['longitude']),
        departureTime: departureTime,
      );
    } catch (e) {
      debugPrint('SMART TRANSPORT OPTIONS ERROR = $e');
    }

    final TransportRecommendationModel? selected =
        _chooseSmartTransportRecommendation(
          options: options,
          straightLineKm: straightLineKm,
        );

    if (selected != null) {
      aiTransportBridgeService.applyToIncomingStop(
        stop: current,
        recommendation: selected,
      );

      current['transport_manual_override'] = false;
      current['routing_source'] = 'smart_transportation_module';

      try {
        final TransportRouteMapData mapData =
            await transportMultiDestinationService.buildRecommendationMap(
              from: _stopToTransportLocation(previous),
              to: _stopToTransportLocation(current),
              recommendation: selected,
            );

        current['route_geometry'] = _transportMapDataToGeoJson(mapData);
      } catch (e) {
        debugPrint('SMART TRANSPORT MAP ERROR = $e');
      }

      return;
    }

    if (_prefersDriving) {
      try {
        final route = await routeOptimizerService.geoapifyService.getRoute(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          mode: 'drive',
        );

        current['distance_km'] = route.distanceKm;
        current['travel_minutes'] = route.travelMinutes;
        current['route_geometry'] = route.geometry;
        current['routing_source'] = 'preferred_drive_fallback';
        current['transport_mode'] = 'drive';
        current['transport_route_summary'] = 'Drive directly';
        current['transport_payload'] = null;
        current['transport_recommendation_id'] = null;
        current['transport_manual_override'] = false;
        return;
      } catch (e) {
        debugPrint('PREFERRED DRIVE FALLBACK ERROR = $e');
      }
    }

    // Walking fallback is only used when the user did not explicitly
    // choose driving.
    if (!_prefersDriving && straightLineKm <= _maximumSmartWalkKm) {
      try {
        final route = await routeOptimizerService.geoapifyService.getRoute(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          mode: 'walk',
        );

        current['distance_km'] = route.distanceKm;
        current['travel_minutes'] = route.travelMinutes;
        current['route_geometry'] = route.geometry;
        current['routing_source'] = 'smart_walk_fallback';
        current['transport_mode'] = 'walk';
        current['transport_route_summary'] = 'Walk directly';
        current['estimated_transport_cost'] = 0.0;
        current['transport_payload'] = null;
        current['transport_recommendation_id'] = null;
        current['transport_manual_override'] = false;
        return;
      } catch (e) {
        debugPrint('SMART WALK FALLBACK ERROR = $e');
      }
    }

    // If Public Transport was explicitly requested but no transit option is
    // available, prefer a walking route over silently switching to Drive.
    if (_prefersPublicTransport) {
      try {
        final route = await routeOptimizerService.geoapifyService.getRoute(
          fromLatitude: _toDouble(previous['latitude']),
          fromLongitude: _toDouble(previous['longitude']),
          toLatitude: _toDouble(current['latitude']),
          toLongitude: _toDouble(current['longitude']),
          mode: 'walk',
        );

        current['distance_km'] = route.distanceKm;
        current['travel_minutes'] = route.travelMinutes;
        current['route_geometry'] = route.geometry;
        current['routing_source'] = 'public_transport_walk_fallback';
        current['transport_mode'] = 'walk';
        current['transport_route_summary'] =
            'Public transport unavailable for this leg • Walk directly';
        current['estimated_transport_cost'] = 0.0;
        current['transport_payload'] = null;
        current['transport_recommendation_id'] = null;
        current['transport_manual_override'] = false;
        return;
      } catch (e) {
        debugPrint('PUBLIC TRANSPORT WALK FALLBACK ERROR = $e');
      }
    }

    // Last-resort road fallback for longer legs only.
    try {
      final route = await routeOptimizerService.geoapifyService.getRoute(
        fromLatitude: _toDouble(previous['latitude']),
        fromLongitude: _toDouble(previous['longitude']),
        toLatitude: _toDouble(current['latitude']),
        toLongitude: _toDouble(current['longitude']),
        mode: 'drive',
      );

      current['distance_km'] = route.distanceKm;
      current['travel_minutes'] = route.travelMinutes;
      current['route_geometry'] = route.geometry;
      current['routing_source'] = 'drive_fallback';
      current['transport_mode'] = 'drive';
      current['transport_route_summary'] = 'Drive directly';
      current['transport_payload'] = null;
      current['transport_recommendation_id'] = null;
      current['transport_manual_override'] = false;
    } catch (e) {
      debugPrint('SMART DRIVE FALLBACK ERROR = $e');
    }
  }

  Future<void> _restoreTransportAfterRouteEdit({
    required int dayIndex,
    required List<Map<String, dynamic>> oldStops,
    required List<Map<String, dynamic>> updatedStops,
  }) async {
    if (updatedStops.isEmpty) {
      return;
    }

    // Route editing changes the INCOMING leg. Therefore a transport mode
    // previously attached to a destination must not simply be copied to its
    // new incoming leg. Recompute transport for the new A -> B relationship.
    updatedStops.first['distance_km'] = 0.0;
    updatedStops.first['travel_minutes'] = 0;
    updatedStops.first['route_geometry'] = null;
    updatedStops.first['routing_source'] = null;
    updatedStops.first['transport_mode'] = 'start';
    updatedStops.first['transport_route_summary'] = 'Start here';
    updatedStops.first['estimated_transport_cost'] = 0.0;
    updatedStops.first['transport_payload'] = null;
    updatedStops.first['transport_recommendation_id'] = null;
    updatedStops.first['transport_manual_override'] = false;

    for (int index = 1; index < updatedStops.length; index++) {
      await _applySmartTransportForLeg(
        dayIndex: dayIndex,
        previous: updatedStops[index - 1],
        current: updatedStops[index],
      );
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

      final center = _currentDayCenter(stops);

      final recalculated = await routeOptimizerService.recalculateOrderedRoute(
        stops: stops,
        mode: 'drive',
        originLatitude: center.latitude,
        originLongitude: center.longitude,
      );

      await _restoreTransportAfterRouteEdit(
        dayIndex: targetDayIndex,
        oldStops: stops,
        updatedStops: recalculated,
      );

      _recalculateVisitTimes(recalculated);

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      setState(() {
        days[targetDayIndex]['stops'] = recalculated;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }
    } catch (e) {
      _message('Unable to update route: $e');
    } finally {
      if (mounted) {
        setState(() {
          isRecalculating = false;
        });
      }
    }
  }

  // ============================================================
  // GEOGRAPHIC ROUTE OPTIMIZATION
  //
  // The visible Optimize button should produce a route that feels natural:
  // keep the first stop, go to the nearest sensible next stop, then remove
  // obvious backtracking with a lightweight 2-opt pass.
  // ============================================================

  double _straightLineDistanceBetweenStops(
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

  double _totalStraightLineRouteDistance(List<Map<String, dynamic>> stops) {
    if (stops.length < 2) {
      return 0;
    }

    double total = 0;

    for (int i = 1; i < stops.length; i++) {
      total += _straightLineDistanceBetweenStops(stops[i - 1], stops[i]);
    }

    return total;
  }

  List<Map<String, dynamic>> _nearestNeighbourOrder(
    List<Map<String, dynamic>> source,
  ) {
    if (source.length <= 2) {
      return source.map((stop) => Map<String, dynamic>.from(stop)).toList();
    }

    final List<Map<String, dynamic>> remaining = source
        .skip(1)
        .map((stop) => Map<String, dynamic>.from(stop))
        .toList();

    final List<Map<String, dynamic>> ordered = [
      Map<String, dynamic>.from(source.first),
    ];

    while (remaining.isNotEmpty) {
      final Map<String, dynamic> current = ordered.last;

      int bestIndex = 0;
      double bestDistance = double.infinity;

      for (int i = 0; i < remaining.length; i++) {
        final double distance = _straightLineDistanceBetweenStops(
          current,
          remaining[i],
        );

        if (distance < bestDistance) {
          bestDistance = distance;
          bestIndex = i;
        }
      }

      ordered.add(remaining.removeAt(bestIndex));
    }

    return ordered;
  }

  List<Map<String, dynamic>> _twoOptRefine(List<Map<String, dynamic>> source) {
    if (source.length < 4) {
      return source;
    }

    List<Map<String, dynamic>> best = source
        .map((stop) => Map<String, dynamic>.from(stop))
        .toList();

    double bestDistance = _totalStraightLineRouteDistance(best);

    bool improved = true;
    int pass = 0;

    while (improved && pass < 8) {
      improved = false;
      pass++;

      // i starts at 1 so the first stop never changes.
      for (int i = 1; i < best.length - 2; i++) {
        for (int k = i + 1; k < best.length - 1; k++) {
          final List<Map<String, dynamic>> candidate = [
            ...best.take(i),
            ...best.sublist(i, k + 1).reversed,
            ...best.skip(k + 1),
          ];

          final double candidateDistance = _totalStraightLineRouteDistance(
            candidate,
          );

          if (candidateDistance + 0.01 < bestDistance) {
            best = candidate;
            bestDistance = candidateDistance;
            improved = true;
          }
        }
      }
    }

    return best;
  }

  List<Map<String, dynamic>> _buildNaturalOptimizedOrder(
    List<Map<String, dynamic>> stops,
  ) {
    if (stops.length <= 2) {
      return stops.map((stop) => Map<String, dynamic>.from(stop)).toList();
    }

    final List<Map<String, dynamic>> nearest = _nearestNeighbourOrder(stops);

    return _twoOptRefine(nearest);
  }

  Future<void> _optimizeCurrentDaySafe() async {
    if (isOptimizing) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final List<Map<String, dynamic>> beforeStops = _stopsForDay(targetDayIndex);

    if (beforeStops.length < 2) {
      _message('At least two places are required.');
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
    });

    try {
      final double beforeDistance = _totalStraightLineRouteDistance(
        beforeStops,
      );

      // Keep the first stop fixed.
      // Build only a simple nearby-first candidate route.
      final List<Map<String, dynamic>> candidate = _nearestNeighbourOrder(
        beforeStops,
      );

      final double candidateDistance = _totalStraightLineRouteDistance(
        candidate,
      );

      // Do NOT destroy an already-good itinerary just to save a tiny amount.
      // Require a meaningful improvement before changing stop order.
      final double improvementKm = beforeDistance - candidateDistance;

      final double improvementRatio = beforeDistance <= 0
          ? 0
          : improvementKm / beforeDistance;

      if (improvementKm <= 0.30 || improvementRatio < 0.08) {
        if (mounted) {
          _message('Current route already looks good. Stop order was kept.');
        }
        return;
      }

      final List<Map<String, dynamic>> recalculated =
          await routeOptimizerService.recalculateOrderedRoute(
            stops: candidate,
            mode: _optimizerRoutingMode,
            originLatitude: null,
            originLongitude: null,
          );

      await _restoreTransportAfterRouteEdit(
        dayIndex: targetDayIndex,
        oldStops: beforeStops,
        updatedStops: recalculated,
      );

      _recalculateVisitTimes(recalculated);

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] = recalculated;
        selectedStopIndex = null;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      _message(
        'Route optimized nearby-first. '
        '${improvementKm.toStringAsFixed(1)} km less backtracking.',
      );
    } catch (e) {
      debugPrint('SAFE OPTIMIZE ERROR = $e');

      if (mounted) {
        _message('Unable to optimize route: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  // ============================================================
  // USER-PREFERENCE OPTIMIZATION
  // ============================================================

  String get _normalizedTransportPreference =>
      transportPreference.trim().toLowerCase();

  bool get _prefersDriving => _normalizedTransportPreference.contains('driv');

  bool get _prefersWalking => _normalizedTransportPreference.contains('walk');

  bool get _prefersPublicTransport =>
      _normalizedTransportPreference.contains('public') ||
      _normalizedTransportPreference.contains('transit') ||
      _normalizedTransportPreference.contains('bus');

  bool get _prefersLowestCost =>
      _normalizedTransportPreference.contains('lowest') ||
      _normalizedTransportPreference.contains('cost');

  String get _optimizerRoutingMode {
    if (_prefersWalking) {
      return 'walk';
    }
    return 'drive';
  }

  RouteOptimizationMode get _optimizerPreferenceMode {
    if (_prefersPublicTransport) {
      return RouteOptimizationMode.publicTransport;
    }
    if (_prefersWalking) {
      return RouteOptimizationMode.lessWalking;
    }
    if (_prefersLowestCost) {
      return RouteOptimizationMode.lessTravel;
    }
    return RouteOptimizationMode.balanced;
  }

  Future<void> _optimizeCurrentDayFromPreference() async {
    if (isOptimizing) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final List<Map<String, dynamic>> beforeStops = _stopsForDay(targetDayIndex);

    if (beforeStops.length < 2) {
      _message('At least two places are required.');
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
      lastOptimizationMode = _optimizerPreferenceMode;
    });

    try {
      final double beforeDistance = _totalStraightLineRouteDistance(
        beforeStops,
      );

      // 1) Build a human-friendly geographical order.
      // Keep Stop 1 fixed, then visit the nearest next stop.
      // A 2-opt pass removes obvious backtracking/crossing segments.
      final List<Map<String, dynamic>> reordered = _buildNaturalOptimizedOrder(
        beforeStops,
      );

      // 2) Recalculate the real route in THIS order.
      // recalculateOrderedRoute must not reorder the list.
      final List<Map<String, dynamic>> recalculated =
          await routeOptimizerService.recalculateOrderedRoute(
            stops: reordered,
            mode: _optimizerRoutingMode,
            originLatitude: null,
            originLongitude: null,
          );

      // 3) Re-resolve transport mode using the user's selected preference.
      await _restoreTransportAfterRouteEdit(
        dayIndex: targetDayIndex,
        oldStops: beforeStops,
        updatedStops: recalculated,
      );

      _recalculateVisitTimes(recalculated);

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      final double afterDistance = _totalStraightLineRouteDistance(
        recalculated,
      );

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] = recalculated;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }

        optimizeAlternativeIndex++;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      final double savedKm = max(0.0, beforeDistance - afterDistance);

      await _showNaturalOptimizationResult(
        beforeDistanceKm: beforeDistance,
        afterDistanceKm: afterDistance,
        savedDistanceKm: savedKm,
      );
    } catch (e) {
      _message('Unable to optimize route: $e');
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  Future<void> _showNaturalOptimizationResult({
    required double beforeDistanceKm,
    required double afterDistanceKm,
    required double savedDistanceKm,
  }) async {
    if (!mounted) {
      return;
    }

    final String preferenceLabel = transportPreference.trim().isEmpty
        ? 'Smart / Recommended'
        : transportPreference.trim();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: primaryBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Route Optimized',
                  style: TextStyle(
                    color: darkBlue,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The first stop was kept, then nearby places were ordered together to reduce backtracking.',
                style: TextStyle(color: textGrey, fontSize: 10.5, height: 1.4),
              ),
              const SizedBox(height: 10),
              Text(
                'Transport: $preferenceLabel',
                style: const TextStyle(
                  color: darkBlue,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                savedDistanceKm > 0.05
                    ? 'Approx. route reduced by ${savedDistanceKm.toStringAsFixed(1)} km.'
                    : 'The current route was already geographically efficient.',
                style: const TextStyle(
                  color: primaryBlue,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'If you prefer the previous order, tap Undo.',
                style: TextStyle(color: textGrey, fontSize: 10),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showPreferenceOptimizationResult(
    RouteOptimizationSummary summary,
  ) async {
    if (!mounted) {
      return;
    }

    final String preferenceLabel = transportPreference.trim().isEmpty
        ? 'Smart / Recommended'
        : transportPreference.trim();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: primaryBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Itinerary Optimized',
                  style: TextStyle(
                    color: darkBlue,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The stop order was optimized using your transport preference: $preferenceLabel.',
                style: const TextStyle(
                  color: textGrey,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Add, Replace, Remove and Move do not change your stop order automatically.',
                style: TextStyle(color: textGrey, fontSize: 10, height: 1.4),
              ),
              const SizedBox(height: 10),
              const Text(
                'If you prefer the previous order, tap Undo.',
                style: TextStyle(
                  color: primaryBlue,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // OPTIMIZATION UI
  // ============================================================

  Future<void> _showOptimizeSheet() async {
    if (currentStops.length < 2) {
      _message('At least two places are required.');
      return;
    }

    final dynamic selectedChoice = await showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: SingleChildScrollView(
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
                      'Use Smart Multi-Destination for Transportation-module route ordering, or keep the existing planner modes.',
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 10.5,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  _smartMultiDestinationChoiceTile(
                    onTap: () {
                      Navigator.pop(context, 'smart_multi_destination');
                    },
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 3),
                    child: Divider(color: Color(0xFFE8EDF4)),
                  ),

                  _optimizeChoiceTile(
                    mode: RouteOptimizationMode.balanced,
                    icon: Icons.balance_rounded,
                    subtitle:
                        'Balance travel time, distance and route quality.',
                  ),
                  _optimizeChoiceTile(
                    mode: RouteOptimizationMode.lessTravel,
                    icon: Icons.route_rounded,
                    subtitle:
                        'Prioritize shorter overall travel time and distance.',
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
                    subtitle:
                        'Keep meal structure while improving the route around meals.',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selectedChoice == null || !mounted) {
      return;
    }

    if (selectedChoice == 'smart_multi_destination') {
      await _optimizeCurrentDayWithFriendService();
      return;
    }

    if (selectedChoice is RouteOptimizationMode) {
      await _optimizeCurrentDay(selectedChoice);
    }
  }

  Widget _smartMultiDestinationChoiceTile({required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF0F7FF), Color(0xFFF4FBF7)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF87B7FF), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: primaryBlue.withOpacity(.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.alt_route_rounded, color: primaryBlue),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Smart Multi-Destination',
                          style: TextStyle(
                            color: darkBlue,
                            fontSize: 12.8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFFE7F1FF),
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            'SMART',
                            style: TextStyle(
                              color: primaryBlue,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Use the Transportation module to optimize destination order and choose a recommended mode for each leg.',
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 9.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: primaryBlue),
          ],
        ),
      ),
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
        Navigator.pop(context, mode);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: lastOptimizationMode == mode
              ? const Color(0xFFF3F8FF)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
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
              child: Icon(icon, color: primaryBlue),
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
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF909BB0)),
          ],
        ),
      ),
    );
  }

  Future<void> _optimizeCurrentDay(RouteOptimizationMode mode) async {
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
      final RouteOptimizationSummary summary = await routeOptimizerService
          .optimizeDayRouteWithSummary(
            stops: beforeStops,
            mode: 'drive',
            keepFirstStop: true,
            originLatitude: null,
            originLongitude: null,
            optimizationMode: mode,
            alternativeIndex: optimizeAlternativeIndex,
          );

      await _restoreTransportAfterRouteEdit(
        dayIndex: targetDayIndex,
        oldStops: beforeStops,
        updatedStops: summary.stops,
      );

      _recalculateVisitTimes(summary.stops);

      if (!mounted) {
        return;
      }

      if (!_isValidDayIndex(targetDayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] = summary.stops;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }

        optimizeAlternativeIndex++;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      await _showOptimizationResult(summary);
    } catch (e) {
      _message('Unable to optimize route: $e');
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  Future<void> _optimizeCurrentDayWithFriendService() async {
    if (isOptimizing) {
      return;
    }

    final int targetDayIndex = selectedDayIndex;
    final List<Map<String, dynamic>> beforeStops = _stopsForDay(targetDayIndex);

    final int minimumStopsForMultiDestination =
        TransportMultiDestinationService.minimumDestinations + 1;

    if (beforeStops.length < minimumStopsForMultiDestination) {
      // Too few destinations for the Transportation multi-destination
      // service. Use the local nearest-neighbour + 2-opt optimizer instead
      // of falling back to the old drive-based optimizer.
      await _optimizeCurrentDayFromPreference();
      return;
    }

    final bool hasMealAnchor = beforeStops.any(
      (stop) => _isMealAnchorStop(stop),
    );

    if (hasMealAnchor) {
      await _optimizeMealAnchoredDayWithMultiDestination(
        targetDayIndex: targetDayIndex,
        beforeStops: beforeStops,
      );
      return;
    }

    final bool allCoordinatesValid = beforeStops.every(
      (stop) => _hasValidStopCoordinate(stop),
    );

    if (!allCoordinatesValid) {
      _message(
        'Some places do not have valid coordinates. Using the normal optimizer instead.',
      );
      await _optimizeCurrentDay(RouteOptimizationMode.balanced);
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
    });

    try {
      final Map<String, dynamic> originStop = beforeStops.first;

      final TransportLocationModel origin = _stopToTransportLocation(
        originStop,
      );

      final List<TransportLocationModel> destinations = beforeStops
          .skip(1)
          .map(_stopToTransportLocation)
          .toList();

      // Transportation Multi-Destination owns the stop-order optimization.
      // It evaluates pair metrics for the whole destination set instead of
      // greedily jumping to a visually nearby point.
      final TransportMultiDestinationPlan plan =
          await transportMultiDestinationService.createPlan(
            origin: origin,
            destinations: destinations,
          );

      final List<Map<String, dynamic>> reordered = <Map<String, dynamic>>[
        Map<String, dynamic>.from(originStop),
      ];

      final Set<int> usedIndexes = <int>{0};

      for (final TransportLocationModel location
          in plan.optimisedDestinations) {
        final int matchIndex = _findOriginalStopIndexForTransportLocation(
          beforeStops,
          location,
          usedIndexes,
        );

        if (matchIndex < 0) {
          throw StateError(
            'Unable to match an optimized destination back to the itinerary.',
          );
        }

        usedIndexes.add(matchIndex);
        reordered.add(Map<String, dynamic>.from(beforeStops[matchIndex]));
      }

      if (reordered.length != beforeStops.length) {
        throw StateError(
          'Optimized itinerary contains an unexpected number of stops.',
        );
      }

      reordered.first['distance_km'] = 0.0;
      reordered.first['travel_minutes'] = 0;
      reordered.first['route_geometry'] = null;
      reordered.first['transport_mode'] = 'start';
      reordered.first['transport_route_summary'] = 'Start here';
      reordered.first['estimated_transport_cost'] = 0.0;
      reordered.first['transport_payload'] = null;
      reordered.first['routing_source'] = 'transportation_multi_destination';

      for (int legIndex = 0; legIndex < plan.legs.length; legIndex++) {
        final int incomingStopIndex = legIndex + 1;

        if (incomingStopIndex >= reordered.length) {
          break;
        }

        final TransportMultiDestinationLeg leg = plan.legs[legIndex];

        final Map<String, dynamic> incomingStop = reordered[incomingStopIndex];

        // Friend service determines the optimized stop order.
        // Transportation for the resulting leg is selected again here so
        // close places can become Walking instead of blindly staying Drive.
        await _applySmartTransportForLeg(
          dayIndex: targetDayIndex,
          previous: reordered[incomingStopIndex - 1],
          current: incomingStop,
        );

        // If the Transportation module could not rebuild this leg at all,
        // retain the friend's selected recommendation/map as a final fallback.
        final String resolvedMode = (incomingStop['transport_mode'] ?? '')
            .toString()
            .trim();

        if (resolvedMode.isEmpty) {
          aiTransportBridgeService.applyToIncomingStop(
            stop: incomingStop,
            recommendation: leg.selectedRecommendation,
          );

          incomingStop['routing_source'] = 'transportation_multi_destination';

          if (leg.selectedMapData != null) {
            incomingStop['route_geometry'] = _transportMapDataToGeoJson(
              leg.selectedMapData!,
            );
          }
        }
      }

      _recalculateVisitTimes(reordered);

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] = reordered;

        if (selectedDayIndex == targetDayIndex) {
          selectedStopIndex = null;
        }
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      await _showSmartMultiDestinationResult(plan);
    } catch (e) {
      debugPrint('SMART MULTI DESTINATION ERROR = $e');

      if (mounted) {
        _message('Smart Multi-Destination could not finish: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  Future<void> _optimizeMealAnchoredDayWithMultiDestination({
    required int targetDayIndex,
    required List<Map<String, dynamic>> beforeStops,
  }) async {
    if (beforeStops.length < 2) {
      return;
    }

    setState(() {
      isOptimizing = true;
      isRecalculating = true;
    });

    try {
      final List<Map<String, dynamic>> reordered = <Map<String, dynamic>>[
        Map<String, dynamic>.from(beforeStops.first),
      ];

      int segmentStart = 1;

      // Keep meal anchors in their original chronological order.
      // Only attractions BETWEEN meal anchors are optimized.
      for (int index = 1; index <= beforeStops.length; index++) {
        final bool atEnd = index == beforeStops.length;
        final bool atMeal = !atEnd && _isMealAnchorStop(beforeStops[index]);

        if (!atEnd && !atMeal) {
          continue;
        }

        final List<Map<String, dynamic>> segment = beforeStops
            .sublist(segmentStart, index)
            .map((stop) => Map<String, dynamic>.from(stop))
            .toList();

        if (segment.isNotEmpty) {
          final Map<String, dynamic> originStop = reordered.last;

          final List<Map<String, dynamic>> optimizedSegment =
              await _optimizeAttractionSegmentWithMultiDestination(
                originStop: originStop,
                segment: segment,
              );

          reordered.addAll(optimizedSegment);
        }

        if (atMeal) {
          reordered.add(Map<String, dynamic>.from(beforeStops[index]));
          segmentStart = index + 1;
        }
      }

      if (reordered.length != beforeStops.length) {
        throw StateError(
          'Meal-preserving optimization returned an unexpected number of stops.',
        );
      }

      // Rebuild every incoming leg using the user's transport preference.
      reordered.first['distance_km'] = 0.0;
      reordered.first['travel_minutes'] = 0;
      reordered.first['route_geometry'] = null;
      reordered.first['transport_mode'] = 'start';
      reordered.first['transport_route_summary'] = 'Start here';
      reordered.first['estimated_transport_cost'] = 0.0;
      reordered.first['transport_payload'] = null;
      reordered.first['routing_source'] =
          'transportation_multi_destination_meal_anchors';

      for (int i = 1; i < reordered.length; i++) {
        await _applySmartTransportForLeg(
          dayIndex: targetDayIndex,
          previous: reordered[i - 1],
          current: reordered[i],
        );
      }

      _recalculateVisitTimes(reordered);

      if (!mounted || !_isValidDayIndex(targetDayIndex)) {
        return;
      }

      _pushHistory();

      setState(() {
        days[targetDayIndex]['stops'] = reordered;
        selectedStopIndex = null;
      });

      if (selectedDayIndex == targetDayIndex) {
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      _message(
        'Route optimized with Smart Multi-Destination while keeping meal order.',
      );
    } catch (e) {
      debugPrint('MEAL-ANCHORED MULTI DESTINATION ERROR = $e');

      if (mounted) {
        // Safe fallback still avoids the old drive-only optimizer.
        await _optimizeCurrentDayFromPreference();
      }
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>>
  _optimizeAttractionSegmentWithMultiDestination({
    required Map<String, dynamic> originStop,
    required List<Map<String, dynamic>> segment,
  }) async {
    if (segment.length <= 1) {
      return segment.map((stop) => Map<String, dynamic>.from(stop)).toList();
    }

    final bool allValid =
        segment.every(_hasValidStopCoordinate) &&
        _hasValidStopCoordinate(originStop);

    if (!allValid) {
      final List<Map<String, dynamic>> local = _buildNaturalOptimizedOrder([
        Map<String, dynamic>.from(originStop),
        ...segment.map((stop) => Map<String, dynamic>.from(stop)),
      ]);

      return local.skip(1).toList();
    }

    // The multi-destination service has a minimum destination count.
    // For smaller blocks, local nearest-neighbour + 2-opt is more suitable.
    if (segment.length < TransportMultiDestinationService.minimumDestinations) {
      final List<Map<String, dynamic>> local = _buildNaturalOptimizedOrder([
        Map<String, dynamic>.from(originStop),
        ...segment.map((stop) => Map<String, dynamic>.from(stop)),
      ]);

      return local.skip(1).toList();
    }

    try {
      final TransportMultiDestinationPlan plan =
          await transportMultiDestinationService.createPlan(
            origin: _stopToTransportLocation(originStop),
            destinations: segment.map(_stopToTransportLocation).toList(),
          );

      final List<Map<String, dynamic>> optimized = <Map<String, dynamic>>[];
      final Set<int> usedIndexes = <int>{};

      for (final TransportLocationModel location
          in plan.optimisedDestinations) {
        int matchedIndex = -1;

        for (int i = 0; i < segment.length; i++) {
          if (usedIndexes.contains(i)) {
            continue;
          }

          final Map<String, dynamic> candidate = segment[i];

          final double latDiff =
              (_toDouble(candidate['latitude']) - location.latitude).abs();

          final double lngDiff =
              (_toDouble(candidate['longitude']) - location.longitude).abs();

          if (latDiff < 0.00001 && lngDiff < 0.00001) {
            matchedIndex = i;
            break;
          }
        }

        if (matchedIndex < 0) {
          throw StateError('Unable to match an optimized segment destination.');
        }

        usedIndexes.add(matchedIndex);
        optimized.add(Map<String, dynamic>.from(segment[matchedIndex]));
      }

      if (optimized.length != segment.length) {
        throw StateError(
          'Optimized segment contains an unexpected number of places.',
        );
      }

      return optimized;
    } catch (e) {
      debugPrint('SEGMENT MULTI DESTINATION ERROR = $e');

      final List<Map<String, dynamic>> local = _buildNaturalOptimizedOrder([
        Map<String, dynamic>.from(originStop),
        ...segment.map((stop) => Map<String, dynamic>.from(stop)),
      ]);

      return local.skip(1).toList();
    }
  }

  bool _isMealAnchorStop(Map<String, dynamic> stop) {
    final String type = (stop['item_type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    return type == 'breakfast' || type == 'lunch' || type == 'dinner';
  }

  bool _hasValidStopCoordinate(Map<String, dynamic> stop) {
    return _validCoordinate(
      _toDouble(stop['latitude']),
      _toDouble(stop['longitude']),
    );
  }

  TransportLocationModel _stopToTransportLocation(Map<String, dynamic> stop) {
    return TransportLocationModel(
      name: stop['name']?.toString() ?? 'Destination',
      latitude: _toDouble(stop['latitude']),
      longitude: _toDouble(stop['longitude']),
    );
  }

  int _findOriginalStopIndexForTransportLocation(
    List<Map<String, dynamic>> original,
    TransportLocationModel location,
    Set<int> usedIndexes,
  ) {
    for (int index = 0; index < original.length; index++) {
      if (usedIndexes.contains(index)) {
        continue;
      }

      final Map<String, dynamic> stop = original[index];

      final double lat = _toDouble(stop['latitude']);

      final double lng = _toDouble(stop['longitude']);

      final bool sameCoordinate =
          (lat - location.latitude).abs() < 0.00001 &&
          (lng - location.longitude).abs() < 0.00001;

      if (sameCoordinate) {
        return index;
      }
    }

    final String targetName = location.name.trim().toLowerCase();

    for (int index = 0; index < original.length; index++) {
      if (usedIndexes.contains(index)) {
        continue;
      }

      final String name = (original[index]['name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      if (name == targetName) {
        return index;
      }
    }

    return -1;
  }

  Future<void> _showSmartMultiDestinationResult(
    TransportMultiDestinationPlan plan,
  ) async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.alt_route_rounded, color: primaryBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Smart Route Ready',
                  style: TextStyle(
                    color: darkBlue,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Destination order was optimized first, then each leg was checked again for sensible walking, public transport or driving.',
                style: TextStyle(color: textGrey, fontSize: 10.5, height: 1.35),
              ),
              const SizedBox(height: 14),
              _smartResultRow('Destinations', '${plan.destinationCount + 1}'),
              _smartResultRow(
                'Route distance',
                '${plan.totalDistanceKm.toStringAsFixed(1)} km',
              ),
              _smartResultRow(
                'Travel time',
                '${plan.totalTravelMinutes.round()} min',
              ),
              _smartResultRow(
                'Transport cost',
                plan.totalEstimatedCost == null
                    ? 'Fare unavailable'
                    : 'RM ${plan.totalEstimatedCost!.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 10),
              const Text(
                'Tap a stop → View / Change Transportation to choose another bus, ferry, walking or cycling option for that leg.',
                style: TextStyle(color: textGrey, fontSize: 9.5, height: 1.35),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  Widget _smartResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: textGrey, fontSize: 10),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: darkBlue,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _transportMapDataToGeoJson(TransportRouteMapData data) {
    final List<List<double>> coordinates = <List<double>>[];

    for (final TransportRouteMapSection section in data.sections) {
      for (final TransportRouteMapPoint point in section.points) {
        final List<double> coordinate = <double>[
          point.longitude,
          point.latitude,
        ];

        if (coordinates.isNotEmpty) {
          final List<double> previous = coordinates.last;

          if (previous[0] == coordinate[0] && previous[1] == coordinate[1]) {
            continue;
          }
        }

        coordinates.add(coordinate);
      }
    }

    return <String, dynamic>{'type': 'LineString', 'coordinates': coordinates};
  }

  Future<void> _showOptimizationResult(RouteOptimizationSummary summary) async {
    final int minuteDelta = summary.savedMinutes;

    final double distanceDelta = summary.savedDistanceKm;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: primaryBlue),
              SizedBox(width: 8),
              Text(
                'Route Optimized',
                style: TextStyle(color: darkBlue, fontWeight: FontWeight.w900),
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
                minuteDelta > 0 ? '↓ $minuteDelta min' : 'Alternative route',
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
                style: TextStyle(color: textGrey, fontSize: 10, height: 1.3),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Done'),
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
            style: const TextStyle(color: textGrey, fontSize: 9.5),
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
  // LEGACY AUTOMATIC OPTIMIZATION
  //
  // Kept only for compatibility with older flows. The current edit UX does
  // not call this method automatically because silent stop reordering can feel
  // unpredictable. Manual Reorder Places remains the source of truth.
  // ============================================================

  Future<void> _autoOptimizeCurrentDay({
    bool showSuccessMessage = false,
    int? dayIndex,
  }) async {
    final int targetDayIndex = dayIndex ?? selectedDayIndex;

    if (!_isValidDayIndex(targetDayIndex)) {
      return;
    }

    final stops = _stopsForDay(targetDayIndex);

    if (stops.length < 2) {
      await _recalculateOrderedDay(stops, dayIndex: targetDayIndex);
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
      final optimized = await routeOptimizerService.optimizeDayRoute(
        stops: stops,
        mode: 'drive',
        keepFirstStop: true,
        originLatitude: null,
        originLongitude: null,
        optimizationMode: RouteOptimizationMode.balanced,
        alternativeIndex: 0,
      );

      await _restoreTransportAfterRouteEdit(
        dayIndex: targetDayIndex,
        oldStops: stops,
        updatedStops: optimized,
      );

      _recalculateVisitTimes(optimized);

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
        Future.delayed(const Duration(milliseconds: 120), _fitMap);
      }

      if (showSuccessMessage) {
        _message('Route optimized.');
      }
    } catch (e) {
      debugPrint('AUTO ROUTE OPTIMIZATION ERROR: $e');
    } finally {
      if (mounted) {
        setState(() {
          isOptimizing = false;
          isRecalculating = false;
        });
      }
    }
  }

  void _recalculateVisitTimes(List<Map<String, dynamic>> stops) {
    int currentTime = 9 * 60;

    for (final stop in stops) {
      currentTime += _toInt(stop['travel_minutes']);

      final int start = currentTime;

      int duration = _toInt(stop['visit_duration_minutes']);

      if (duration <= 0) {
        duration = _toInt(stop['average_visit_minutes']);
      }

      if (duration <= 0) {
        duration = _isFoodPlace(stop) ? 60 : 90;
      }

      final int end = start + duration;

      stop['start_time'] = _formatTime(start);

      stop['end_time'] = _formatTime(end);

      stop['visit_duration_minutes'] = duration;

      currentTime = end;
    }
  }

  String _displayArea(Map<String, dynamic> place) {
    final String areaName = place['area_name']?.toString().trim() ?? '';
    if (areaName.isNotEmpty) return areaName;

    final String legacyArea = place['area_group']?.toString().trim() ?? '';
    if (legacyArea.isNotEmpty) return legacyArea;

    final String locality = place['locality']?.toString().trim() ?? '';
    if (locality.isNotEmpty) return locality;

    return place['city']?.toString().trim() ?? '';
  }

  bool _isFoodPlace(Map<String, dynamic> place) {
    final String itemType = place['item_type']?.toString().toLowerCase() ?? '';

    if (['breakfast', 'lunch', 'dinner', 'snack'].contains(itemType)) {
      return true;
    }

    final String searchable =
        '${place['place_type'] ?? ''} '
                '${_toStringList(place['categories']).join(' ')}'
            .toLowerCase();

    return _containsAny(searchable, [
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
    ]);
  }

  _ClusterCenter _currentDayCenter(List<Map<String, dynamic>> stops) {
    double latTotal = 0;
    double lngTotal = 0;
    int count = 0;

    for (final stop in stops) {
      final double lat = _toDouble(stop['latitude']);

      final double lng = _toDouble(stop['longitude']);

      if (!_validCoordinate(lat, lng)) {
        continue;
      }

      latTotal += lat;
      lngTotal += lng;
      count++;
    }

    if (count == 0) {
      return const _ClusterCenter(latitude: 0, longitude: 0);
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

  double _distanceBetween(Map<String, dynamic> a, Map<String, dynamic> b) {
    return _distanceKm(
      _toDouble(a['latitude']),
      _toDouble(a['longitude']),
      _toDouble(b['latitude']),
      _toDouble(b['longitude']),
    );
  }

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    if (!_validCoordinate(lat1, lon1) || !_validCoordinate(lat2, lon2)) {
      return 0;
    }

    const double earthRadiusKm = 6371;

    final double dLat = _degreesToRadians(lat2 - lat1);

    final double dLon = _degreesToRadians(lon2 - lon1);

    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadiusKm * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  bool _validCoordinate(double latitude, double longitude) {
    return latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180 &&
        !(latitude == 0 && longitude == 0);
  }

  bool _containsAny(String text, List<String> values) {
    final String lower = text.toLowerCase();

    for (final value in values) {
      if (lower.contains(value.toLowerCase())) {
        return true;
      }
    }

    return false;
  }

  List<int> _toIntList(dynamic value) {
    if (value is! List) {
      return [];
    }

    return value.map(_toInt).where((e) => e > 0).toList();
  }

  List<String> _toStringList(dynamic value) {
    if (value is! List) {
      return [];
    }

    return value
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();
  }

  String _formatTime(int totalMinutes) {
    final int hour24 = (totalMinutes ~/ 60) % 24;

    final int minute = totalMinutes % 60;

    final String period = hour24 >= 12 ? 'PM' : 'AM';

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
          decoration: BoxDecoration(
            color: color.withOpacity(.10),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: textGrey, fontSize: 10),
              ),

              const SizedBox(height: 3),

              Text(
                value,
                style: const TextStyle(
                  color: darkBlue,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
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

      padding: const EdgeInsets.fromLTRB(17, 8, 17, 13),

      child: SafeArea(
        top: false,

        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 55,

                child: OutlinedButton.icon(
                  onPressed: _showBudget,

                  icon: const Icon(Icons.calculate_outlined),

                  label: const Text('View Budget Plan'),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryBlue,

                    side: const BorderSide(color: primaryBlue, width: 1.5),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),

                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: SizedBox(
                height: 55,

                child: ElevatedButton.icon(
                  onPressed: isConfirming
                      ? null
                      : isEditingExisting
                      ? _saveChanges
                      : _confirmTrip,

                  icon: Icon(
                    isEditingExisting
                        ? Icons.save_rounded
                        : Icons.auto_awesome_rounded,
                  ),

                  label: isConfirming
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isEditingExisting ? 'Save Changes' : 'Confirm Trip',
                        ),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,

                    foregroundColor: Colors.white,

                    elevation: 4,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),

                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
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

    final String custom = day['custom_title']?.toString().trim() ?? '';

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
            style: TextStyle(color: darkBlue, fontWeight: FontWeight.w900),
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
      _message('Unable to save because this saved trip has no trip ID.');
      return;
    }

    final int totalStops = days.fold<int>(0, (sum, day) {
      final dynamic rawStops = day['stops'];
      return sum + (rawStops is List ? rawStops.length : 0);
    });

    if (totalStops == 0) {
      _message('Your itinerary is empty.');
      return;
    }

    if (supabase.auth.currentUser == null) {
      _message('Please login first.');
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

      _message('Itinerary changes saved.');

      // Return to UpcomingTripDetailPage.
      Navigator.of(context).pop(true);
    } catch (e) {
      _message('Unable to save itinerary changes: $e');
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

    final int totalStops = days.fold<int>(0, (previous, day) {
      final dynamic rawStops = day['stops'];

      return previous + (rawStops is List ? rawStops.length : 0);
    });

    if (totalStops == 0) {
      _message('Your itinerary is empty.');
      return;
    }

    if (supabase.auth.currentUser == null) {
      _message('Please login first.');
      return;
    }

    setState(() {
      isConfirming = true;
    });

    try {
      final insertedTrip = await tripService.confirmTrip(
        preferences: widget.preferences,
        itinerary: days,
      );

      debugPrint('TRIP SAVED = $insertedTrip');

      if (!mounted) {
        return;
      }

      final confirmedTrip = Map<String, dynamic>.from(insertedTrip as Map);

      final result = await Navigator.of(context).push<String>(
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
      _message('Unable to confirm trip: $e');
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

  double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  int _toInt(dynamic value) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _TransportLoadingDialog extends StatelessWidget {
  const _TransportLoadingDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 22, vertical: 22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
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

class _FriendTransportSelection {
  final TransportRecommendationModel recommendation;

  final TransportRouteMapData? mapData;

  const _FriendTransportSelection({
    required this.recommendation,
    required this.mapData,
  });
}

class _TransportSelection {
  final String? mode;
  final TransportRecommendationModel? recommendation;

  const _TransportSelection({this.mode, this.recommendation});
}

enum _ValidationAction { cancel, proceed, suggestedDay }

enum _AreaChangeAction { keepCurrentPlaces, replaceOutsidePlaces }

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

  const _ClusterCenter({required this.latitude, required this.longitude});
}
