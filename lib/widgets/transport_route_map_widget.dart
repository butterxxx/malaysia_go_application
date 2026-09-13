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

      if (section.points.length < 2) {
        continue;
      }

      final bool selected = selectedSectionIndex == index;

      result.add(
        Polyline(
          points: section.points.map(_toLatLng).toList(),
          strokeWidth: selected ? 8 : 5,
          color: _sectionColor(section.type),
          borderStrokeWidth: selected ? 2 : 1,
          borderColor: Colors.white,
        ),
      );
    }

    return result;
  }

  Color _sectionColor(TransportRouteMapSectionType type) {
    switch (type) {
      case TransportRouteMapSectionType.walking:
        return Colors.orange;

      case TransportRouteMapSectionType.cycling:
        return const Color(0xFF22A85A);

      case TransportRouteMapSectionType.bus:
        return const Color(0xFF1677FF);

      case TransportRouteMapSectionType.ferry:
        return const Color(0xFF00A8C6);
    }
  }

  List<Marker> _buildMarkers() {
    return data.markers
        .map(
          (TransportRouteMapMarker marker) => Marker(
            point: _toLatLng(marker.point),
            width: 44,
            height: 44,
            child: Tooltip(
              message: marker.title,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _markerColor(marker.type),
                    width: 2.5,
                  ),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 5),
                  ],
                ),
                child: Icon(
                  _markerIcon(marker.type),
                  color: _markerColor(marker.type),
                  size: 22,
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

      case TransportRouteMapMarkerType.linkBikeStation:
        return Icons.directions_bike;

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
        return const Color(0xFF1677FF);

      case TransportRouteMapMarkerType.linkBikeStation:
        return const Color(0xFF22A85A);

      case TransportRouteMapMarkerType.ferryTerminal:
        return const Color(0xFF00A8C6);
    }
  }

  LatLng _toLatLng(TransportRouteMapPoint point) {
    return LatLng(point.latitude, point.longitude);
  }
}
