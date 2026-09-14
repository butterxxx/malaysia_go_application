import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/transportation_details_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_route_map_widget.dart';

class TransportationDetailsWidget extends StatelessWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  final double mapHeight;
  final double detailsHeight;

  final TransportationDetailsController controller;

  final bool simpleRouteMode;

  final Future<void> Function() onCurrentLocation;

  final Future<void> Function() onSave;

  final ValueChanged<double> onDragUpdate;

  const TransportationDetailsWidget({
    super.key,
    required this.route,
    required this.originName,
    required this.destinationName,
    required this.mapHeight,
    required this.detailsHeight,
    required this.controller,
    required this.simpleRouteMode,
    required this.onCurrentLocation,
    required this.onSave,
    required this.onDragUpdate,
  });

  @override
  Widget build(BuildContext context) {
    if (simpleRouteMode) {
      return Column(
        children: [
          SizedBox(
            height: mapHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: _SimpleMapRouteCard(
                originName: originName,
                destinationName: destinationName,
                controller: controller,
                onCurrentLocation: onCurrentLocation,
              ),
            ),
          ),
          SizedBox(
            height: detailsHeight,
            child: _SimpleRouteDetailsPanel(
              originName: originName,
              destinationName: destinationName,
              controller: controller,
              onDragUpdate: onDragUpdate,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        SizedBox(
          height: mapHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: _MapRouteCard(
              route: route,
              originName: originName,
              destinationName: destinationName,
              controller: controller,
              onCurrentLocation: onCurrentLocation,
            ),
          ),
        ),
        SizedBox(
          height: detailsHeight,
          child: _RouteDetailsPanel(
            route: route,
            originName: originName,
            destinationName: destinationName,
            controller: controller,
            onSave: onSave,
            onDragUpdate: onDragUpdate,
          ),
        ),
      ],
    );
  }
}

class _SimpleMapRouteCard extends StatelessWidget {
  final String originName;
  final String destinationName;

  final TransportationDetailsController controller;

  final Future<void> Function() onCurrentLocation;

  const _SimpleMapRouteCard({
    required this.originName,
    required this.destinationName,
    required this.controller,
    required this.onCurrentLocation,
  });

