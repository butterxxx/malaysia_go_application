import 'package:flutter/material.dart';

import '../models/transport_saved_route_model.dart';
import '../services/transport_saved_routes_service.dart';

class TransportSavedRoutesController extends ChangeNotifier {
  final TransportSavedRoutesService service;

  TransportSavedRouteTab selectedTab = TransportSavedRouteTab.transportations;

  List<TransportSavedTransportationRoute> transportationRoutes = [];

  List<TransportSavedOptimizedRoute> optimizedRoutes = [];

  bool loading = false;

  String? deletingId;

  String? errorMessage;

  TransportSavedRoutesController({TransportSavedRoutesService? service})
    : service = service ?? TransportSavedRoutesService();

  bool get isTransportationTab {
    return selectedTab == TransportSavedRouteTab.transportations;
  }

  Future<void> load() async {
    if (loading) {
      return;
    }

    loading = true;
    errorMessage = null;

    notifyListeners();

    try {
      final List<dynamic> result = await Future.wait<dynamic>([
        service.loadTransportationRoutes(),
        service.loadOptimizedRoutes(),
      ]);

      transportationRoutes =
          result[0] as List<TransportSavedTransportationRoute>;

      optimizedRoutes = result[1] as List<TransportSavedOptimizedRoute>;
    } catch (error) {
      errorMessage = _errorText(error);
    } finally {
      loading = false;

      notifyListeners();
    }
  }

  Future<void> refresh() async {
    loading = false;

    await load();
  }

  void setTab(TransportSavedRouteTab tab) {
    if (selectedTab == tab) {
      return;
    }

    selectedTab = tab;

    notifyListeners();
  }

  Future<void> deleteTransportationRoute(
    TransportSavedTransportationRoute route,
  ) async {
    if (deletingId != null) {
      return;
    }

    deletingId = route.id;
    errorMessage = null;

    notifyListeners();

    try {
      await service.deleteTransportationRoute(route.id);

      transportationRoutes = transportationRoutes.where((
        TransportSavedTransportationRoute item,
      ) {
        return item.id != route.id;
      }).toList();
    } catch (error) {
      errorMessage = _errorText(error);

      rethrow;
    } finally {
      deletingId = null;

      notifyListeners();
    }
  }

  Future<void> deleteOptimizedRoute(TransportSavedOptimizedRoute route) async {
    if (deletingId != null) {
      return;
    }

    deletingId = route.id;
    errorMessage = null;

    notifyListeners();

    try {
      await service.deleteOptimizedRoute(route.id);

      optimizedRoutes = optimizedRoutes.where((
        TransportSavedOptimizedRoute item,
      ) {
        return item.id != route.id;
      }).toList();
    } catch (error) {
      errorMessage = _errorText(error);

      rethrow;
    } finally {
      deletingId = null;

      notifyListeners();
    }
  }

  String _errorText(Object error) {
    final String value = error.toString();

    if (value.startsWith('Exception: ')) {
      return value.substring('Exception: '.length);
    }

    return 'Unable to load saved routes.';
  }
}
