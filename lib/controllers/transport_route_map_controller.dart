import 'package:flutter/foundation.dart';

import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../services/transport_route_map_service.dart';

class TransportRouteMapController extends ChangeNotifier {
  final TransportRouteMapService service;

  TransportRouteMapController({TransportRouteMapService? service})
    : service = service ?? TransportRouteMapService();

  bool _loading = false;
  String? _errorMessage;

  TransportRouteMapData? _routeData;

  int? _selectedSectionIndex;

  bool get loading => _loading;

  String? get errorMessage => _errorMessage;

  TransportRouteMapData? get routeData => _routeData;

  int? get selectedSectionIndex => _selectedSectionIndex;

  Future<void> loadRoute({
    required TransportRecommendationModel recommendation,
    required String originName,
    required double originLatitude,
    required double originLongitude,
    required String destinationName,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    _loading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      _routeData = await service.buildRouteData(
        recommendation: recommendation,
        originName: originName,
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationName: destinationName,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );
    } catch (e) {
      _errorMessage = 'Unable to load route map.';
      debugPrint('TransportRouteMapController: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void selectSection(int? index) {
    _selectedSectionIndex = index;

    notifyListeners();
  }

  int? findSectionIndexForSegment(int segmentIndex) {
    final TransportRouteMapData? data = _routeData;

    if (data == null) {
      return null;
    }

    for (int index = 0; index < data.sections.length; index++) {
      if (data.sections[index].sourceSegmentIndex == segmentIndex) {
        return index;
      }
    }

    return null;
  }
}