  @override
  Widget build(BuildContext context) {
    final String originShort = _shortPlaceName(originName);

    final String destinationShort = _shortPlaceName(destinationName);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.none,
      child: Column(
        children: [
          SizedBox(
            height: 66,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 102, 7),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$originShort → $destinationShort',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF172B4D),
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Shortest route to destination',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF718096),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: -23,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 102,
                      height: 102,
                      child: Image.asset(
                        'assets/images/transport/transporttiger.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _SimpleMapContent(controller: controller),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: _MapRoundButton(
                        icon: Icons.fit_screen_rounded,
                        tooltip: 'View full route',
                        onTap: controller.fitWholeRoute,
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 56,
                      child: _MapRoundButton(
                        icon: controller.locating
                            ? Icons.hourglass_top_rounded
                            : Icons.my_location_rounded,
                        tooltip: 'Current location',
                        onTap: () {
                          onCurrentLocation();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.schedule_rounded,
                    label: 'Estimated Time',
                    value: _simpleDurationText(
                      controller.simpleRouteDurationMinutes,
                    ),
                  ),
                ),
                const _MetricDivider(),
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.location_on_rounded,
                    label: 'Distance',
                    value: _simpleDistanceText(
                      controller.simpleRouteDistanceKm,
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
}

class _SimpleMapContent extends StatelessWidget {
  final TransportationDetailsController controller;

  const _SimpleMapContent({required this.controller});

  @override
  Widget build(BuildContext context) {
    final LatLng center =
        controller.simpleOrigin ?? const LatLng(5.4141, 100.3288);

    if (controller.simpleRouteLoading && controller.simpleRoutePoints.isEmpty) {
      return Container(
        color: const Color(0xFFEAF3FF),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: TransportModuleColors.brightBlue,
        ),
      );
    }

    if (controller.simpleRouteError != null &&
        controller.simpleRoutePoints.isEmpty) {
      return Container(
        color: const Color(0xFFF4F7FB),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.map_outlined,
              color: TransportModuleColors.greyText,
              size: 34,
            ),
            const SizedBox(height: 8),
            Text(
              controller.simpleRouteError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TransportModuleColors.greyText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      );
    }

    final List<Marker> markers = [];

    final LatLng? origin = controller.simpleOrigin;

    final LatLng? destination = controller.simpleDestination;

    if (origin != null) {
      markers.add(
        Marker(
          point: origin,
          width: 38,
          height: 38,
          child: _SimpleMapMarker(
            colour: const Color(0xFF34B667),
            icon: Icons.play_arrow_rounded,
          ),
        ),
      );
    }

    if (destination != null) {
      markers.add(
        Marker(
          point: destination,
          width: 42,
          height: 42,
          child: _SimpleMapMarker(
            colour: const Color(0xFFE23B4D),
            icon: Icons.location_on_rounded,
          ),
        ),
      );
    }

    final LatLng? currentLocation = controller.currentLocation;

    if (currentLocation != null) {
      markers.add(
        Marker(
          point: currentLocation,
          width: 28,
          height: 28,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: TransportModuleColors.brightBlue,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 5),
              ],
            ),
            alignment: Alignment.center,
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: TransportModuleColors.brightBlue,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return FlutterMap(
      mapController: controller.mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 14,
        onMapReady: controller.onMapReady,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.malaysia_go',
        ),
        if (controller.simpleRoutePoints.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: controller.simpleRoutePoints,
                strokeWidth: 5,
                color: TransportModuleColors.primaryBlue,
              ),
            ],
          ),
        MarkerLayer(markers: markers),
        RichAttributionWidget(
          attributions: const [
            TextSourceAttribution('OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }
}

class _SimpleMapMarker extends StatelessWidget {
  final Color colour;
  final IconData icon;

  const _SimpleMapMarker({required this.colour, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
      ),
      child: Container(
        decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }
}

class _SimpleRouteDetailsPanel extends StatelessWidget {
  final String originName;
  final String destinationName;

  final TransportationDetailsController controller;

  final ValueChanged<double> onDragUpdate;

  const _SimpleRouteDetailsPanel({
    required this.originName,
    required this.destinationName,
    required this.controller,
    required this.onDragUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final String originShort = _shortPlaceName(originName);

    final String destinationShort = _shortPlaceName(destinationName);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 16,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (DragUpdateDetails details) {
              onDragUpdate(details.delta.dy);
            },
            child: SizedBox(
              width: double.infinity,
              height: 25,
              child: Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC7D1DE),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 0, 15, 9),
            child: Row(
              children: [
                const Icon(
                  Icons.route_rounded,
                  color: TransportModuleColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Route Overview',
                    style: TextStyle(
                      color: TransportModuleColors.primaryBlue,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  _simpleDurationText(controller.simpleRouteDurationMinutes),
                  style: const TextStyle(
                    color: Color(0xFF26384D),
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE6ECF4)),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _EndpointRow(
                  type: _TimelineType.start,
                  title: 'Start: $originShort',
                ),
                _SimpleRouteRow(
                  durationText: _simpleDurationText(
                    controller.simpleRouteDurationMinutes,
                  ),
                  distanceText: _simpleDistanceText(
                    controller.simpleRouteDistanceKm,
                  ),
                ),
                _EndpointRow(
                  type: _TimelineType.end,
                  title: 'End: $destinationShort',
                  isLast: true,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SimpleRouteRow extends StatelessWidget {
  final String durationText;
  final String distanceText;

  const _SimpleRouteRow({
    required this.durationText,
    required this.distanceText,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 12),
          SizedBox(
            width: 32,
            height: 72,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                ),
                Positioned(
                  top: 23,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: TransportModuleColors.primaryBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.route_rounded,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Container(
              height: 72,
              padding: const EdgeInsets.fromLTRB(0, 10, 12, 8),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF0F3F7))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Shortest Route',
                    style: TextStyle(
                      color: Color(0xFF26384D),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$durationText · $distanceText',
                    style: const TextStyle(
                      color: Color(0xFF718096),
                      fontSize: 10.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapRouteCard extends StatelessWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  final TransportationDetailsController controller;

  final Future<void> Function() onCurrentLocation;

  const _MapRouteCard({
    required this.route,
    required this.originName,
    required this.destinationName,
    required this.controller,
    required this.onCurrentLocation,
  });

  @override
  Widget build(BuildContext context) {
    final String originShort = _shortPlaceName(originName);

    final String destinationShort = _shortPlaceName(destinationName);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.none,
      child: Column(
        children: [
          SizedBox(
            height: 66,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 102, 7),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$originShort → $destinationShort',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF172B4D),
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          route.routeSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF718096),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: -23,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 102,
                      height: 102,
                      child: Image.asset(
                        'assets/images/transport/transporttiger.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  children: [
                    Positioned.fill(child: _MapContent(controller: controller)),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: _MapRoundButton(
                        icon: Icons.fit_screen_rounded,
                        tooltip: 'View full route',
                        onTap: controller.fitWholeRoute,
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 56,
                      child: _MapRoundButton(
                        icon: controller.locating
                            ? Icons.hourglass_top_rounded
                            : Icons.my_location_rounded,
                        tooltip: 'Current location',
                        onTap: () {
                          onCurrentLocation();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.schedule_rounded,
                    label: 'Total Time',
                    value: route.formattedDuration,
                  ),
                ),
                const _MetricDivider(),
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Total Cost',
                    value: _costText(route),
                  ),
                ),
                const _MetricDivider(),
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.location_on_rounded,
                    label: 'Distance',
                    value: route.formattedDistance,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapContent extends StatelessWidget {
  final TransportationDetailsController controller;

  const _MapContent({required this.controller});

  @override
  Widget build(BuildContext context) {
    final routeMapController = controller.routeMapController;

    if (routeMapController.loading) {
      return Container(
        color: const Color(0xFFEAF3FF),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: TransportModuleColors.brightBlue,
        ),
      );
    }

    if (routeMapController.errorMessage != null) {
      return Container(
        color: const Color(0xFFF4F7FB),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.map_outlined,
              color: TransportModuleColors.greyText,
              size: 34,
            ),
            const SizedBox(height: 8),
            Text(
              routeMapController.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TransportModuleColors.greyText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      );
    }

    final TransportRouteMapData? data = routeMapController.routeData;

    if (data == null) {
      return Container(color: const Color(0xFFF4F7FB));
    }

    return TransportRouteMapWidget(
      mapController: controller.mapController,
      data: data,
      selectedSectionIndex: controller.selectedSectionIndex,
      onMapReady: controller.onMapReady,
      currentLocation: controller.currentLocation,
    );
  }
}

class _RouteDetailsPanel extends StatelessWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  final TransportationDetailsController controller;

  final Future<void> Function() onSave;

  final ValueChanged<double> onDragUpdate;

  const _RouteDetailsPanel({
    required this.route,
    required this.originName,
    required this.destinationName,
    required this.controller,
    required this.onSave,
    required this.onDragUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final String originShort = _shortPlaceName(originName);

    final String destinationShort = _shortPlaceName(destinationName);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 16,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (DragUpdateDetails details) {
              onDragUpdate(details.delta.dy);
            },
            child: SizedBox(
              width: double.infinity,
              height: 25,
              child: Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC7D1DE),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 0, 15, 9),
            child: Row(
              children: [
                const Icon(
                  Icons.route_rounded,
                  color: TransportModuleColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Route Overview',
                    style: TextStyle(
                      color: TransportModuleColors.primaryBlue,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  route.formattedDuration,
                  style: const TextStyle(
                    color: Color(0xFF26384D),
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE6ECF4)),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _EndpointRow(
                  type: _TimelineType.start,
                  title: 'Start: $originShort',
                ),
                ...List<Widget>.generate(route.segments.length, (int index) {
                  final TransportJourneySegmentModel segment =
                      route.segments[index];

                  final int? sectionIndex = controller
                      .findSectionIndexForSegment(index);

                  final bool selected =
                      sectionIndex != null &&
                      controller.selectedSectionIndex == sectionIndex;

                  return _SegmentRow(
                    segment: segment,
                    selected: selected,
                    onTap: sectionIndex == null
                        ? null
                        : () {
                            controller.focusSegment(index);
                          },
                  );
                }),
                _EndpointRow(
                  type: _TimelineType.end,
                  title: 'End: $destinationShort',
                  isLast: true,
                ),
                const SizedBox(height: 10),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  height: 1,
                  color: const Color(0xFFE8EDF4),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _ServiceInformationContent(route: route),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: controller.saving
                          ? null
                          : () {
                              onSave();
                            },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: TransportModuleColors.primaryBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: TransportModuleColors
                            .primaryBlue
                            .withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: controller.saving
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.bookmark_border_rounded, size: 19),
                      label: Text(
                        controller.saving ? 'Saving...' : 'Save Route',
                        style: const TextStyle(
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
        ],
      ),
    );
  }
}

class _EndpointRow extends StatelessWidget {
  final _TimelineType type;
  final String title;
  final bool isLast;

  const _EndpointRow({
    required this.type,
    required this.title,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isStart = type == _TimelineType.start;

    final Color color = isStart
        ? const Color(0xFF34B667)
        : const Color(0xFFE23B4D);

    return SizedBox(
      height: 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 12),
          SizedBox(
            width: 32,
            height: 48,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!isStart)
                  Positioned(
                    top: 0,
                    height: 14,
                    child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                  ),
                if (!isLast)
                  Positioned(
                    top: 34,
                    bottom: 0,
                    child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                  ),
                Positioned(
                  top: 13,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isStart
                          ? Icons.play_arrow_rounded
                          : Icons.location_on_rounded,
                      color: Colors.white,
                      size: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 15, right: 12),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF26384D),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentRow extends StatelessWidget {
  final TransportJourneySegmentModel segment;

  final bool selected;

  final VoidCallback? onTap;

  const _SegmentRow({
    required this.segment,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = _segmentColor(segment);

    final String routeText = segment.subtitle.trim();

    final bool isPublicTransport =
        segment.type == TransportJourneySegmentType.publicTransport;

    final String scheduleText = _segmentScheduleText(segment);

    final String metaText = _segmentMeta(segment);

    final double rowHeight = isPublicTransport ? 86 : 72;

    final double markerTop = isPublicTransport ? 30 : 23;

    return Material(
      color: selected ? const Color(0xFFF0F6FF) : Colors.white,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: rowHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 12),
              SizedBox(
                width: 32,
                height: rowHeight,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        color: const Color(0xFFB8C3D1),
                      ),
                    ),
                    Positioned(
                      top: markerTop,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _segmentIcon(segment),
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Container(
                  height: rowHeight,
                  padding: const EdgeInsets.fromLTRB(0, 7, 10, 6),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected
                            ? const Color(0xFFD4E5FF)
                            : const Color(0xFFF0F3F7),
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              segment.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected
                                    ? TransportModuleColors.primaryBlue
                                    : const Color(0xFF26384D),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (onTap != null)
                            Icon(
                              selected
                                  ? Icons.my_location_rounded
                                  : Icons.chevron_right_rounded,
                              size: 18,
                              color: selected
                                  ? TransportModuleColors.brightBlue
                                  : const Color(0xFF9AA8BA),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      if (routeText.isNotEmpty)
                        Text(
                          routeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF66778A),
                            fontSize: 10.3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (routeText.isNotEmpty) const SizedBox(height: 2),
                      if (scheduleText.isNotEmpty) ...[
                        Text(
                          scheduleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: TransportModuleColors.primaryBlue,
                            fontSize: 9.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        metaText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF98A5B5),
                          fontSize: 9.8,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceInformationContent extends StatelessWidget {
  final TransportRecommendationModel route;

  const _ServiceInformationContent({required this.route});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: TransportModuleColors.primaryBlue,
              size: 18,
            ),
            SizedBox(width: 7),
            Text(
              'Service Information',
              style: TextStyle(
                color: TransportModuleColors.primaryBlue,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        _InformationRow(
          icon: Icons.schedule_rounded,
          title: 'Estimated Arrival',
          value: route.formattedArrival,
        ),
        if (route.mode == TransportRecommendationMode.publicTransport) ...[
          const SizedBox(height: 9),
          _InformationRow(
            icon: Icons.swap_horiz_rounded,
            title: 'Transfer',
            value: route.transferCount == 0
                ? 'No Transfer'
                : route.transferCount == 1
                ? '1 Transfer'
                : '${route.transferCount} Transfers',
          ),
          const SizedBox(height: 9),
          _InformationRow(
            icon: Icons.directions_bus_rounded,
            title: 'Bus Distance',
            value: '${route.busDistanceKm.toStringAsFixed(1)} km',
          ),
        ],
        const SizedBox(height: 9),
        _InformationRow(
          icon: Icons.directions_walk_rounded,
          title: 'Walking Distance',
          value: '${route.walkingDistanceKm.toStringAsFixed(1)} km',
        ),
        if (route.cyclingDistanceKm > 0) ...[
          const SizedBox(height: 9),
          _InformationRow(
            icon: Icons.directions_bike_rounded,
            title: 'Cycling Distance',
            value: '${route.cyclingDistanceKm.toStringAsFixed(1)} km',
          ),
        ],
      ],
    );
  }
}

class _InformationRow extends StatelessWidget {
  final IconData icon;

  final String title;
  final String value;

  const _InformationRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: TransportModuleColors.primaryBlue, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF26384D),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF718096),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;

  final String label;
  final String value;

  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF3FF),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 15,
              color: TransportModuleColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF7B899B),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF172B4D),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: const Color(0xFFE4EBF4));
  }
}

class _MapRoundButton extends StatelessWidget {
  final IconData icon;

  final String tooltip;

  final VoidCallback onTap;

  const _MapRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        elevation: 3,
        shadowColor: const Color(0x33000000),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              color: TransportModuleColors.primaryBlue,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }
}

enum _TimelineType { start, end }

String _segmentScheduleText(TransportJourneySegmentModel segment) {
  if (segment.type != TransportJourneySegmentType.publicTransport) {
    return '';
  }

  final List<String> parts = [];

  if (segment.departureTime != null) {
    parts.add('Next bus ${_formatTime(segment.departureTime!)}');
  }

  if (segment.waitMinutes > 0) {
    parts.add('${segment.waitMinutes.round()} min wait');
  }

  return parts.join(' · ');
}

String _segmentMeta(TransportJourneySegmentModel segment) {
  final List<String> parts = [];

  if (segment.type != TransportJourneySegmentType.publicTransport &&
      segment.waitMinutes > 0) {
    parts.add('${segment.waitMinutes.round()} min wait');
  }

  if (segment.travelMinutes > 0) {
    parts.add('${segment.travelMinutes.round()} min');
  }

  if (segment.distanceKm > 0) {
    parts.add(segment.formattedDistance);
  }

  if (segment.type == TransportJourneySegmentType.publicTransport) {
    parts.add(segment.formattedCost);
  }

  return parts.join(' · ');
}

String _formatTime(DateTime time) {
  final DateTime localTime = time.toLocal();

  final int hour = localTime.hour;

  final int displayHour = hour == 0
      ? 12
      : hour > 12
      ? hour - 12
      : hour;

  final String minute = localTime.minute.toString().padLeft(2, '0');

  final String period = hour >= 12 ? 'PM' : 'AM';

  return '$displayHour:$minute $period';
}

IconData _segmentIcon(TransportJourneySegmentModel segment) {
  switch (segment.type) {
    case TransportJourneySegmentType.walking:
      return Icons.directions_walk_rounded;

    case TransportJourneySegmentType.transfer:
      return Icons.swap_horiz_rounded;

    case TransportJourneySegmentType.cycling:
      return Icons.directions_bike_rounded;

    case TransportJourneySegmentType.publicTransport:
      final String service = segment.serviceNumber?.trim().toLowerCase() ?? '';

      if (service == 'ferry' || segment.title.toLowerCase().contains('ferry')) {
        return Icons.directions_boat_rounded;
      }

      return Icons.directions_bus_rounded;
  }
}

Color _segmentColor(TransportJourneySegmentModel segment) {
  switch (segment.type) {
    case TransportJourneySegmentType.walking:
      return const Color(0xFFFFA31A);

    case TransportJourneySegmentType.transfer:
      return const Color(0xFF8854D0);

    case TransportJourneySegmentType.cycling:
      return const Color(0xFF2AAA59);

    case TransportJourneySegmentType.publicTransport:
      final String service = segment.serviceNumber?.trim().toLowerCase() ?? '';

      if (service == 'ferry' || segment.title.toLowerCase().contains('ferry')) {
        return const Color(0xFF00A8C6);
      }

      return const Color(0xFF1269E8);
  }
}

String _shortPlaceName(String value) {
  String name = value.trim();

  if (name.contains(',')) {
    name = name.split(',').first.trim();
  }

  if (name.toLowerCase() == 'queensbay mall') {
    return 'Queensbay';
  }

  return name;
}

String _costText(TransportRecommendationModel route) {
  final double? cost = route.estimatedCost;

  if (cost == null) {
    return 'RM --';
  }

  if (cost <= 0) {
    return 'Free';
  }

  return 'RM ${cost.toStringAsFixed(2)}';
}

String _simpleDurationText(double minutes) {
  if (minutes <= 0) {
    return '--';
  }

  final int rounded = minutes.round();

  if (rounded < 60) {
    return '$rounded min';
  }

  final int hours = rounded ~/ 60;

  final int remaining = rounded % 60;

  if (remaining == 0) {
    return '$hours hr';
  }

  return '$hours hr $remaining min';
}

String _simpleDistanceText(double distanceKm) {
  if (distanceKm <= 0) {
    return '--';
  }

  if (distanceKm < 1) {
    return '${(distanceKm * 1000).round()} m';
  }

  return '${distanceKm.toStringAsFixed(1)} km';
}
