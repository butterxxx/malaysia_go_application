/*
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/transport_route_map_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../widgets/transport_route_map_widget.dart';

class TransportRouteMapPage extends StatefulWidget {
  final TransportRecommendationModel recommendation;

  final String originName;
  final double originLatitude;
  final double originLongitude;

  final String destinationName;
  final double destinationLatitude;
  final double destinationLongitude;

  const TransportRouteMapPage({
    super.key,
    required this.recommendation,
    required this.originName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationName,
    required this.destinationLatitude,
    required this.destinationLongitude,
  });

  @override
  State<TransportRouteMapPage> createState() => _TransportRouteMapPageState();
}

class _TransportRouteMapPageState extends State<TransportRouteMapPage> {
  final MapController _mapController = MapController();

  late final TransportRouteMapController _controller;

  bool _mapReady = false;

  @override
  void initState() {
    super.initState();

    _controller = TransportRouteMapController();

    _controller.addListener(_onControllerChanged);

    _load();
  }

  Future<void> _load() async {
    await _controller.loadRoute(
      recommendation: widget.recommendation,
      originName: widget.originName,
      originLatitude: widget.originLatitude,
      originLongitude: widget.originLongitude,
      destinationName: widget.destinationName,
      destinationLatitude: widget.destinationLatitude,
      destinationLongitude: widget.destinationLongitude,
    );

    _fitWholeRoute();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onMapReady() {
    _mapReady = true;

    _fitWholeRoute();
  }

  void _fitWholeRoute() {
    if (!_mapReady) {
      return;
    }

    final TransportRouteMapData? data = _controller.routeData;

    if (data == null || data.allPoints.length < 2) {
      return;
    }

    final List<LatLng> points = data.allPoints
        .map(
          (TransportRouteMapPoint point) =>
              LatLng(point.latitude, point.longitude),
        )
        .toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(45, 90, 45, 280),
        ),
      );
    });
  }

  void _focusSection(int sectionIndex) {
    final TransportRouteMapData? data = _controller.routeData;

    if (data == null ||
        sectionIndex < 0 ||
        sectionIndex >= data.sections.length) {
      return;
    }

    final TransportRouteMapSection section = data.sections[sectionIndex];

    _controller.selectSection(sectionIndex);

    final List<LatLng> points = section.points
        .map(
          (TransportRouteMapPoint point) =>
              LatLng(point.latitude, point.longitude),
        )
        .toList();

    if (points.isEmpty) {
      return;
    }

    if (points.length == 1) {
      _mapController.move(points.first, 16);

      return;
    }

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(70),
      ),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);

    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(child: _buildMapArea()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _roundButton(
                    icon: Icons.arrow_back,
                    onPressed: () {
                      Navigator.pop(context);
                    },
                  ),
                  const Spacer(),
                  _roundButton(
                    icon: Icons.fit_screen,
                    onPressed: _fitWholeRoute,
                  ),
                ],
              ),
            ),
          ),
          if (!_controller.loading && _controller.routeData != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: _buildBottomPanel(),
            ),
        ],
      ),
    );
  }

  Widget _buildMapArea() {
    if (_controller.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_controller.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined, size: 56),
              const SizedBox(height: 16),
              Text(_controller.errorMessage!),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Try Again')),
            ],
          ),
        ),
      );
    }

    final TransportRouteMapData? data = _controller.routeData;

    if (data == null) {
      return const SizedBox();
    }

    return TransportRouteMapWidget(
      mapController: _mapController,
      data: data,
      selectedSectionIndex: _controller.selectedSectionIndex,
      onMapReady: _onMapReady,
    );
  }

  Widget _buildBottomPanel() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 340),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 16,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 42,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Route Navigation',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.recommendation.routeSummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      widget.recommendation.formattedDuration,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.recommendation.formattedCost,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: widget.recommendation.segments.length,
              itemBuilder: (BuildContext context, int index) {
                final TransportJourneySegmentModel segment =
                    widget.recommendation.segments[index];

                return _buildSegmentTile(segment, index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTile(
    TransportJourneySegmentModel segment,
    int segmentIndex,
  ) {
    final int? sectionIndex = _controller.findSectionIndexForSegment(
      segmentIndex,
    );

    return ListTile(
      dense: true,
      leading: CircleAvatar(
        backgroundColor: _segmentBackgroundColor(segment),
        child: Icon(
          _segmentIcon(segment),
          size: 20,
          color: _segmentColor(segment),
        ),
      ),
      title: Text(
        segment.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(_segmentSubtitle(segment)),
      trailing: sectionIndex == null
          ? null
          : const Icon(Icons.my_location, size: 18),
      onTap: sectionIndex == null
          ? null
          : () {
              _focusSection(sectionIndex);
            },
    );
  }

  String _segmentSubtitle(TransportJourneySegmentModel segment) {
    final List<String> parts = [];

    if (segment.subtitle.trim().isNotEmpty) {
      parts.add(segment.subtitle);
    }

    if (segment.distanceKm > 0) {
      if (segment.distanceKm < 1) {
        parts.add('${(segment.distanceKm * 1000).round()} m');
      } else {
        parts.add('${segment.distanceKm.toStringAsFixed(1)} km');
      }
    }

    if (segment.totalMinutes > 0) {
      parts.add('${segment.totalMinutes.round()} min');
    }

    return parts.join(' · ');
  }

  IconData _segmentIcon(TransportJourneySegmentModel segment) {
    switch (segment.type) {
      case TransportJourneySegmentType.walking:
        return Icons.directions_walk;

      case TransportJourneySegmentType.transfer:
        return Icons.sync_alt;

      case TransportJourneySegmentType.cycling:
        return Icons.directions_bike;

      case TransportJourneySegmentType.publicTransport:
        final String service = segment.serviceNumber?.toLowerCase() ?? '';

        if (service == 'ferry' ||
            segment.title.toLowerCase().contains('ferry')) {
          return Icons.directions_boat;
        }

        return Icons.directions_bus;
    }
  }

  Color _segmentColor(TransportJourneySegmentModel segment) {
    switch (segment.type) {
      case TransportJourneySegmentType.walking:
        return const Color(0xFFFF9800);

      case TransportJourneySegmentType.transfer:
        return const Color(0xFF8854D0);

      case TransportJourneySegmentType.cycling:
        return const Color(0xFF22A85A);

      case TransportJourneySegmentType.publicTransport:
        final String service = segment.serviceNumber?.toLowerCase() ?? '';

        if (service == 'ferry' ||
            segment.title.toLowerCase().contains('ferry')) {
          return const Color(0xFF00A8C6);
        }

        return const Color(0xFF1677FF);
    }
  }

  Color _segmentBackgroundColor(TransportJourneySegmentModel segment) {
    switch (segment.type) {
      case TransportJourneySegmentType.walking:
        return const Color(0xFFFFF3E0);

      case TransportJourneySegmentType.transfer:
        return const Color(0xFFF3EAFB);

      case TransportJourneySegmentType.cycling:
        return const Color(0xFFE8F7EE);

      case TransportJourneySegmentType.publicTransport:
        final String service = segment.serviceNumber?.toLowerCase() ?? '';

        if (service == 'ferry' ||
            segment.title.toLowerCase().contains('ferry')) {
          return const Color(0xFFE5F8FA);
        }

        return const Color(0xFFEAF3FF);
    }
  }

  Widget _roundButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.white,
      elevation: 4,
      shape: const CircleBorder(),
      child: IconButton(onPressed: onPressed, icon: Icon(icon)),
    );
  }
}
*/
