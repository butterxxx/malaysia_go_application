import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_route_map_model.dart';

class TransportMultiDestinationMapWidget extends StatefulWidget {
  final TransportMultiDestinationPlan plan;

  const TransportMultiDestinationMapWidget({super.key, required this.plan});

  @override
  State<TransportMultiDestinationMapWidget> createState() =>
      _TransportMultiDestinationMapWidgetState();
}

class _TransportMultiDestinationMapWidgetState
    extends State<TransportMultiDestinationMapWidget> {
  final MapController _mapController = MapController();

  bool _mapReady = false;

  @override
  void didUpdateWidget(covariant TransportMultiDestinationMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitRoute();
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<TransportRouteMapPoint> points = _allPoints();

    final LatLng initialCenter = points.isNotEmpty
        ? _toLatLng(points.first)
        : const LatLng(5.4141, 100.3288);

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: initialCenter,
          initialZoom: 12.5,
          onMapReady: () {
            _mapReady = true;

            _fitRoute();
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.malaysia_go',
          ),
          PolylineLayer(polylines: _buildPolylines()),
          MarkerLayer(markers: _buildDestinationMarkers()),
          RichAttributionWidget(
            attributions: const [
              TextSourceAttribution('OpenStreetMap contributors'),
            ],
          ),
        ],
      ),
    );
  }

  List<Polyline> _buildPolylines() {
    final List<Polyline> result = [];

    for (final TransportMultiDestinationLeg leg in widget.plan.legs) {
      final TransportRouteMapData? mapData = leg.selectedMapData;

      if (mapData == null) {
        continue;
      }

      for (final TransportRouteMapSection section in mapData.sections) {
        if (section.points.length < 2) {
          continue;
        }

        result.add(
          Polyline(
            points: section.points.map(_toLatLng).toList(),
            strokeWidth: 5,
            color: _sectionColor(section.type),
            borderStrokeWidth: 1,
            borderColor: Colors.white,
          ),
        );
      }
    }

    return result;
  }

  List<Marker> _buildDestinationMarkers() {
    final List<Marker> markers = [];

    markers.add(
      Marker(
        point: LatLng(
          widget.plan.origin.latitude,
          widget.plan.origin.longitude,
        ),
        width: 52,
        height: 52,
        child: Tooltip(
          message: widget.plan.origin.name,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 5)],
            ),
            padding: const EdgeInsets.all(4),
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFF22A85A),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.trip_origin,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );

    for (
      int index = 0;
      index < widget.plan.optimisedDestinations.length;
      index++
    ) {
      final destination = widget.plan.optimisedDestinations[index];

      markers.add(
        Marker(
          point: LatLng(destination.latitude, destination.longitude),
          width: 52,
          height: 52,
          child: Tooltip(
            message: destination.name,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 5)],
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF1677FF),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return markers;
  }

  Color _sectionColor(TransportRouteMapSectionType type) {
    switch (type) {
      case TransportRouteMapSectionType.walking:
        return const Color(0xFFFF9800);

      case TransportRouteMapSectionType.cycling:
        return const Color(0xFF22A85A);

      case TransportRouteMapSectionType.bus:
        return const Color(0xFF1677FF);

      case TransportRouteMapSectionType.ferry:
        return const Color(0xFF00A8C6);
    }
  }

  List<TransportRouteMapPoint> _allPoints() {
    final List<TransportRouteMapPoint> result =
        List<TransportRouteMapPoint>.from(widget.plan.overviewPoints);

    result.add(
      TransportRouteMapPoint(
        latitude: widget.plan.origin.latitude,
        longitude: widget.plan.origin.longitude,
      ),
    );

    for (final destination in widget.plan.optimisedDestinations) {
      result.add(
        TransportRouteMapPoint(
          latitude: destination.latitude,
          longitude: destination.longitude,
        ),
      );
    }

    return result;
  }

  void _fitRoute() {
    if (!_mapReady) {
      return;
    }

    final List<LatLng> points = _allPoints().map(_toLatLng).toList();

    if (points.length < 2) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(40),
        ),
      );
    });
  }

  LatLng _toLatLng(TransportRouteMapPoint point) {
    return LatLng(point.latitude, point.longitude);
  }
}
