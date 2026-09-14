import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/transport_location_model.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../services/transport_place_service.dart';
import '../services/transport_routing_service.dart';
import 'transport_route_map_controller.dart';

class TransportationDetailsController extends ChangeNotifier {
  final TransportPlaceService placeService;
  final TransportRoutingService routingService;

  final MapController mapController = MapController();

  final TransportRouteMapController routeMapController =
      TransportRouteMapController();

  bool _mapReady = false;
  bool _saving = false;
  bool _locating = false;

  bool _simpleRouteMode = false;
  bool _simpleRouteLoading = false;

  double? _detailsHeight;

  LatLng? _currentLocation;
  String? _locationError;

  LatLng? _simpleOrigin;
  LatLng? _simpleDestination;

  List<LatLng> _simpleRoutePoints = [];

  double _simpleRouteDistanceKm = 0;
  double _simpleRouteDurationMinutes = 0;

  String? _simpleRouteError;

  TransportationDetailsController({
    TransportPlaceService? placeService,
    TransportRoutingService? routingService,
  }) : placeService = placeService ?? TransportPlaceService(),
       routingService = routingService ?? TransportRoutingService() {
    routeMapController.addListener(_onRouteMapChanged);
  }

  bool get saving => _saving;

  bool get locating => _locating;

  bool get simpleRouteMode => _simpleRouteMode;

  bool get simpleRouteLoading => _simpleRouteLoading;

  double? get detailsHeight => _detailsHeight;

  LatLng? get currentLocation => _currentLocation;

  String? get locationError => _locationError;

  LatLng? get simpleOrigin => _simpleOrigin;

  LatLng? get simpleDestination => _simpleDestination;

  List<LatLng> get simpleRoutePoints =>
      List<LatLng>.unmodifiable(_simpleRoutePoints);

  double get simpleRouteDistanceKm => _simpleRouteDistanceKm;

  double get simpleRouteDurationMinutes => _simpleRouteDurationMinutes;

  String? get simpleRouteError => _simpleRouteError;

  int? get selectedSectionIndex {
    if (_simpleRouteMode) {
      return null;
    }

    return routeMapController.selectedSectionIndex;
  }

  void _onRouteMapChanged() {
    if (!_simpleRouteMode) {
      notifyListeners();
    }
  }

  Future<void> loadRoute({
    required TransportRecommendationModel route,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    _simpleRouteMode = false;
    _simpleRouteLoading = false;
    _simpleRouteError = null;
    _simpleRoutePoints = [];
    _simpleRouteDistanceKm = 0;
    _simpleRouteDurationMinutes = 0;
    _simpleOrigin = null;
    _simpleDestination = null;

    await routeMapController.loadRoute(
      recommendation: route,
      originName: originName,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationName: destinationName,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );

    fitWholeRoute();
  }

  Future<void> loadSimpleRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    _simpleRouteMode = true;

    _simpleOrigin = LatLng(originLatitude, originLongitude);

    _simpleDestination = LatLng(destinationLatitude, destinationLongitude);

    _simpleRoutePoints = [];
    _simpleRouteDistanceKm = 0;
    _simpleRouteDurationMinutes = 0;
    _simpleRouteError = null;
    _simpleRouteLoading = true;

    notifyListeners();

    try {
      RoadRouteModel route;

      try {
        route = await routingService.getDrivingRoute(
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        );
      } catch (_) {
        route = await routingService.getWalkingRoute(
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
        );
      }

      final List<LatLng> points = route.points.map((RoadRoutePoint point) {
        return LatLng(point.latitude, point.longitude);
      }).toList();

      if (points.length < 2) {
        throw Exception('Route geometry is unavailable.');
      }

      _simpleRoutePoints = points;

      _simpleRouteDistanceKm = route.distanceKm;

      _simpleRouteDurationMinutes = route.durationMinutes;
    } catch (_) {
      _simpleRouteError = 'Unable to load the route.';
    } finally {
      _simpleRouteLoading = false;

      notifyListeners();

      fitWholeRoute();
    }
  }

