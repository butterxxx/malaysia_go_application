
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ongoing_trip_service.dart';
import '../services/crowd_service.dart';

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
    (place['id'] ??
        stop['place_id'] ??
        '')
        .toString();

    final String itemId =
    (stop['itinerary_item_id'] ??
        stop['id'] ??
        '')
        .toString();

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
                        Icons
                            .directions_car_filled_rounded,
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
              placeId: placeId,
              name: name,
              place: place,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _miniAction(
            Icons
                .directions_bus_rounded,
            'Transport',
                () => _navigate(place),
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
      _message(
        'This itinerary item has no place_id.',
      );
      return;
    }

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

      await _load();

      if (!mounted) {
        return;
      }

      if (result.alreadyCheckedIn) {
        _message(
          'You already checked in here.',
        );
        return;
      }

      _showRewardDialog(
        xp: result.xpAwarded,
        points:
        result.pointsAwarded,
      );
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

  void _showRewardDialog({
    required int xp,
    required int points,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
          ),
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
                  '🎉',
                  style: TextStyle(
                    fontSize: 46,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Check-in Complete!',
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
                Text(
                  '+$xp XP   •   +$points Points',
                  style:
                  const TextStyle(
                    color: purple,
                    fontSize: 14,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width:
                  double.infinity,
                  child:
                  ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(
                          dialogContext,
                        ),
                    style:
                    ElevatedButton.styleFrom(
                      backgroundColor:
                      blue,
                      foregroundColor:
                      Colors.white,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          16,
                        ),
                      ),
                    ),
                    child:
                    const Text(
                      'Continue',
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
    required String placeId,
    required String name,
    required Map<String, dynamic> place,
  }) async {
    final String venueId =
    (place['besttime_venue_id'] ?? '')
        .toString()
        .trim();

    // Open the responsive sheet immediately so the user sees
    // loading feedback while BestTime is being requested.
    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor:
      Colors.transparent,
      barrierColor:
      Colors.black.withOpacity(.38),
      builder: (sheetContext) {
        final double screenHeight =
            MediaQuery.sizeOf(
              sheetContext,
            ).height;

        final double screenWidth =
            MediaQuery.sizeOf(
              sheetContext,
            ).width;

        // Responsive: tall enough to feel like a proper detail panel
        // on phones, but never exceeds the safe screen area.
        final double sheetHeight =
        (screenHeight * .82).clamp(
          480.0,
          screenHeight - 18,
        );

        return Align(
          alignment:
          Alignment.bottomCenter,
          child: Container(
            width: screenWidth,
            height: sheetHeight,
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
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFD4DAE6,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                ),
                Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    18,
                    14,
                    12,
                    12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration:
                        BoxDecoration(
                          color:
                          const Color(
                            0xFFFFF3E8,
                          ),
                          borderRadius:
                          BorderRadius.circular(
                            14,
                          ),
                        ),
                        child:
                        const Icon(
                          Icons
                              .groups_rounded,
                          color: orange,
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
                              maxLines: 1,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                              style:
                              const TextStyle(
                                color: navy,
                                fontSize: 17,
                                fontWeight:
                                FontWeight
                                    .w900,
                              ),
                            ),
                            const SizedBox(
                              height: 2,
                            ),
                            const Text(
                              'Live crowd information',
                              style:
                              TextStyle(
                                color: grey,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            Navigator.pop(
                              sheetContext,
                            ),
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
                  color:
                  Color(0xFFE9EDF5),
                ),
                Expanded(
                  child: FutureBuilder<
                      CrowdResult?>(
                    future: crowdService
                        .getCurrentCrowdForPlace(
                      placeId:
                      placeId,
                      placeName:
                      name,
                      venueId:
                      venueId,
                      latitude:
                      _double(
                        place['latitude'],
                      ),
                      longitude:
                      _double(
                        place['longitude'],
                      ),
                      city:
                      place['city']
                          ?.toString(),
                      address:
                      place['address']
                          ?.toString(),
                    ),
                    builder:
                        (context, snapshot) {
                      if (snapshot
                          .connectionState ==
                          ConnectionState
                              .waiting) {
                        return _crowdLoadingBody();
                      }

                      if (snapshot.hasError) {
                        return _crowdUnavailableBody(
                          title:
                          'Unable to load crowd data',
                          message:
                          'Please try again later.',
                        );
                      }

                      final CrowdResult?
                      result =
                          snapshot.data;

                      if (result == null) {
                        return _crowdUnavailableBody(
                          title:
                          'No live crowd forecast',
                          message:
                          'No matching BestTime venue or live crowd forecast was found near this attraction.',
                        );
                      }

                      return _crowdResultBody(
                        result,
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

  Widget _crowdLoadingBody() {
    return const Center(
      child: Padding(
        padding:
        EdgeInsets.all(24),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            SizedBox(
              width: 34,
              height: 34,
              child:
              CircularProgressIndicator(
                strokeWidth: 3,
              ),
            ),
            SizedBox(height: 14),
            Text(
              'Checking current crowd...',
              style: TextStyle(
                color: navy,
                fontSize: 13,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Getting the latest BestTime forecast',
              textAlign:
              TextAlign.center,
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

  Widget _crowdUnavailableBody({
    required String title,
    required String message,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding:
        const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 74,
              height: 74,
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFF4F6FB,
                ),
                borderRadius:
                BorderRadius.circular(
                  24,
                ),
              ),
              child: const Icon(
                Icons
                    .groups_outlined,
                color: grey,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color: navy,
                fontSize: 17,
                fontWeight:
                FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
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

  Widget _crowdResultBody(
      CrowdResult result,
      ) {
    final String level =
        result.crowdLevel;

    final Color levelColor =
    _crowdLevelColor(level);

    final Color levelBg =
    _crowdLevelBackground(
      level,
    );

    final String intensity =
    result.intensityText.trim();

    final String relativeScore =
    result.crowdScore
        .round()
        .toString();

    return SingleChildScrollView(
      padding:
      const EdgeInsets.fromLTRB(
        18,
        20,
        18,
        30,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.all(
              18,
            ),
            decoration: BoxDecoration(
              color: levelBg,
              borderRadius:
              BorderRadius.circular(
                22,
              ),
              border: Border.all(
                color: levelColor
                    .withOpacity(.18),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  alignment:
                  Alignment.center,
                  decoration:
                  BoxDecoration(
                    color:
                    Colors.white,
                    shape:
                    BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: levelColor
                            .withOpacity(
                          .10,
                        ),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Icon(
                    _crowdLevelIcon(
                      level,
                    ),
                    color:
                    levelColor,
                    size: 30,
                  ),
                ),
                const SizedBox(
                  width: 14,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      const Text(
                        'Current Crowd',
                        style:
                        TextStyle(
                          color: grey,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(
                        height: 3,
                      ),
                      Text(
                        level,
                        style:
                        TextStyle(
                          color:
                          levelColor,
                          fontSize: 24,
                          fontWeight:
                          FontWeight
                              .w900,
                        ),
                      ),
                      if (intensity
                          .isNotEmpty) ...[
                        const SizedBox(
                          height: 3,
                        ),
                        Text(
                          intensity,
                          style:
                          const TextStyle(
                            color: navy,
                            fontSize: 11.5,
                            fontWeight:
                            FontWeight
                                .w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Relative crowd intensity',
            style: TextStyle(
              color: navy,
              fontSize: 13,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
            child:
            LinearProgressIndicator(
              minHeight: 10,
              value:
              (result.crowdScore /
                  100)
                  .clamp(
                0.0,
                1.0,
              ),
              backgroundColor:
              const Color(
                0xFFE9EDF5,
              ),
              valueColor:
              AlwaysStoppedAnimation<
                  Color>(
                levelColor,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              const Text(
                'Quiet',
                style: TextStyle(
                  color: grey,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              Text(
                '$relativeScore / 100',
                style:
                TextStyle(
                  color: levelColor,
                  fontSize: 11,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
              const Spacer(),
              const Text(
                'Busy',
                style: TextStyle(
                  color: grey,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _crowdInfoRow(
            icon:
            Icons.schedule_rounded,
            title:
            'Forecast hour',
            value:
            _formatCrowdHour(
              result.hour,
            ),
          ),
          const SizedBox(height: 10),
          _crowdInfoRow(
            icon:
            Icons.analytics_outlined,
            title: 'Source',
            value: result.source ==
                'besttime'
                ? 'BestTime'
                : result.source,
          ),
          const SizedBox(height: 10),
          _crowdInfoRow(
            icon:
            Icons.refresh_rounded,
            title: 'Updated',
            value:
            _relativeFetchedTime(
              result.fetchedAt,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.all(
              13,
            ),
            decoration: BoxDecoration(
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
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons
                      .info_outline_rounded,
                  color: blue,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Crowd intensity is a relative BestTime indicator, not an exact percentage of visitors.',
                    style:
                    TextStyle(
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

  Widget _crowdInfoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFFAFBFE,
        ),
        borderRadius:
        BorderRadius.circular(14),
        border: Border.all(
          color:
          const Color(
            0xFFE9EDF5,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: blue,
            size: 18,
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style:
            const TextStyle(
              color: grey,
              fontSize: 11,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow:
              TextOverflow.ellipsis,
              textAlign:
              TextAlign.right,
              style:
              const TextStyle(
                color: navy,
                fontSize: 11.5,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _crowdLevelColor(
      String level,
      ) {
    switch (level
        .toLowerCase()) {
      case 'low':
        return green;
      case 'high':
        return const Color(
          0xFFE85B5B,
        );
      default:
        return orange;
    }
  }

  Color _crowdLevelBackground(
      String level,
      ) {
    switch (level
        .toLowerCase()) {
      case 'low':
        return const Color(
          0xFFF0FAF2,
        );
      case 'high':
        return const Color(
          0xFFFFF2F2,
        );
      default:
        return const Color(
          0xFFFFF8EC,
        );
    }
  }

  IconData _crowdLevelIcon(
      String level,
      ) {
    switch (level
        .toLowerCase()) {
      case 'low':
        return Icons
            .sentiment_satisfied_alt_rounded;
      case 'high':
        return Icons
            .groups_3_rounded;
      default:
        return Icons
            .groups_2_rounded;
    }
  }

  String _formatCrowdHour(
      int hour,
      ) {
    final int normalized =
    hour.clamp(0, 23);

    final int displayHour =
    normalized == 0
        ? 12
        : normalized > 12
        ? normalized - 12
        : normalized;

    final String period =
    normalized >= 12
        ? 'PM'
        : 'AM';

    return '$displayHour:00 $period';
  }

  String _relativeFetchedTime(
      DateTime fetchedAt,
      ) {
    final Duration difference =
    DateTime.now().difference(
      fetchedAt,
    );

    if (difference.inMinutes < 1) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }

    return '${difference.inHours} hr ago';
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

  bool _isCheckedStop(
      Map<String, dynamic> stop,
      ) {
    final place =
    _placeMap(stop);

    final String placeId =
    (place['id'] ??
        stop['place_id'] ??
        '')
        .toString();

    final String itemId =
    (stop['itinerary_item_id'] ??
        stop['id'] ??
        '')
        .toString();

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
    _int(
      stop['travel_minutes'],
    );

    final double km =
    _double(
      stop['distance_km'],
    );

    if (minutes <= 0 &&
        km <= 0) {
      return '';
    }

    final String minuteText =
    minutes > 0
        ? '$minutes min'
        : '';

    final String kmText =
    km > 0
        ? '${km.toStringAsFixed(km < 1 ? 1 : 1)} km'
        : '';

    if (minuteText.isNotEmpty &&
        kmText.isNotEmpty) {
      return '$minuteText  •  $kmText';
    }

    return minuteText.isNotEmpty
        ? minuteText
        : kmText;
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

