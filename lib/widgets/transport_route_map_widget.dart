import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_route_map_model.dart';

class TransportRouteMapWidget extends StatelessWidget {
  final MapController mapController;

  final TransportRouteMapData data;

  final int? selectedSectionIndex;

  final VoidCallback onMapReady;

  const TransportRouteMapWidget({
    super.key,
    required this.mapController,
    required this.data,
    required this.selectedSectionIndex,
    required this.onMapReady,
  });

  @override
  Widget build(BuildContext context) {
    final List<TransportRouteMapPoint> points = data.allPoints;

    final LatLng initialCenter = points.isNotEmpty
        ? _toLatLng(points.first)
        : const LatLng(5.4141, 100.3288);

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: initialCenter,
        initialZoom: 13,
        onMapReady: onMapReady,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.malaysia_go',
        ),
        PolylineLayer(polylines: _buildPolylines()),
        MarkerLayer(markers: _buildMarkers()),
        RichAttributionWidget(
          attributions: const [
            TextSourceAttribution('OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }

  List<Polyline> _buildPolylines() {
    final List<Polyline> result = [];

    for (int index = 0; index < data.sections.length; index++) {
      final TransportRouteMapSection section = data.sections[index];

      final bool selected = selectedSectionIndex == index;

      final Color color;

      switch (section.type) {
        case TransportRouteMapSectionType.walking:
          color = Colors.orange;
          break;

        case TransportRouteMapSectionType.bus:
          color = Colors.blue;
          break;

        case TransportRouteMapSectionType.ferry:
          color = Colors.deepPurple;
          break;
      }

      result.add(
        Polyline(
          points: section.points.map(_toLatLng).toList(),
          strokeWidth: selected ? 8 : 5,
          color: color,
        ),
      );
    }

    return result;
  }

  List<Marker> _buildMarkers() {
    return data.markers
        .map(
          (marker) => Marker(
            point: _toLatLng(marker.point),
            width: 44,
            height: 44,
            child: Tooltip(
              message: marker.title,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 5)],
                ),
                child: Icon(
                  _markerIcon(marker.type),
                  color: _markerColor(marker.type),
                ),
              ),
            ),
          ),
        )
        .toList();
  }

  IconData _markerIcon(TransportRouteMapMarkerType type) {
    switch (type) {
      case TransportRouteMapMarkerType.origin:
        return Icons.trip_origin;

      case TransportRouteMapMarkerType.destination:
        return Icons.location_on;

      case TransportRouteMapMarkerType.busStop:
        return Icons.directions_bus;

      case TransportRouteMapMarkerType.ferryTerminal:
        return Icons.directions_boat;
    }
  }

  Color _markerColor(TransportRouteMapMarkerType type) {
    switch (type) {
      case TransportRouteMapMarkerType.origin:
        return Colors.green;

      case TransportRouteMapMarkerType.destination:
        return Colors.red;

      case TransportRouteMapMarkerType.busStop:
        return Colors.blue;

      case TransportRouteMapMarkerType.ferryTerminal:
        return Colors.deepPurple;
    }
  }

  LatLng _toLatLng(TransportRouteMapPoint point) {
    return LatLng(point.latitude, point.longitude);
  }
}
