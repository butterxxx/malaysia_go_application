import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_route_map_model.dart';

class TransportRouteMapWidget extends StatelessWidget {
  final MapController mapController;

  final TransportRouteMapData data;

  final int? selectedSectionIndex;

  final VoidCallback onMapReady;

  final LatLng? currentLocation;

  const TransportRouteMapWidget({
    super.key,
    required this.mapController,
    required this.data,
    required this.selectedSectionIndex,
    required this.onMapReady,
    this.currentLocation,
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

      if (index < data.sections.length - 1) {
        final TransportRouteMapSection next = data.sections[index + 1];

        if (next.points.isEmpty) {
          continue;
        }

        final LatLng currentEnd = _toLatLng(section.points.last);

        final LatLng nextStart = _toLatLng(next.points.first);

        final double gapKm = const Distance().as(
          LengthUnit.Kilometer,
          currentEnd,
          nextStart,
        );

        if (gapKm > 0.005 && gapKm <= 0.30) {
          result.add(
            Polyline(
              points: [currentEnd, nextStart],
              strokeWidth: 5,
              color: _sectionColor(next.type),
              borderStrokeWidth: 1,
              borderColor: Colors.white,
            ),
          );
        }
      }
    }

    return result;
  }

  List<Marker> _buildMarkers() {
    final List<Marker> markers = data.markers.map((
      TransportRouteMapMarker marker,
    ) {
      final bool endpoint =
          marker.type == TransportRouteMapMarkerType.origin ||
          marker.type == TransportRouteMapMarkerType.destination;

      final Color color = _markerColor(marker.type);

      return Marker(
        point: _toLatLng(marker.point),
        width: 44,
        height: 44,
        child: Tooltip(
          message: marker.title,
          child: Container(
            decoration: BoxDecoration(
              color: endpoint ? color : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: endpoint ? Colors.white : color,
                width: endpoint ? 2 : 2.5,
              ),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 5),
              ],
            ),
            child: Icon(
              _markerIcon(marker.type),
              color: endpoint ? Colors.white : color,
              size: endpoint ? 21 : 22,
            ),
          ),
        ),
      );
    }).toList();

    if (currentLocation != null) {
      markers.add(
        Marker(
          point: currentLocation!,
          width: 44,
          height: 44,
          child: const _CurrentLocationMarker(),
        ),
      );
    }

    return markers;
  }

  Color _sectionColor(TransportRouteMapSectionType type) {
    switch (type) {
      case TransportRouteMapSectionType.walking:
        return const Color(0xFFFFA31A);

      case TransportRouteMapSectionType.cycling:
        return const Color(0xFF22A85A);

      case TransportRouteMapSectionType.bus:
        return const Color(0xFF1677FF);

      case TransportRouteMapSectionType.ferry:
        return const Color(0xFF00A8C6);
    }
  }

  IconData _markerIcon(TransportRouteMapMarkerType type) {
    switch (type) {
      case TransportRouteMapMarkerType.origin:
        return Icons.play_arrow_rounded;

      case TransportRouteMapMarkerType.destination:
        return Icons.location_on_rounded;

      case TransportRouteMapMarkerType.busStop:
        return Icons.directions_bus_rounded;

      case TransportRouteMapMarkerType.linkBikeStation:
        return Icons.directions_bike_rounded;

      case TransportRouteMapMarkerType.ferryTerminal:
        return Icons.directions_boat_rounded;
    }
  }

  Color _markerColor(TransportRouteMapMarkerType type) {
    switch (type) {
      case TransportRouteMapMarkerType.origin:
        return const Color(0xFF34B667);

      case TransportRouteMapMarkerType.destination:
        return const Color(0xFFE23B4D);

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

class _CurrentLocationMarker extends StatelessWidget {
  const _CurrentLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 32,
        height: 32,
        decoration: const BoxDecoration(
          color: Color(0x331677FF),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: const Color(0xFF1677FF),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
