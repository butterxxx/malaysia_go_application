import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../services/transport_route_map_service.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_multi_destination_route_details_widget.dart';

class TransportMultiDestinationRouteDetailsPage extends StatefulWidget {
  final TransportMultiDestinationLeg leg;

  const TransportMultiDestinationRouteDetailsPage({
    super.key,
    required this.leg,
  });

  @override
  State<TransportMultiDestinationRouteDetailsPage> createState() =>
      _TransportMultiDestinationRouteDetailsPageState();
}

class _TransportMultiDestinationRouteDetailsPageState
    extends State<TransportMultiDestinationRouteDetailsPage> {
  final MapController _mapController = MapController();

  final TransportRouteMapService _mapService = TransportRouteMapService();

  late TransportRecommendationModel _selected;

  TransportRouteMapData? _mapData;

  bool _loadingMap = false;
  bool _mapReady = false;
  bool _locating = false;

  int _mapRequestId = 0;

  @override
  void initState() {
    super.initState();

    _selected = widget.leg.selectedRecommendation;

    _mapData = widget.leg.selectedMapData;

    if (_mapData == null) {
      _loadMap();
    }
  }

  Future<void> _selectRecommendation(
    TransportRecommendationModel recommendation,
  ) async {
    if (_selected.id == recommendation.id) {
      return;
    }

    setState(() {
      _selected = recommendation;
    });

    await _loadMap();
  }

  Future<void> _loadMap() async {
    final int requestId = ++_mapRequestId;

    if (mounted) {
      setState(() {
        _loadingMap = true;
      });
    }

    try {
      final TransportRouteMapData data = await _mapService.buildRouteData(
        recommendation: _selected,
        originName: widget.leg.from.name,
        originLatitude: widget.leg.from.latitude,
        originLongitude: widget.leg.from.longitude,
        destinationName: widget.leg.to.name,
        destinationLatitude: widget.leg.to.latitude,
        destinationLongitude: widget.leg.to.longitude,
      );

      if (!mounted || requestId != _mapRequestId) {
        return;
      }

      setState(() {
        _mapData = data;
        _loadingMap = false;
      });

      _fitRoute();
    } catch (_) {
      if (!mounted || requestId != _mapRequestId) {
        return;
      }

      setState(() {
        _loadingMap = false;
      });
    }
  }

  void _onMapReady() {
    _mapReady = true;

    _fitRoute();
  }

  void _fitRoute() {
    if (!_mapReady || _mapData == null || _mapData!.allPoints.length < 2) {
      return;
    }

    final List<LatLng> points = _mapData!.allPoints.map((
      TransportRouteMapPoint point,
    ) {
      return LatLng(point.latitude, point.longitude);
    }).toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) {
        return;
      }

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(35),
        ),
      );
    });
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

      if (_mapReady) {
        _mapController.move(LatLng(position.latitude, position.longitude), 16);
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

  void _confirm() {
    if (_loadingMap) {
      return;
    }

    Navigator.pop(context, _selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: TransportModuleColors.primaryBlue,
            size: 20,
          ),
        ),
        title: const Text(
          'Route Details',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: TransportMultiDestinationRouteDetailsWidget(
        leg: widget.leg,
        selected: _selected,
        mapData: _mapData,
        mapController: _mapController,
        loadingMap: _loadingMap,
        locating: _locating,
        onMapReady: _onMapReady,
        onFitRoute: _fitRoute,
        onCurrentLocation: _goToCurrentLocation,
        onRecommendationSelected: _selectRecommendation,
        onConfirm: _confirm,
      ),
    );
  }
}
