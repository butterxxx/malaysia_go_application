import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ongoing_trip_service.dart';
import '../services/crowd_service.dart';
import '../services/ai_transport_bridge_service.dart';
import '../services/transport_multi_destination_service.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_route_map_model.dart';
import '../widgets/transport_multi_destination_route_details_widget.dart';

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
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF3478F6);
  static const Color green = Color(0xFF36B65E);
  static const Color purple = Color(0xFF7657F6);
  static const Color orange = Color(0xFFFFA234);
  static const Color grey = Color(0xFF74809D);
  static const Color pageBg = Color(0xFFF8FAFF);
  static const Color softBorder = Color(0xFFE6EBF5);

  final OngoingTripService service = OngoingTripService();
  final CrowdService crowdService = CrowdService();
  final ImagePicker imagePicker = ImagePicker();
  final AITransportBridgeService aiTransportBridgeService = AITransportBridgeService();
  final TransportMultiDestinationService transportMultiDestinationService = TransportMultiDestinationService();

  String? submittingPlaceId;
  final SupabaseClient supabase = Supabase.instance.client;
  final MapController mapController = MapController();

  bool loading = true;
  bool completing = false;
  String? error;

  List<Map<String, dynamic>> itinerary = [];
  List<Map<String, dynamic>> checkIns = [];

  List<LatLng> roadRoutePoints = [];
  bool routeLoading = false;
  String? routeError;

  int expandedDay = 0;

  String get tripId =>
      widget.trip['id']?.toString() ?? '';

  String get destination =>
      (widget.trip['destination_city'] ??
          widget.trip['destination'] ??
          'Malaysia')
          .toString();

  String get title =>
      (widget.trip['trip_name'] ??
          '$destination Adventure')
          .toString();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
      routeError = null;
    });

    try {
      final values =
      await Future.wait([
        service.loadItinerary(
          tripId,
        ),
        service.loadCheckIns(
          tripId,
        ),
      ]);

      final result =
      values[0];

      final checks =
      values[1];

      await _hydrateTransportRecommendations(result);

      final int selectedDay =
      _currentDayIndex(
        result.length,
      );

      List<LatLng> preparedRoute =
      const [];

      String? preparedRouteError;

      if (selectedDay >= 0 &&
          selectedDay <
              result.length) {
        final rawStops =
        result[selectedDay]['stops'];

        if (rawStops is List) {
          final stops = rawStops
              .whereType<Map>()
              .map(
                (e) =>
            Map<String, dynamic>.from(
              e,
            ),
          )
              .toList();

          if (stops.length >= 2) {
            try {
              final route =
              await service
                  .loadRoadRouteForStops(
                stops,
              );

              preparedRoute = route
                  .map(
                    (p) => LatLng(
                  p.latitude,
                  p.longitude,
                ),
              )
                  .toList();
            } catch (e) {
              preparedRouteError =
                  e.toString();
            }
          }
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        itinerary = result;
        checkIns = checks;
        expandedDay = selectedDay;
        roadRoutePoints =
            preparedRoute;
        routeError =
            preparedRouteError;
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
          routeLoading = false;
        });

        WidgetsBinding.instance
            .addPostFrameCallback(
              (_) {
            if (mounted) {
              _fitMap();
            }
          },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: loading
            ? _loadingBody()
            : error != null
            ? _errorBody()
            : RefreshIndicator(
          onRefresh: _load,
          child: _content(),
        ),
      ),
    );
  }

  Widget _loadingBody() {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        24,
        130,
        24,
        24,
      ),
      children: [
        Center(
          child: Container(
            width: 96,
            height: 96,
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
                30,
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
        Text(
          'Preparing $destination Trip...',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight:
            FontWeight.w900,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Loading itinerary, check-ins and route',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: grey,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 25),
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

  Widget _errorBody() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 120),
        const Icon(
          Icons.error_outline_rounded,
          color: Colors.redAccent,
          size: 44,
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
        const SizedBox(height: 10),
        TextButton(
          onPressed: _load,
          child: const Text('Try Again'),
        ),
      ],
    );
  }

  Widget _content() {
    final int total = _allStops.length;
    final int visited = _visitedCount;

    final double progress = total == 0
        ? 0
        : (visited / total).clamp(0.0, 1.0);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        16,
        10,
        16,
        36,
      ),
      children: [
        _header(),
        const SizedBox(height: 14),
        _summaryCard(
          progress,
          visited,
          total,
        ),
        const SizedBox(height: 14),
        _mapCard(),
        const SizedBox(height: 12),
        _infoBanner(),
        const SizedBox(height: 14),
        _allAttractionsHeader(),
        const SizedBox(height: 10),
        ...List.generate(
          itinerary.length,
              (index) => _daySection(
            itinerary[index],
            index,
          ),
        ),
        const SizedBox(height: 18),
        _tipCard(),
        const SizedBox(height: 18),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            onPressed:
            completing ? null : _confirmComplete,
            icon: const Icon(
              Icons.flag_rounded,
            ),
            label: const Text(
              'Complete Trip',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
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

  // ============================================================
  // HEADER
  // ============================================================

  Widget _header() {
    return Row(
      children: [
        _circleButton(
          icon:
          Icons.arrow_back_ios_new_rounded,
          onTap: () =>
              Navigator.maybePop(context),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style: const TextStyle(
                  color: navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Continue your adventure ✨',
                style: TextStyle(
                  color: grey,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 86,
          height: 74,
          child: Image.asset(
            'assets/images/tiger_ongoing_trip.png',
            fit: BoxFit.contain,
            errorBuilder:
                (_, __, ___) {
              return const SizedBox.shrink();
            },
          ),
        ),
        _circleButton(
          icon:
          Icons.more_horiz_rounded,
          onTap: _showTripMenu,
        ),
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor:
      Colors.black.withOpacity(.08),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder:
        const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            color: navy,
            size: 20,
          ),
        ),
      ),
    );
  }

  void _showTripMenu() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding:
            const EdgeInsets.only(
              bottom: 8,
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                ListTile(
                  leading:
                  const Icon(
                    Icons.flag_rounded,
                    color: green,
                  ),
                  title:
                  const Text(
                    'Complete Trip',
                  ),
                  subtitle:
                  const Text(
                    'Finish this trip and move it to Completed Trips',
                  ),
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                    );
                    _confirmComplete();
                  },
                ),
                ListTile(
                  leading:
                  const Icon(
                    Icons
                        .delete_outline_rounded,
                    color:
                    Colors.redAccent,
                  ),
                  title:
                  const Text(
                    'Delete Trip',
                  ),
                  subtitle:
                  const Text(
                    'Hide this trip without permanently deleting its data',
                  ),
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                    );
                    _confirmSoftDelete();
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
  // SUMMARY
  // ============================================================

  Widget _summaryCard(
      double progress,
      int visited,
      int total,
      ) {
    final double distance =
    _double(
      widget.trip['total_distance_km'],
    );

    final double cost =
    _double(
      widget.trip['estimated_total_cost'],
    );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color: softBorder,
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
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
                      0xFFE2E7FF,
                    ),
                    valueColor:
                    const AlwaysStoppedAnimation(
                      blue,
                    ),
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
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
      mainAxisAlignment:
      MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          color: color,
          size: 23,
        ),
        const SizedBox(height: 5),
        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow:
          TextOverflow.ellipsis,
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
        horizontal: 4,
      ),
      color: const Color(0xFFE8ECF4),
    );
  }

  // ============================================================
  // OSM MAP
  // ============================================================

  Widget _mapCard() {
    final List<Map<String, dynamic>> stops =
        _currentMapStops;

    final List<LatLng> points = stops
        .map(_latLngOfStop)
        .whereType<LatLng>()
        .toList();

    if (points.isEmpty) {
      return Container(
        height: 210,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(24),
          border: Border.all(
            color: softBorder,
          ),
        ),
        child: const Center(
          child: Text(
            'Map coordinates unavailable',
            style: TextStyle(
              color: grey,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    final LatLng center =
    _averagePoint(points);

    final markers = <Marker>[
      for (int i = 0;
      i < stops.length;
      i++)
        if (_latLngOfStop(stops[i]) !=
            null)
          Marker(
            point:
            _latLngOfStop(stops[i])!,
            width: 44,
            height: 44,
            child:
            _numberedMarker(
              i + 1,
              _isCheckedStop(
                stops[i],
              ),
            ),
          ),
    ];

    return Container(
      height: 235,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(24),
        border: Border.all(
          color: softBorder,
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: _initialZoom(
                points,
              ),
              interactionOptions:
              const InteractionOptions(
                flags:
                InteractiveFlag.all &
                ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName:
                'com.malaysiago.app',
              ),
              if (roadRoutePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points:
                      roadRoutePoints,
                      strokeWidth: 5,
                      color: blue,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: markers,
              ),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution(
                    'OpenStreetMap contributors',
                    onTap: () async {
                      final uri = Uri.parse(
                        'https://www.openstreetmap.org/copyright',
                      );
                      await launchUrl(
                        uri,
                        mode: LaunchMode
                            .externalApplication,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          if (routeLoading)
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color:
                  Colors.white.withOpacity(
                    .94,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
                child: const Row(
                  mainAxisSize:
                  MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Routing...',
                      style: TextStyle(
                        color: navy,
                        fontSize: 9.5,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!routeLoading &&
              routeError != null)
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color:
                  Colors.white.withOpacity(
                    .94,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
                child: const Text(
                  'Route unavailable',
                  style: TextStyle(
                    color: grey,
                    fontSize: 9.5,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 12,
            right: 12,
            child: Material(
              color: Colors.white,
              elevation: 2,
              borderRadius:
              BorderRadius.circular(
                18,
              ),
              child: InkWell(
                borderRadius:
                BorderRadius.circular(
                  18,
                ),
                onTap: _fitMap,
                child: const Padding(
                  padding:
                  EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.map_outlined,
                        color: blue,
                        size: 18,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'View Map',
                        style: TextStyle(
                          color: navy,
                          fontSize: 11,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>>
  get _currentMapStops {
    if (itinerary.isEmpty) {
      return const [];
    }

    final int index =
    expandedDay >= 0 &&
        expandedDay <
            itinerary.length
        ? expandedDay
        : 0;

    final dynamic raw =
    itinerary[index]['stops'];

    if (raw is! List) {
      return const [];
    }

    return raw
        .whereType<Map>()
        .map(
          (e) =>
      Map<String, dynamic>.from(
        e,
      ),
    )
        .toList();
  }

  Future<void> _loadRoadRouteForDay(
      int dayIndex,
      ) async {
    if (dayIndex < 0 ||
        dayIndex >= itinerary.length) {
      return;
    }

    final raw =
    itinerary[dayIndex]['stops'];

    if (raw is! List) {
      return;
    }

    final stops = raw
        .whereType<Map>()
        .map(
          (e) =>
      Map<String, dynamic>.from(
        e,
      ),
    )
        .toList();

    if (!mounted) {
      return;
    }

    setState(() {
      routeLoading = true;
      routeError = null;
      roadRoutePoints = [];
    });

    try {
      final route =
      await service
          .loadRoadRouteForStops(
        stops,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        roadRoutePoints = route
            .map(
              (p) => LatLng(
            p.latitude,
            p.longitude,
          ),
        )
            .toList();
      });

      WidgetsBinding.instance
          .addPostFrameCallback(
            (_) {
          if (mounted) {
            _fitMap();
          }
        },
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        routeError = e.toString();
        roadRoutePoints = [];
      });
    } finally {
      if (mounted) {
        setState(() {
          routeLoading = false;
        });
      }
    }
  }

  Widget _numberedMarker(
      int number,
      bool checked,
      ) {
    return Container(
      decoration: BoxDecoration(
        color: checked
            ? green
            : number.isEven
            ? purple
            : blue,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white,
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(.16),
            blurRadius: 7,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: checked
          ? const Icon(
        Icons.check_rounded,
        color: Colors.white,
        size: 20,
      )
          : Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  void _fitMap() {
    final List<LatLng> points =
    roadRoutePoints.isNotEmpty
        ? roadRoutePoints
        : _currentMapStops
        .map(_latLngOfStop)
        .whereType<LatLng>()
        .toList();

    if (points.isEmpty) {
      return;
    }

    mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding:
        const EdgeInsets.all(38),
      ),
    );
  }

  LatLng? _latLngOfStop(
      Map<String, dynamic> stop,
      ) {
    final place = _placeMap(stop);

    final double lat =
    _double(
      place['latitude'] ??
          stop['latitude'],
    );

    final double lng =
    _double(
      place['longitude'] ??
          stop['longitude'],
    );

    if (lat == 0 || lng == 0) {
      return null;
    }

    return LatLng(lat, lng);
  }

  LatLng _averagePoint(
      List<LatLng> points,
      ) {
    final double lat =
        points.fold<double>(
          0,
              (sum, p) =>
          sum + p.latitude,
        ) /
            points.length;

    final double lng =
        points.fold<double>(
          0,
              (sum, p) =>
          sum + p.longitude,
        ) /
            points.length;

    return LatLng(lat, lng);
  }

  double _initialZoom(
      List<LatLng> points,
      ) {
    if (points.length <= 1) {
      return 14.5;
    }

    return 12.8;
  }

  // ============================================================
  // INFO / SECTION HEADER
  // ============================================================

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius:
        BorderRadius.circular(15),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: blue,
            size: 18,
          ),
          SizedBox(width: 8),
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
    );
  }

  Widget _allAttractionsHeader() {
    return Row(
      children: [
        const Icon(
          Icons.location_on_rounded,
          color: Color(0xFFFF3C7D),
        ),
        const SizedBox(width: 7),
        const Expanded(
          child: Text(
            'All Attractions',
            style: TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Text(
          '${_visitedCount}/${_allStops.length} visited',
          style: const TextStyle(
            color: grey,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // DAYS
  // ============================================================

  Widget _daySection(
      Map<String, dynamic> day,
      int dayIndex,
      ) {
    final List<Map<String, dynamic>> stops =
    (day['stops'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (e) =>
      Map<String, dynamic>.from(
        e,
      ),
    )
        .toList();

    final bool expanded =
        expandedDay == dayIndex;

    final String title =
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
          color: softBorder,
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

              if (!expanded) {
                _loadRoadRouteForDay(
                  dayIndex,
                );
              } else {
                Future.delayed(
                  const Duration(
                    milliseconds: 120,
                  ),
                  _fitMap,
                );
              }
            },
            borderRadius:
            BorderRadius.circular(20),
            child: Padding(
              padding:
              const EdgeInsets.all(15),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor:
                    const Color(
                      0xFFEAF2FF,
                    ),
                    child: Text(
                      '${dayIndex + 1}',
                      style:
                      const TextStyle(
                        color: blue,
                        fontWeight:
                        FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Day ${dayIndex + 1}',
                          style:
                          const TextStyle(
                            color: navy,
                            fontSize: 14,
                            fontWeight:
                            FontWeight.w900,
                          ),
                        ),
                        const SizedBox(
                          height: 2,
                        ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            color: grey,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                        0xFFF2F5FA,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        12,
                      ),
                    ),
                    child: Text(
                      '${stops.length} places',
                      style:
                      const TextStyle(
                        color: grey,
                        fontSize: 9.5,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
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
        ],
      ),
    );
  }

  // ============================================================
  // STOP CARD
  // ============================================================

  Widget _stopCard(
      Map<String, dynamic> stop,
      int index,
      ) {
    final Map<String, dynamic> place =
    _placeMap(stop);

    final String placeId =
    _resolvePlaceId(stop);

    final String itemId =
    _resolveItineraryItemId(stop);

    final bool checked =
    _isCheckedIn(
      placeId,
      itemId,
    );

    final String name =
    _placeName(stop);

    final String time =
    _timeText(stop);

    final String travel =
    _travelText(stop);

    final String? imageUrl =
    _resolvePlaceImageUrl(
      place,
      stop,
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(
        10,
        0,
        10,
        9,
      ),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color:
        const Color(0xFFFBFCFF),
        borderRadius:
        BorderRadius.circular(17),
        border: Border.all(
          color:
          const Color(
            0xFFEDF1F7,
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior:
                Clip.none,
                children: [
                  ClipRRect(
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child:
                      imageUrl != null
                          ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (_, __, ___) =>
                            _imageFallback(),
                      )
                          : _imageFallback(),
                    ),
                  ),
                  Positioned(
                    left: -5,
                    top: -5,
                    child: Container(
                      width: 23,
                      height: 23,
                      alignment:
                      Alignment.center,
                      decoration:
                      BoxDecoration(
                        color: checked
                            ? green
                            : purple,
                        shape:
                        BoxShape.circle,
                        border:
                        Border.all(
                          color:
                          Colors.white,
                          width: 2,
                        ),
                      ),
                      child: checked
                          ? const Icon(
                        Icons
                            .check_rounded,
                        color:
                        Colors.white,
                        size: 13,
                      )
                          : Text(
                        '${index + 1}',
                        style:
                        const TextStyle(
                          color:
                          Colors.white,
                          fontSize: 8.5,
                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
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
                          _statusChip(
                            'Completed',
                            green,
                            const Color(
                              0xFFEAF8EC,
                            ),
                          ),
                      ],
                    ),
                    if (time.isNotEmpty) ...[
                      const SizedBox(
                        height: 5,
                      ),
                      _metaRow(
                        Icons.schedule_rounded,
                        time,
                      ),
                    ],
                    if (travel.isNotEmpty) ...[
                      const SizedBox(
                        height: 3,
                      ),
                      _metaRow(
                        _transportIconForStop(stop, index),
                        travel,
                      ),
                    ],
                    if (checked) ...[
                      const SizedBox(
                        height: 6,
                      ),
                      _checkedInRow(
                        placeId,
                        itemId,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (!checked) ...[
            const SizedBox(height: 9),
            _actionsGrid(
              placeId,
              itemId,
              name,
              place,
              stop,
              index,
            ),
          ],
        ],
      ),
    );
  }


  Widget _metaRow(
      IconData icon,
      String text,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 14,
          color: grey,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow:
            TextOverflow.ellipsis,
            style: const TextStyle(
              color: grey,
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _checkedInRow(
      String placeId,
      String itemId,
      ) {
    final Map<String, dynamic>? row =
    _matchingCheckIn(
      placeId,
      itemId,
    );

    final String checkedAt =
    _checkInTimeText(row);

    final String photoUrl =
    (row?['photo_url'] ?? '')
        .toString()
        .trim();

    final int xp =
    _int(
      row?['xp_awarded'],
    );

    final int points =
    _int(
      row?['points_awarded'],
    );

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color:
            const Color(0xFFEFFAF1),
            borderRadius:
            BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: green,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  checkedAt.isNotEmpty
                      ? 'Visited at $checkedAt'
                      : 'Checked in',
                  style: const TextStyle(
                    color: green,
                    fontSize: 10.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
              if (xp > 0 ||
                  points > 0)
                Text(
                  '+$xp XP  +$points pts',
                  style: const TextStyle(
                    color: purple,
                    fontSize: 9.5,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
            ],
          ),
        ),
        if (photoUrl.isNotEmpty) ...[
          const SizedBox(height: 7),
          InkWell(
            onTap: () =>
                _showSavedCheckInPhoto(
                  photoUrl,
                ),
            borderRadius:
            BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding:
              const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color:
                const Color(0xFFF0FBF2),
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                border: Border.all(
                  color:
                  const Color(
                    0xFFD8F1DD,
                  ),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.photo_rounded,
                    color: green,
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'View Uploaded Photo',
                      style: TextStyle(
                        color: green,
                        fontSize: 10.5,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    Icons
                        .arrow_forward_ios_rounded,
                    color: green,
                    size: 13,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Map<String, dynamic>? _matchingCheckIn(
      String placeId,
      String itemId,
      ) {
    for (final row in checkIns) {
      final String p =
      _firstString(
        row,
        const [
          'place_id',
          'destination_place_id',
        ],
      );

      final String i =
      _firstString(
        row,
        const [
          'itinerary_item_id',
          'item_id',
        ],
      );

      if ((placeId.isNotEmpty &&
          p == placeId) ||
          (itemId.isNotEmpty &&
              i == itemId)) {
        return row;
      }
    }

    return null;
  }

  String _checkInTimeText(
      Map<String, dynamic>? row,
      ) {
    if (row == null) {
      return '';
    }

    final String raw =
    _firstString(
      row,
      const [
        'checked_in_at',
        'created_at',
      ],
    );

    if (raw.isEmpty) {
      return '';
    }

    final DateTime? parsed =
    DateTime.tryParse(raw);

    if (parsed == null) {
      return '';
    }

    final DateTime local =
    parsed.toLocal();

    final int hour =
        local.hour;

    final int displayHour =
    hour == 0
        ? 12
        : hour > 12
        ? hour - 12
        : hour;

    final String minute =
    local.minute
        .toString()
        .padLeft(
      2,
      '0',
    );

    final String period =
    hour >= 12
        ? 'PM'
        : 'AM';

    return '$displayHour:$minute $period';
  }


  Widget _actionsGrid(
      String placeId,
      String itemId,
      String name,
      Map<String, dynamic> place,
      Map<String, dynamic> stop,
      int stopIndex,
      ) {
    return Row(
      children: [
        Expanded(
          child: _miniAction(
            Icons.camera_alt_rounded,
            submittingPlaceId ==
                placeId
                ? 'Saving'
                : 'Check-in',
            submittingPlaceId ==
                placeId
                ? () {}
                : () =>
                _capturePhotoForCheckIn(
                  placeId:
                  placeId,
                  itemId:
                  itemId,
                  placeName:
                  name,
                ),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _miniAction(
            Icons.navigation_rounded,
            'Navigate',
                () => _navigate(place),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _miniAction(
            Icons.groups_rounded,
            'Crowd',
                () => _showCrowd(
              name: name,
              place: place,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _miniAction(
            Icons.directions_bus_rounded,
            'Transport',
                () => _showTransportForStop(stop: stop, stopIndex: stopIndex),
          ),
        ),
      ],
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
        height: 48,
        padding:
        const EdgeInsets.symmetric(
          horizontal: 2,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(10),
          border: Border.all(
            color:
            const Color(
              0xFFE2E7F0,
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: blue,
              size: 16,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 7.7,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _statusChip(
      String text,
      Color foreground,
      Color background,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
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
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // ============================================================
  // IMAGE HANDLING
  // ============================================================

  String? _resolvePlaceImageUrl(
      Map<String, dynamic> place,
      Map<String, dynamic> stop,
      ) {
    final List<dynamic> direct = [
      place['image_url'],
      stop['image_url'],
    ];

    for (final raw in direct) {
      final String value =
          raw?.toString().trim() ?? '';

      if (value.startsWith('http://') ||
          value.startsWith('https://')) {
        return value;
      }
    }

    final List<dynamic> paths = [
      place['image_path'],
      stop['image_path'],
    ];

    for (final raw in paths) {
      String path =
          raw?.toString().trim() ?? '';

      if (path.isEmpty ||
          path.toLowerCase() == 'null') {
        continue;
      }

      if (path.startsWith('http://') ||
          path.startsWith('https://')) {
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

      return supabase.storage
          .from('place-images')
          .getPublicUrl(path);
    }

    return null;
  }

  Widget _imageFallback() {
    return Container(
      color:
      const Color(0xFFEAF2FF),
      child: const Icon(
        Icons.landscape_rounded,
        color: blue,
        size: 36,
      ),
    );
  }

  // ============================================================
  // TIP
  // ============================================================

  Widget _tipCard() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFF4F2FF),
            Color(0xFFF8FCFF),
          ],
        ),
        borderRadius:
        BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          Text(
            '🌿🧳✨',
            style: TextStyle(
              fontSize: 22,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tip: Check in at attractions to track your progress and travel memories.',
              style: TextStyle(
                color: navy,
                fontSize: 11.5,
                height: 1.35,
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ACTIONS
  // ============================================================

  Future<void> _capturePhotoForCheckIn({
    required String placeId,
    required String itemId,
    required String placeName,
  }) async {
    if (placeId.isEmpty) {
      debugPrint(
        '[CheckIn] Missing place ID '
            'tripId=$tripId itemId=$itemId placeName=$placeName',
      );

      _message(
        'Unable to check in because this stop has no place ID. '
            'Please refresh the trip and try again.',
      );
      return;
    }

    debugPrint(
      '[CheckIn] Start '
          'tripId=$tripId placeId=$placeId itemId=$itemId placeName=$placeName',
    );

    final XFile? photo =
    await imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 82,
      preferredCameraDevice:
      CameraDevice.rear,
    );

    if (photo == null ||
        !mounted) {
      return;
    }

    final Uint8List bytes =
    await photo.readAsBytes();

    if (!mounted) {
      return;
    }

    final bool? confirmed =
    await _showPhotoPreview(
      bytes: bytes,
      placeName: placeName,
    );

    if (confirmed != true ||
        !mounted) {
      return;
    }

    await _submitPhotoCheckIn(
      placeId: placeId,
      itemId: itemId,
      photo: photo,
      bytes: bytes,
    );
  }

  Future<bool?> _showPhotoPreview({
    required Uint8List bytes,
    required String placeName,
  }) async {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
      Colors.transparent,
      builder: (sheetContext) {
        return Container(
          margin:
          const EdgeInsets.only(
            top: 80,
          ),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            12,
            18,
            24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFD7DDEA,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Photo Check-in',
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 20,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  placeName,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    color: grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(
                    22,
                  ),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                  const EdgeInsets.all(
                    12,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFF3F7FF,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      15,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons
                            .verified_rounded,
                        color: blue,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A photo is required. Your attraction is only completed after you confirm this check-in.',
                          style:
                          TextStyle(
                            color: navy,
                            fontSize: 11,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child:
                      OutlinedButton.icon(
                        onPressed: () =>
                            Navigator.pop(
                              sheetContext,
                              false,
                            ),
                        icon: const Icon(
                          Icons
                              .camera_alt_rounded,
                        ),
                        label:
                        const Text(
                          'Retake',
                        ),
                        style:
                        OutlinedButton.styleFrom(
                          minimumSize:
                          const Size(
                            0,
                            50,
                          ),
                          foregroundColor:
                          blue,
                          side:
                          const BorderSide(
                            color:
                            Color(
                              0xFFD9E5FF,
                            ),
                          ),
                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              17,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child:
                      ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.pop(
                              sheetContext,
                              true,
                            ),
                        icon: const Icon(
                          Icons
                              .check_circle_rounded,
                        ),
                        label:
                        const Text(
                          'Check-in',
                        ),
                        style:
                        ElevatedButton.styleFrom(
                          minimumSize:
                          const Size(
                            0,
                            50,
                          ),
                          backgroundColor:
                          green,
                          foregroundColor:
                          Colors.white,
                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              17,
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
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submitPhotoCheckIn({
    required String placeId,
    required String itemId,
    required XFile photo,
    required Uint8List bytes,
  }) async {
    setState(() {
      submittingPlaceId =
          placeId;
    });

    try {
      debugPrint(
        '[CheckIn] Uploading '
            'tripId=$tripId placeId=$placeId itemId=$itemId',
      );

      final String ext =
      _fileExtension(
        photo.name,
      );

      final PhotoCheckInResult result =
      await service
          .checkInWithPhoto(
        tripId: tripId,
        placeId: placeId,
        itineraryItemId:
        itemId.isEmpty
            ? null
            : itemId,
        photoBytes: bytes,
        fileExtension: ext,
      );

      if (!mounted) {
        return;
      }

      if (result.alreadyCheckedIn) {
        _message(
          'You already checked in here.',
        );

        await _refreshAfterCheckIn();
        return;
      }

      // IMPORTANT:
      // Show the success reward dialog FIRST.
      //
      // Previously _load() ran before this dialog. _load() turns the whole
      // page into the loading screen and rebuilds the page, so the success
      // feedback could effectively disappear after the refresh.
      //
      // XP / Points are already resolved by the database RPC from
      // public.xp_rules using the place's interest category.
      await _showRewardDialog(
        xp: result.xpAwarded,
        points: result.pointsAwarded,
        categoryName: result.rewardCategoryName,
      );

      if (!mounted) {
        return;
      }

      // Refresh the itinerary/check-in state only AFTER the user has seen
      // and closed the success dialog.
      await _refreshAfterCheckIn();
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to check in: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          submittingPlaceId =
          null;
        });
      }
    }
  }

  Future<void> _refreshAfterCheckIn() async {
    try {
      final values = await Future.wait([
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

      final List<Map<String, dynamic>> result =
      values[0];

      final List<Map<String, dynamic>> checks =
      values[1];

      // Rebuild missing point-to-point transport recommendations after
      // refreshing itinerary data. Without this, the runtime transport
      // values can disappear after a successful check-in.
      await _hydrateTransportRecommendations(
        result,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        itinerary = result;
        checkIns = checks;
      });

      // Keep the current page visible. Do not switch back to the full-page
      // loading screen just because a check-in has completed.
      if (expandedDay >= 0 &&
          expandedDay < itinerary.length) {
        await _loadRoadRouteForDay(
          expandedDay,
        );
      }
    } catch (e) {
      debugPrint(
        'CHECK-IN REFRESH ERROR = $e',
      );

      // The check-in has already succeeded in the database.
      // Do not show a false failure message just because the UI refresh failed.
    }
  }


  Future<void> _showRewardDialog({
    required int xp,
    required int points,
    required String categoryName,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(.42),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              24,
              28,
              24,
              24,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.14),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 150,
                  height: 118,
                  child: Image.asset(
                    'assets/images/ky/reminder_success.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) {
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFFAF1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: green,
                          size: 72,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Check-in Complete!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: navy,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Your visit has been saved successfully.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: grey,
                    fontSize: 13,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (categoryName.trim().isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F1FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Reward Category',
                          style: TextStyle(
                            color: grey,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          categoryName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F7FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFDCE7FF),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: purple,
                              size: 22,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '+$xp XP',
                              style: const TextStyle(
                                color: navy,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 44,
                        color: const Color(0xFFDCE3F0),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              color: orange,
                              size: 22,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '+$points Points',
                              style: const TextStyle(
                                color: navy,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(
                          dialogContext,
                        ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: const Text(
                      'Continue',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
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
  }

  void _showSavedCheckInPhoto(
      String photoUrl,
      ) {
    showDialog<void>(
      context: context,
      builder: (_) {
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
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.contain,
                  errorBuilder:
                      (_, __, ___) {
                    return Container(
                      height: 280,
                      color:
                      Colors.white,
                      alignment:
                      Alignment.center,
                      child:
                      const Text(
                        'Unable to load photo.',
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child:
                IconButton.filled(
                  onPressed: () =>
                      Navigator.pop(
                        context,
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

  String _fileExtension(
      String fileName,
      ) {
    final int dot =
    fileName.lastIndexOf('.');

    if (dot < 0 ||
        dot ==
            fileName.length - 1) {
      return 'jpg';
    }

    return fileName
        .substring(dot + 1)
        .toLowerCase();
  }


  String get _tripTransportPreference =>
      (widget.trip['transport_preference'] ?? 'Smart / Recommended').toString();

  Future<void> _hydrateTransportRecommendations(List<Map<String, dynamic>> days) async {
    for (int dayIndex = 0; dayIndex < days.length; dayIndex++) {
      final raw = days[dayIndex]['stops'];
      if (raw is! List) continue;
      final stops = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (stops.isEmpty) continue;
      stops.first['transport_mode'] = 'start';
      stops.first['travel_minutes'] = 0;
      stops.first['distance_km'] = 0.0;
      stops.first['transport_route_summary'] = 'Start here';
      for (int i = 1; i < stops.length; i++) {
        final current = stops[i];
        final existing =
        (current['transport_mode'] ??
            current['transportation_mode'] ??
            current['recommended_transport_mode'] ??
            '')
            .toString()
            .trim();
        if (existing.isNotEmpty &&
            (current['transport_mode'] == null ||
                current['transport_mode'].toString().trim().isEmpty)) {
          current['transport_mode'] = existing;
        }

        if (existing.isNotEmpty &&
            existing.toLowerCase() != 'start' &&
            (_int(current['travel_minutes']) > 0 ||
                _double(current['distance_km']) > 0)) {
          continue;
        }
        final Map<String, dynamic> identitySnapshot =
        <String, dynamic>{
          'id': current['id'],
          'place_id': current['place_id'],
          'destination_place_id': current['destination_place_id'],
          'itinerary_item_id': current['itinerary_item_id'],
          'item_id': current['item_id'],
          'place': current['place'],
          'places': current['places'],
        };

        await _resolveTransportForLeg(
          dayIndex: dayIndex,
          previous: stops[i - 1],
          current: current,
        );

        for (final MapEntry<String, dynamic> entry
        in identitySnapshot.entries) {
          if (entry.value != null) {
            current[entry.key] = entry.value;
          }
        }
      }
      days[dayIndex]['stops'] = stops;
    }
  }

  Future<void> _resolveTransportForLeg({
    required int dayIndex,
    required Map<String, dynamic> previous,
    required Map<String, dynamic> current,
  }) async {
    final from = _placeMap(previous), to = _placeMap(current);
    final flt=_double(from['latitude'] ?? previous['latitude']);
    final flg=_double(from['longitude'] ?? previous['longitude']);
    final tlt=_double(to['latitude'] ?? current['latitude']);
    final tlg=_double(to['longitude'] ?? current['longitude']);
    if (flt==0 || flg==0 || tlt==0 || tlg==0) return;
    try {
      final options = await aiTransportBridgeService.getOptions(
        fromLatitude: flt, fromLongitude: flg,
        toLatitude: tlt, toLongitude: tlg,
        departureTime: DateTime.now(),
      );
      if (options.isEmpty) return;
      final selected = aiTransportBridgeService.recommend(
        options: options,
        preference: _tripTransportPreference,
      ) ?? options.first;
      aiTransportBridgeService.applyToIncomingStop(stop: current, recommendation: selected);
      current['routing_source'] = 'ongoing_transportation_module';
    } catch (e) {
      debugPrint('[OngoingTrip] transport hydrate failed: $e');
    }
  }

  TransportLocationModel _stopToTransportLocation(Map<String, dynamic> stop) {
    final place = _placeMap(stop);
    return TransportLocationModel(
      name: _placeName(stop),
      latitude: _double(place['latitude'] ?? stop['latitude']),
      longitude: _double(place['longitude'] ?? stop['longitude']),
    );
  }

  Future<void> _showTransportForStop({
    required Map<String, dynamic> stop,
    required int stopIndex,
  }) async {
    if (stopIndex <= 0) {
      _message('This is the first stop. There is no incoming transport leg.');
      return;
    }
    if (expandedDay < 0 || expandedDay >= itinerary.length) return;
    final raw = itinerary[expandedDay]['stops'];
    if (raw is! List) return;
    final stops = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (stopIndex >= stops.length) return;
    final previous = stops[stopIndex-1];
    final current = stops[stopIndex];
    final from = _stopToTransportLocation(previous);
    final to = _stopToTransportLocation(current);

    showDialog<void>(context: context, barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()));
    List<TransportRecommendationModel> recommendations = [];
    try {
      recommendations = await aiTransportBridgeService.getOptions(
        fromLatitude: from.latitude, fromLongitude: from.longitude,
        toLatitude: to.latitude, toLongitude: to.longitude,
        departureTime: DateTime.now(),
      );
    } catch (e) { debugPrint('[OngoingTrip] transport options failed: $e'); }
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
    if (!mounted) return;
    if (recommendations.isEmpty) { _message('No in-app transportation option is available for this leg.'); return; }

    TransportRecommendationModel selected = aiTransportBridgeService.recommend(
      options: recommendations, preference: _tripTransportPreference,
    ) ?? recommendations.first;
    final existingId = (current['transport_recommendation_id'] ?? '').toString();
    for (final option in recommendations) {
      if (existingId.isNotEmpty && option.id == existingId) { selected = option; break; }
    }

    TransportRouteMapData? mapData;
    try {
      mapData = await transportMultiDestinationService.buildRecommendationMap(
        from: from, to: to, recommendation: selected,
      );
    } catch (e) { debugPrint('[OngoingTrip] transport map failed: $e'); }

    final leg = TransportMultiDestinationLeg(
      index: stopIndex - 1,
      from: from,
      to: to,
      recommendations: recommendations,
      selectedRecommendation: selected,
      selectedMapData: mapData,
    );
    final chosen = await _showInAppTransportSelector(
      leg: leg, initialSelected: selected, initialMapData: mapData,
    );
    if (chosen == null || !mounted) return;
    aiTransportBridgeService.applyToIncomingStop(stop: current, recommendation: chosen);
    current['transport_manual_override'] = true;
    current['routing_source'] = 'ongoing_transportation_module';
    stops[stopIndex] = current;
    setState(() => itinerary[expandedDay]['stops'] = stops);
  }

  Future<TransportRecommendationModel?> _showInAppTransportSelector({
    required TransportMultiDestinationLeg leg,
    required TransportRecommendationModel initialSelected,
    required TransportRouteMapData? initialMapData,
  }) async {
    TransportRecommendationModel selected = initialSelected;
    TransportRouteMapData? mapData = initialMapData;
    bool loadingMap = false;
    final transportMapController = MapController();

    void fitRoute() {
      if (mapData == null || mapData!.allPoints.isEmpty) return;
      final pts = mapData!.allPoints.map((p) => LatLng(p.latitude, p.longitude)).toList();
      if (pts.length == 1) { transportMapController.move(pts.first, 15); return; }
      transportMapController.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(28)));
    }

    final result = await showModalBottomSheet<TransportRecommendationModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final displayLeg = leg.copyWith(selectedRecommendation: selected, selectedMapData: mapData);
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * .88,
            child: TransportMultiDestinationRouteDetailsWidget(
              leg: displayLeg,
              selected: selected,
              mapData: mapData,
              mapController: transportMapController,
              loadingMap: loadingMap,
              locating: false,
              onMapReady: () => WidgetsBinding.instance.addPostFrameCallback((_) => fitRoute()),
              onFitRoute: fitRoute,
              onCurrentLocation: () async {},
              onRecommendationSelected: (recommendation) async {
                setSheetState(() { selected = recommendation; loadingMap = true; });
                try {
                  final nextMap = await transportMultiDestinationService.buildRecommendationMap(
                    from: leg.from, to: leg.to, recommendation: recommendation,
                  );
                  if (mounted) setSheetState(() => mapData = nextMap);
                } catch (e) { debugPrint('[OngoingTrip] change transport map failed: $e'); }
                finally { if (mounted) setSheetState(() => loadingMap = false); }
              },
              onConfirm: () => Navigator.pop(sheetContext, selected),
            ),
          );
        },
      ),
    );
    transportMapController.dispose();
    return result;
  }

  Future<void> _navigate(
      Map<String, dynamic> place,
      ) async {
    final double lat =
    _double(
      place['latitude'],
    );

    final double lng =
    _double(
      place['longitude'],
    );

    Uri uri;

    if (lat != 0 && lng != 0) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
      );
    } else {
      final String name =
      Uri.encodeComponent(
        _firstString(
          place,
          const [
            'name',
            'address',
          ],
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
      _message(
        'Unable to open maps.',
      );
    }
  }

  Future<void> _showCrowd({
    required String name,
    required Map<String, dynamic> place,
  }) async {
    final String venueId =
    (place['besttime_venue_id'] ?? '')
        .toString()
        .trim();

    final String address =
    (place['address'] ?? '')
        .toString()
        .trim();

    final String city =
    (place['city'] ?? '')
        .toString()
        .trim();

    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(.38),
      builder: (sheetContext) {
        final double screenHeight =
            MediaQuery.sizeOf(sheetContext).height;

        final double screenWidth =
            MediaQuery.sizeOf(sheetContext).width;

        final double sheetHeight =
        (screenHeight * .88).clamp(
          560.0,
          screenHeight - 12,
        );

        return Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: screenWidth,
            height: sheetHeight,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4DAE6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    18,
                    14,
                    10,
                    12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E8),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.groups_rounded,
                          color: orange,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: navy,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Today\'s full-day crowd forecast',
                              style: TextStyle(
                                color: grey,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: navy,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  color: Color(0xFFE9EDF5),
                ),
                Expanded(
                  child: FutureBuilder<CrowdDayResult?>(
                    future: crowdService.getDayCrowdForPlace(
                      placeName: name,
                      venueId: venueId,
                      address: address,
                      city: city,
                      date: DateTime.now(),
                    ),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return _crowdDayLoading();
                      }

                      if (snapshot.hasError) {
                        return _crowdDayUnavailable(
                          title: 'Unable to load crowd forecast',
                          message: snapshot.error.toString(),
                        );
                      }

                      final CrowdDayResult? result = snapshot.data;

                      if (result == null || result.hours.isEmpty) {
                        return _crowdDayUnavailable(
                          title: 'No crowd forecast',
                          message:
                          'BestTime did not return hourly crowd data for this attraction.',
                        );
                      }

                      return _crowdDayBody(result);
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

  Widget _crowdDayLoading() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 3,
              ),
            ),
            SizedBox(height: 14),
            Text(
              'Loading today\'s crowd...',
              style: TextStyle(
                color: navy,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Checking the hourly BestTime forecast',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: grey,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _crowdDayUnavailable({
    required String title,
    required String message,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6FB),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.groups_outlined,
                color: grey,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: navy,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: grey,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _crowdDayBody(CrowdDayResult result) {
    final CrowdVisitWindow? bestWindow =
    crowdService.getBestVisitWindow(result);

    final List<CrowdHour> daytimeHours =
    result.hours
        .where(
          (hour) => !hour.isNextDay && hour.hour >= 6,
    )
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        18,
        18,
        18,
        30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bestWindow != null)
            _bestVisitCard(bestWindow),
          if (bestWindow != null)
            const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Crowd throughout the day',
                  style: TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                result.dayText,
                style: const TextStyle(
                  color: grey,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Lower bars mean fewer visitors',
            style: TextStyle(
              color: grey,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 16),
          if (daytimeHours.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'No hourly crowd data is available.',
                  style: TextStyle(color: grey),
                ),
              ),
            )
          else
            ...daytimeHours.map(_crowdHourRow),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F7FF),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: blue,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Crowd values are relative BestTime foot-traffic patterns, not exact visitor counts. A value of 0 can also represent closed or unavailable hours.',
                    style: TextStyle(
                      color: navy,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bestVisitCard(CrowdVisitWindow window) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFEFFAF1),
            Color(0xFFF4FBFF),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD8EFDE),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.schedule_rounded,
              color: green,
              size: 27,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Best time to visit',
                  style: TextStyle(
                    color: grey,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_formatCrowdHour(window.startHour)} – '
                      '${_formatCrowdHour(window.endHour)}',
                  style: const TextStyle(
                    color: green,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Average crowd ${window.averageScore.round()} / 100',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _crowdHourRow(CrowdHour data) {
    final Color color = _crowdScoreColor(data.score);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(
              _formatCrowdHour(data.hour),
              style: const TextStyle(
                color: navy,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                minHeight: 9,
                value: (data.score / 100).clamp(0.0, 1.0),
                backgroundColor: const Color(0xFFE9EDF5),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 28,
            child: Text(
              '${data.score.round()}',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Text(
              data.score <= 0 ? 'Closed' : data.level,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: data.score <= 0 ? grey : color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _crowdScoreColor(double score) {
    if (score <= 0) {
      return grey;
    }

    if (score <= 30) {
      return green;
    }

    if (score <= 60) {
      return orange;
    }

    return const Color(0xFFE85B5B);
  }

  String _formatCrowdHour(int hour) {
    final int normalized = hour % 24;

    final int displayHour = normalized == 0
        ? 12
        : normalized > 12
        ? normalized - 12
        : normalized;

    final String period = normalized >= 12 ? 'PM' : 'AM';

    return '$displayHour $period';
  }

  Future<void> _confirmComplete() async {
    final int total =
        _allStops.length;

    final int visited =
        _visitedCount;

    final int percentage =
    total <= 0
        ? 0
        : ((visited / total) * 100)
        .round();

    String? reason;

    if (percentage < 100) {
      reason =
      await _chooseCompletionReason(
        percentage,
      );

      if (reason == null) {
        return;
      }
    } else {
      final bool? confirmed =
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title:
            const Text(
              'Complete trip?',
            ),
            content:
            const Text(
              'Great! You completed all planned attractions. This trip will move to Completed Trips.',
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(
                      dialogContext,
                      false,
                    ),
                child:
                const Text(
                  'Cancel',
                ),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(
                      dialogContext,
                      true,
                    ),
                child:
                const Text(
                  'Complete',
                ),
              ),
            ],
          );
        },
      );

      if (confirmed != true) {
        return;
      }
    }

    setState(() {
      completing = true;
    });

    try {
      await service.completeTrip(
        tripId,
        reason: reason,
      );

      if (!mounted) {
        return;
      }

      // Show a proper completion success experience before leaving
      // the ongoing trip page.
      await _showTripCompletedDialog();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(
        true,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to complete trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          completing = false;
        });
      }
    }
  }

  Future<void> _showTripCompletedDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(.42),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              24,
              28,
              24,
              24,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.14),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 160,
                  height: 128,
                  child: Image.asset(
                    'assets/images/ky/reminder_success.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) {
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFFAF1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.emoji_events_rounded,
                          color: green,
                          size: 74,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Trip Completed!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: navy,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Great job! Your $destination adventure has been completed successfully.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: grey,
                    fontSize: 13,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F7FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFDCE7FF),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: green,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _visitedCount >= _allStops.length &&
                              _allStops.isNotEmpty
                              ? 'All planned attractions completed!'
                              : 'Trip saved to Completed Trips.',
                          style: const TextStyle(
                            color: navy,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(
                          dialogContext,
                        ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: const Text(
                      'Continue',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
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
  }

  Future<String?> _chooseCompletionReason(
      int percentage,
      ) async {
    String? selected;

    const reasons = [
      'Plans changed',
      'Not enough time',
      'Attraction was closed',
      'Weather affected the trip',
      'Skipped some attractions',
      'Other',
    ];

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor:
      Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder:
              (context, setSheetState) {
            return Container(
              padding:
              const EdgeInsets.fromLTRB(
                18,
                12,
                18,
                22,
              ),
              decoration:
              const BoxDecoration(
                color: Colors.white,
                borderRadius:
                BorderRadius.vertical(
                  top:
                  Radius.circular(28),
                ),
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD7DDEA,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 16,
                  ),
                  const Text(
                    'Complete Trip',
                    style:
                    TextStyle(
                      color: navy,
                      fontSize: 20,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  Text(
                    'You visited $percentage% of the planned attractions. You can still complete the trip — tell us why some stops were skipped.',
                    style:
                    const TextStyle(
                      color: grey,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(
                    height: 14,
                  ),
                  ...reasons.map(
                        (reason) =>
                        RadioListTile<String>(
                          value: reason,
                          groupValue:
                          selected,
                          dense: true,
                          contentPadding:
                          EdgeInsets.zero,
                          title: Text(
                            reason,
                            style:
                            const TextStyle(
                              color: navy,
                              fontSize: 13,
                              fontWeight:
                              FontWeight.w600,
                            ),
                          ),
                          onChanged:
                              (value) {
                            setSheetState(
                                  () {
                                selected =
                                    value;
                              },
                            );
                          },
                        ),
                  ),
                  const SizedBox(
                    height: 8,
                  ),
                  SizedBox(
                    width:
                    double.infinity,
                    height: 50,
                    child:
                    ElevatedButton(
                      onPressed:
                      selected == null
                          ? null
                          : () =>
                          Navigator.pop(
                            sheetContext,
                            selected,
                          ),
                      style:
                      ElevatedButton.styleFrom(
                        backgroundColor:
                        green,
                        foregroundColor:
                        Colors.white,
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            18,
                          ),
                        ),
                      ),
                      child:
                      const Text(
                        'Complete Trip',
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

  Future<void> _confirmSoftDelete() async {
    String? selected;

    const reasons = [
      'Created by mistake',
      'Duplicate trip',
      'Plans cancelled',
      'Travel dates changed',
      'No longer needed',
      'Other',
    ];

    final String? reason =
    await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor:
      Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder:
              (context, setSheetState) {
            return Container(
              padding:
              const EdgeInsets.fromLTRB(
                18,
                12,
                18,
                22,
              ),
              decoration:
              const BoxDecoration(
                color: Colors.white,
                borderRadius:
                BorderRadius.vertical(
                  top:
                  Radius.circular(28),
                ),
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD7DDEA,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 16,
                  ),
                  const Text(
                    'Delete Trip?',
                    style:
                    TextStyle(
                      color: navy,
                      fontSize: 20,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  const Text(
                    'The trip will be hidden, but its data will not be permanently deleted.',
                    style:
                    TextStyle(
                      color: grey,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(
                    height: 12,
                  ),
                  ...reasons.map(
                        (reason) =>
                        RadioListTile<String>(
                          value: reason,
                          groupValue:
                          selected,
                          dense: true,
                          contentPadding:
                          EdgeInsets.zero,
                          title: Text(
                            reason,
                            style:
                            const TextStyle(
                              color: navy,
                              fontSize: 13,
                            ),
                          ),
                          onChanged:
                              (value) {
                            setSheetState(
                                  () {
                                selected =
                                    value;
                              },
                            );
                          },
                        ),
                  ),
                  const SizedBox(
                    height: 8,
                  ),
                  SizedBox(
                    width:
                    double.infinity,
                    height: 50,
                    child:
                    ElevatedButton(
                      onPressed:
                      selected == null
                          ? null
                          : () =>
                          Navigator.pop(
                            sheetContext,
                            selected,
                          ),
                      style:
                      ElevatedButton.styleFrom(
                        backgroundColor:
                        Colors.redAccent,
                        foregroundColor:
                        Colors.white,
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            18,
                          ),
                        ),
                      ),
                      child:
                      const Text(
                        'Delete Trip',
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

    if (reason == null ||
        !mounted) {
      return;
    }

    try {
      await service.softDeleteTrip(
        tripId: tripId,
        reason: reason,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(
        true,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to delete trip: $e',
      );
    }
  }

  int _currentDayIndex(
      int dayCount,
      ) {
    if (dayCount <= 0) {
      return 0;
    }

    final rawStart =
    widget.trip['start_date'];

    if (rawStart == null) {
      return 0;
    }

    final start =
    DateTime.tryParse(
      rawStart.toString(),
    );

    if (start == null) {
      return 0;
    }

    final now =
    DateTime.now();

    final today =
    DateTime(
      now.year,
      now.month,
      now.day,
    );

    final tripStart =
    DateTime(
      start.year,
      start.month,
      start.day,
    );

    final index =
        today
            .difference(
          tripStart,
        )
            .inDays;

    if (index < 0) {
      return 0;
    }

    if (index >= dayCount) {
      return dayCount - 1;
    }

    return index;
  }

  // ============================================================
  // DATA HELPERS
  // ============================================================

  String _resolvePlaceId(
      Map<String, dynamic> stop,
      ) {
    final Map<String, dynamic> place = _placeMap(stop);

    final List<dynamic> candidates = <dynamic>[
      place['id'],
      place['place_id'],
      place['destination_place_id'],
      stop['place_id'],
      stop['destination_place_id'],
      stop['place'] is Map ? (stop['place'] as Map)['id'] : null,
      stop['places'] is Map ? (stop['places'] as Map)['id'] : null,
    ];

    for (final dynamic raw in candidates) {
      final String value = raw?.toString().trim() ?? '';

      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }

    return '';
  }

  String _resolveItineraryItemId(
      Map<String, dynamic> stop,
      ) {
    final List<dynamic> candidates = <dynamic>[
      stop['itinerary_item_id'],
      stop['item_id'],
      stop['trip_itinerary_item_id'],
    ];

    for (final dynamic raw in candidates) {
      final String value = raw?.toString().trim() ?? '';

      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }

    final String fallback = stop['id']?.toString().trim() ?? '';

    if (fallback.isNotEmpty && fallback != _resolvePlaceId(stop)) {
      return fallback;
    }

    return '';
  }

  bool _isCheckedStop(
      Map<String, dynamic> stop,
      ) {
    final String placeId =
    _resolvePlaceId(stop);

    final String itemId =
    _resolveItineraryItemId(stop);

    return _isCheckedIn(
      placeId,
      itemId,
    );
  }

  bool _isCheckedIn(
      String placeId,
      String itemId,
      ) {
    return checkIns.any(
          (row) {
        final String p =
        _firstString(
          row,
          const [
            'place_id',
            'destination_place_id',
          ],
        );

        final String i =
        _firstString(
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
      if (_isCheckedStop(stop)) {
        count++;
      }
    }

    return count;
  }

  Map<String, dynamic> _placeMap(
      Map<String, dynamic> stop,
      ) {
    final dynamic rawPlace =
    stop['place'];

    if (rawPlace is Map) {
      return Map<String, dynamic>.from(
        rawPlace,
      );
    }

    final dynamic rawPlaces =
    stop['places'];

    if (rawPlaces is Map) {
      return Map<String, dynamic>.from(
        rawPlaces,
      );
    }

    return stop;
  }

  String _placeName(
      Map<String, dynamic> stop,
      ) {
    final place =
    _placeMap(stop);

    final String name =
    _firstString(
      place,
      const [
        'name',
        'place_name',
        'title',
      ],
    );

    return name.isNotEmpty
        ? name
        : 'Attraction';
  }

  String _timeText(
      Map<String, dynamic> stop,
      ) {
    final String start =
    _firstString(
      stop,
      const [
        'start_time',
        'suggested_start_time',
        'arrival_time',
      ],
    );

    final String end =
    _firstString(
      stop,
      const [
        'end_time',
        'suggested_end_time',
        'departure_time',
      ],
    );

    if (start.isNotEmpty &&
        end.isNotEmpty) {
      return '${_shortTime(start)} – ${_shortTime(end)}';
    }

    return _shortTime(start);
  }

  String _travelText(
      Map<String, dynamic> stop,
      ) {
    final int minutes =
    _int(stop['travel_minutes']);

    final double km =
    _double(stop['distance_km']);

    final String rawMode =
    (stop['transport_mode'] ??
        stop['transportation_mode'] ??
        stop['recommended_transport_mode'] ??
        '')
        .toString()
        .trim();

    final String mode =
    rawMode.isEmpty ||
        rawMode.toLowerCase() == 'start'
        ? ''
        : _transportModeLabel(rawMode);

    // IMPORTANT:
    // Do not hide the incoming recommendation only because an older
    // itinerary row has no travel_minutes / distance_km persisted.
    // AI Itinerary / Upcoming already exposes the mode, so Ongoing should
    // show it too.
    if (mode.isEmpty &&
        minutes <= 0 &&
        km <= 0) {
      return '';
    }

    final parts = <String>[
      if (mode.isNotEmpty) mode,
      if (minutes > 0) '$minutes min',
      if (km > 0)
        '${km.toStringAsFixed(1)} km',
    ];

    return parts.join('  •  ');
  }

  String _transportModeLabel(String mode) {
    switch (mode.trim().toLowerCase()) {
      case 'walk':
      case 'walking': return 'Walk';
      case 'public_transport':
      case 'public transport':
      case 'transit':
      case 'bus': return 'Public Transport';
      case 'drive':
      case 'driving':
      case 'car': return 'Drive';
      case 'ferry': return 'Ferry';
      case 'cycle':
      case 'cycling':
      case 'bicycle': return 'Cycle';
      default: return mode;
    }
  }

  IconData _transportIconForStop(Map<String, dynamic> stop, int stopIndex) {
    if (stopIndex == 0) return Icons.place_rounded;
    final value =
    '${stop['transport_mode'] ?? stop['transportation_mode'] ?? stop['recommended_transport_mode'] ?? ''} '
        '${stop['transport_route_summary'] ?? ''}'
        .toLowerCase();
    if (value.contains('ferry')) return Icons.directions_boat_filled_rounded;
    if (value.contains('walk')) return Icons.directions_walk_rounded;
    if (value.contains('cycle') || value.contains('bicycle')) return Icons.directions_bike_rounded;
    if (value.contains('public') || value.contains('transit') || value.contains('bus')) return Icons.directions_bus_rounded;
    if (value.contains('drive') || value.contains('car')) return Icons.directions_car_rounded;
    return Icons.route_rounded;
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

    final int? hour =
    int.tryParse(parts[0]);

    final int? minute =
    int.tryParse(parts[1]);

    if (hour == null ||
        minute == null) {
      return value;
    }

    final int displayHour =
    hour == 0
        ? 12
        : hour > 12
        ? hour - 12
        : hour;

    final String period =
    hour >= 12 ? 'PM' : 'AM';

    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  String _firstString(
      Map<String, dynamic> map,
      List<String> keys,
      ) {
    for (final key in keys) {
      final value = map[key];

      if (value != null &&
          value
              .toString()
              .trim()
              .isNotEmpty) {
        return value
            .toString()
            .trim();
      }
    }

    return '';
  }

  double _double(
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

  int _int(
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
      String text,
      ) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(text),
      ),
    );
  }
}