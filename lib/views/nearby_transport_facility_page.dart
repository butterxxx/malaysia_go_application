import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/nearby_transport_facility_controller.dart';
import '../models/nearby_transport_facility_model.dart';
import '../models/transport_recommendation_model.dart';
import '../services/transport_recommendation_service.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/nearby_transport_facility_widget.dart';
import 'transportation_details_page.dart';

class NearbyTransportFacilityPage extends StatefulWidget {
  const NearbyTransportFacilityPage({super.key});

  @override
  State<NearbyTransportFacilityPage> createState() =>
      _NearbyTransportFacilityPageState();
}

class _NearbyTransportFacilityPageState
    extends State<NearbyTransportFacilityPage> {
  late final NearbyTransportFacilityController controller;

  final MapController _mapController = MapController();

  final TransportRecommendationService _recommendationService =
      TransportRecommendationService();

  bool _mapReady = false;

  int _lastFacilityCount = 0;

  String? _openingRouteId;

  static const double _selectedMarkerLatitudeOffset = 0.0045;

  @override
  void initState() {
    super.initState();

    controller = NearbyTransportFacilityController();

    controller.addListener(_onControllerChanged);

    controller.load();
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);

    controller.dispose();

    super.dispose();
  }

  void _onControllerChanged() {
    final int currentCount = controller.facilities.length;

    final bool facilitiesChanged = currentCount != _lastFacilityCount;

    _lastFacilityCount = currentCount;

    if (!mounted) {
      return;
    }

    setState(() {});

    if (facilitiesChanged && currentCount > 0 && !controller.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitFacilities();
      });
    }
  }

  void _onMapReady() {
    _mapReady = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitFacilities();
    });
  }

  void _fitFacilities() {
    if (!_mapReady || !controller.hasCurrentLocation) {
      return;
    }

    final List<LatLng> points = [
      LatLng(controller.currentLatitude!, controller.currentLongitude!),
    ];

    for (final NearbyTransportFacilityModel facility
        in controller.filteredFacilities) {
      points.add(LatLng(facility.latitude, facility.longitude));
    }

    if (points.length == 1) {
      _mapController.move(points.first, 15);

      return;
    }

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.fromLTRB(36, 36, 36, 240),
      ),
    );
  }

  Future<void> _goToCurrentLocation() async {
    final String? error = await controller.locateCurrentLocation();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);

      return;
    }

    if (_mapReady && controller.hasCurrentLocation) {
      _mapController.move(
        LatLng(controller.currentLatitude!, controller.currentLongitude!),
        16,
      );
    }
  }

  Future<void> _refresh() async {
    await controller.refresh();

    if (!mounted) {
      return;
    }

    if (controller.errorMessage != null) {
      _showMessage(controller.errorMessage!);

      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitFacilities();
    });
  }

  void _selectType(NearbyTransportFacilityType? type) {
    controller.setType(type);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitFacilities();
    });
  }

  void _selectFacility(NearbyTransportFacilityModel facility) {
    controller.selectFacility(facility);

    if (!_mapReady) {
      return;
    }

    _mapController.move(
      LatLng(
        facility.latitude - _selectedMarkerLatitudeOffset,
        facility.longitude,
      ),
      16,
    );
  }

  Future<void> _viewRoute(NearbyTransportFacilityModel facility) async {
    if (_openingRouteId != null) {
      return;
    }

    final double? originLatitude = controller.currentLatitude;

    final double? originLongitude = controller.currentLongitude;

    if (originLatitude == null || originLongitude == null) {
      _showMessage('Current location is unavailable.');

      return;
    }

    setState(() {
      _openingRouteId = facility.id;
    });

    try {
      final List<TransportRecommendationModel> recommendations =
          await _recommendationService.getRecommendations(
            originLatitude: originLatitude,
            originLongitude: originLongitude,
            destinationLatitude: facility.latitude,
            destinationLongitude: facility.longitude,
          );

      if (!mounted) {
        return;
      }

      if (recommendations.isEmpty) {
        _showMessage('No route is available to this facility.');

        return;
      }

      final TransportRecommendationModel bestRecommendation =
          recommendations.first;

      setState(() {
        _openingRouteId = null;
      });

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TransportationDetailsPage(
            route: bestRecommendation,
            originName: 'Current Location',
            originLatitude: originLatitude,
            originLongitude: originLongitude,
            destinationName: facility.name,
            destinationLatitude: facility.latitude,
            destinationLongitude: facility.longitude,
            onSave: (TransportRecommendationModel recommendation) async {
              await _recommendationService.saveRecommendation(
                recommendation: recommendation,
                originName: 'Current Location',
                originLatitude: originLatitude,
                originLongitude: originLongitude,
                destinationName: facility.name,
                destinationLatitude: facility.latitude,
                destinationLongitude: facility.longitude,
              );
            },
          ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Unable to prepare a route to this facility.');
    } finally {
      if (mounted && _openingRouteId != null) {
        setState(() {
          _openingRouteId = null;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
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
          'Nearby Facilities',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: controller.loading ? null : _refresh,
            icon: controller.loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: TransportModuleColors.primaryBlue,
                    ),
                  )
                : const Icon(
                    Icons.refresh_rounded,
                    color: TransportModuleColors.primaryBlue,
                  ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (controller.loading && !controller.hasCurrentLocation) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: TransportModuleColors.brightBlue),
            SizedBox(height: 13),
            Text(
              'Finding nearby facilities...',
              style: TextStyle(
                color: Color(0xFF718096),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (!controller.hasCurrentLocation) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_off_outlined,
                color: Color(0xFF8A98AA),
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                controller.errorMessage ?? 'Current location is unavailable.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF718096), fontSize: 12),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: controller.load,
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    return NearbyTransportFacilityWidget(
      controller: controller,
      mapController: _mapController,
      openingRouteId: _openingRouteId,
      onMapReady: _onMapReady,
      onFitFacilities: _fitFacilities,
      onCurrentLocation: _goToCurrentLocation,
      onTypeSelected: _selectType,
      onFacilitySelected: _selectFacility,
      onViewRoute: _viewRoute,
    );
  }
}