  void onMapReady() {
    _mapReady = true;

    fitWholeRoute();
  }

  void fitWholeRoute() {
    if (!_mapReady) {
      return;
    }

    if (_simpleRouteMode) {
      _fitSimpleRoute();
      return;
    }

    final TransportRouteMapData? data = routeMapController.routeData;

    if (data == null || data.allPoints.length < 2) {
      return;
    }

    routeMapController.selectSection(-1);

    final List<LatLng> points = data.allPoints.map((
      TransportRouteMapPoint point,
    ) {
      return LatLng(point.latitude, point.longitude);
    }).toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_mapReady) {
        return;
      }

      mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(32, 52, 32, 42),
        ),
      );
    });
  }

  void _fitSimpleRoute() {
    if (!_mapReady || _simpleRoutePoints.length < 2) {
      return;
    }

    final List<LatLng> points = List<LatLng>.from(_simpleRoutePoints);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_mapReady || points.length < 2) {
        return;
      }

      mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(38, 60, 38, 48),
        ),
      );
    });
  }

  int? findSectionIndexForSegment(int segmentIndex) {
    if (_simpleRouteMode) {
      return null;
    }

    return routeMapController.findSectionIndexForSegment(segmentIndex);
  }

  void focusSegment(int segmentIndex) {
    if (_simpleRouteMode) {
      return;
    }

    final int? sectionIndex = findSectionIndexForSegment(segmentIndex);

    if (sectionIndex == null) {
      return;
    }

    focusSection(sectionIndex);
  }

  void focusSection(int sectionIndex) {
    if (_simpleRouteMode) {
      return;
    }

    final TransportRouteMapData? data = routeMapController.routeData;

    if (data == null ||
        sectionIndex < 0 ||
        sectionIndex >= data.sections.length) {
      return;
    }

    final TransportRouteMapSection section = data.sections[sectionIndex];

    routeMapController.selectSection(sectionIndex);

    final List<LatLng> points = section.points.map((
      TransportRouteMapPoint point,
    ) {
      return LatLng(point.latitude, point.longitude);
    }).toList();

    if (points.isEmpty) {
      return;
    }

    if (points.length == 1) {
      mapController.move(points.first, 16);

      return;
    }

    mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(52),
      ),
    );
  }

  Future<bool> goToCurrentLocation() async {
    if (!_mapReady || _locating) {
      return false;
    }

    _locating = true;
    _locationError = null;

    notifyListeners();

    try {
      final TransportLocationModel location = await placeService
          .getCurrentLocation();

      final LatLng point = LatLng(location.latitude, location.longitude);

      _currentLocation = point;

      if (!_simpleRouteMode) {
        routeMapController.selectSection(-1);
      }

      mapController.move(point, 17);

      return true;
    } catch (e) {
      _locationError = e.toString().replaceFirst('Exception: ', '');

      return false;
    } finally {
      _locating = false;

      notifyListeners();
    }
  }

  void updateDetailsHeight({
    required double dragDelta,
    required double defaultHeight,
    required double minHeight,
    required double maxHeight,
  }) {
    final double current = _detailsHeight ?? defaultHeight;

    _detailsHeight = (current - dragDelta)
        .clamp(minHeight, maxHeight)
        .toDouble();

    notifyListeners();
  }

  Future<void> saveRoute({
    required TransportRecommendationModel route,
    required Future<void> Function(TransportRecommendationModel) onSave,
  }) async {
    if (_saving || _simpleRouteMode) {
      return;
    }

    _saving = true;

    notifyListeners();

    try {
      await onSave(route);
    } finally {
      _saving = false;

      notifyListeners();
    }
  }

  @override
  void dispose() {
    routeMapController.removeListener(_onRouteMapChanged);

    routeMapController.dispose();

    super.dispose();
  }
}
