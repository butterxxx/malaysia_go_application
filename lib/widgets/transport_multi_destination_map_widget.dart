import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_route_map_model.dart';
import '../utils/transport_module_colors.dart';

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
  bool _locating = false;

  LatLng? _currentLocation;

  static const List<Color> _destinationColours = [
    Color(0xFFFF5252),
    Color(0xFF27AE60),
    Color(0xFF8E44DD),
    Color(0xFFFF9F1C),
    Color(0xFF00A8C6),
  ];

  @override
  void didUpdateWidget(covariant TransportMultiDestinationMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_routeSignature(oldWidget.plan) != _routeSignature(widget.plan)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitWholeRoute();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final LatLng initialCentre = LatLng(
      widget.plan.origin.latitude,
      widget.plan.origin.longitude,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCentre,
              initialZoom: 13,
              onMapReady: () {
                _mapReady = true;

                _fitWholeRoute();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.malaysia_go',
              ),

              PolylineLayer(polylines: _polylines()),

              MarkerLayer(markers: _markers()),

              RichAttributionWidget(
                attributions: const [
                  TextSourceAttribution('OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
        ),

        Positioned(
          right: 10,
          top: 10,
          child: _MapRoundButton(
            icon: Icons.fit_screen_rounded,
            tooltip: 'View full route',
            onTap: _fitWholeRoute,
          ),
        ),

        Positioned(
          right: 10,
          top: 56,
          child: _MapRoundButton(
            icon: _locating
                ? Icons.hourglass_top_rounded
                : Icons.my_location_rounded,
            tooltip: 'Current location',
            onTap: _locating ? () {} : _goToCurrentLocation,
          ),
        ),
      ],
    );
  }

  Future<void> _goToCurrentLocation() async {
    if (_locating) {
      return;
    }

    setState(() {
      _locating = true;
    });

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        _showLocationMessage('Please enable location services on your device.');

        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showLocationMessage('Location permission was denied.');

        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _showLocationMessage(
          'Location permission is disabled. Please enable it from your device settings.',
        );

        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) {
        return;
      }

      final LatLng location = LatLng(position.latitude, position.longitude);

      setState(() {
        _currentLocation = location;
      });

      if (_mapReady) {
        _mapController.move(location, 16);
      }
    } catch (_) {
      _showLocationMessage('Unable to detect your current location.');
    } finally {
      if (mounted) {
        setState(() {
          _locating = false;
        });
      }
    }
  }

  void _showLocationMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  List<Polyline> _polylines() {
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
            points: section.points.map((TransportRouteMapPoint point) {
              return LatLng(point.latitude, point.longitude);
            }).toList(),
            strokeWidth: 5,
            color: _sectionColour(section.type),
            borderStrokeWidth: 1.5,
            borderColor: Colors.white,
          ),
        );
      }
    }

    return result;
  }

  List<Marker> _markers() {
    final List<Marker> result = [];

    result.add(_originMarker());

    for (
      int index = 0;
      index < widget.plan.optimisedDestinations.length;
      index++
    ) {
      result.add(_destinationMarker(index));
    }

    if (_currentLocation != null) {
      result.add(_currentLocationMarker(_currentLocation!));
    }

    return result;
  }

  Marker _originMarker() {
    return Marker(
      point: LatLng(widget.plan.origin.latitude, widget.plan.origin.longitude),
      width: 46,
      height: 46,
      child: Tooltip(
        message: widget.plan.origin.name,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 5)],
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: TransportModuleColors.brightBlue,
                width: 2.5,
              ),
            ),
            child: const Icon(
              Icons.trip_origin_rounded,
              color: TransportModuleColors.brightBlue,
              size: 17,
            ),
          ),
        ),
      ),
    );
  }

  Marker _destinationMarker(int index) {
    final destination = widget.plan.optimisedDestinations[index];

    final Color colour =
        _destinationColours[index % _destinationColours.length];

    return Marker(
      point: LatLng(destination.latitude, destination.longitude),
      width: 48,
      height: 48,
      child: Tooltip(
        message: destination.name,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 5)],
          ),
          padding: const EdgeInsets.all(3),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Marker _currentLocationMarker(LatLng location) {
    return Marker(
      point: location,
      width: 44,
      height: 44,
      child: Tooltip(
        message: 'Your current location',
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 6),
            ],
            border: Border.all(
              color: TransportModuleColors.brightBlue,
              width: 2,
            ),
          ),
          child: Container(
            width: 15,
            height: 15,
            decoration: const BoxDecoration(
              color: TransportModuleColors.brightBlue,
              shape: BoxShape.circle,
            ),
            child: Container(
              margin: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<LatLng> _allPoints() {
    final List<LatLng> points = [];

    points.add(
      LatLng(widget.plan.origin.latitude, widget.plan.origin.longitude),
    );

    for (final TransportMultiDestinationLeg leg in widget.plan.legs) {
      final TransportRouteMapData? mapData = leg.selectedMapData;

      if (mapData == null) {
        continue;
      }

      for (final TransportRouteMapPoint point in mapData.allPoints) {
        points.add(LatLng(point.latitude, point.longitude));
      }
    }

    for (final destination in widget.plan.optimisedDestinations) {
      points.add(LatLng(destination.latitude, destination.longitude));
    }

    return points;
  }

  void _fitWholeRoute() {
    if (!_mapReady) {
      return;
    }

    final List<LatLng> points = _allPoints();

    if (points.length < 2) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) {
        return;
      }

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(32),
        ),
      );
    });
  }

  String _routeSignature(TransportMultiDestinationPlan plan) {
    return plan.legs
        .map((TransportMultiDestinationLeg leg) {
          return leg.selectedRecommendation.id;
        })
        .join('|');
  }

  Color _sectionColour(TransportRouteMapSectionType type) {
    switch (type) {
      case TransportRouteMapSectionType.walking:
        return const Color(0xFFFFA31A);

      case TransportRouteMapSectionType.cycling:
        return const Color(0xFF27AE60);

      case TransportRouteMapSectionType.bus:
        return const Color(0xFF1677FF);

      case TransportRouteMapSectionType.ferry:
        return const Color(0xFF00A8C6);
    }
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
