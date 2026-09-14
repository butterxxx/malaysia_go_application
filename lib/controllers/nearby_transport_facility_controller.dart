import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/nearby_transport_facility_model.dart';
import '../services/nearby_transport_facility_service.dart';

class NearbyTransportFacilityController extends ChangeNotifier {
  final NearbyTransportFacilityService service;

  NearbyTransportFacilityController({NearbyTransportFacilityService? service})
    : service = service ?? NearbyTransportFacilityService();

  bool loading = false;
  bool locating = false;

  String? errorMessage;

  double? currentLatitude;
  double? currentLongitude;

  List<NearbyTransportFacilityModel> facilities = [];

  NearbyTransportFacilityType? selectedType;

  NearbyTransportFacilityModel? selectedFacility;

  bool get hasCurrentLocation =>
      currentLatitude != null && currentLongitude != null;

  List<NearbyTransportFacilityModel> get filteredFacilities {
    if (selectedType == null) {
      return facilities;
    }

    return facilities.where((NearbyTransportFacilityModel facility) {
      return facility.type == selectedType;
    }).toList();
  }

  int get filteredCount => filteredFacilities.length;

  Future<void> load() async {
    if (loading) {
      return;
    }

    loading = true;
    errorMessage = null;
    notifyListeners();

    final String? locationError = await _detectCurrentLocation();

    if (locationError != null) {
      errorMessage = locationError;
      loading = false;
      notifyListeners();
      return;
    }

    await _loadFacilities();
  }

  Future<void> refresh() async {
    if (loading) {
      return;
    }

    loading = true;
    errorMessage = null;
    notifyListeners();

    final String? locationError = await _detectCurrentLocation();

    if (locationError != null) {
      errorMessage = locationError;
      loading = false;
      notifyListeners();
      return;
    }

    await _loadFacilities();
  }

  Future<String?> locateCurrentLocation() async {
    if (locating) {
      return null;
    }

    locating = true;
    notifyListeners();

    try {
      final String? error = await _detectCurrentLocation();

      return error;
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  Future<String?> _detectCurrentLocation() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        return 'Please enable location services on your device.';
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return 'Location permission was denied.';
      }

      if (permission == LocationPermission.deniedForever) {
        return 'Location permission is disabled. Please enable it from your device settings.';
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      currentLatitude = position.latitude;

      currentLongitude = position.longitude;

      notifyListeners();

      return null;
    } catch (_) {
      return 'Unable to detect your current location.';
    }
  }

  Future<void> _loadFacilities() async {
    final double? latitude = currentLatitude;

    final double? longitude = currentLongitude;

    if (latitude == null || longitude == null) {
      loading = false;
      errorMessage = 'Current location is unavailable.';
      notifyListeners();
      return;
    }

    try {
      facilities = await service.getNearbyFacilities(
        latitude: latitude,
        longitude: longitude,
      );

      if (selectedFacility != null) {
        final bool stillExists = facilities.any((
          NearbyTransportFacilityModel item,
        ) {
          return item.id == selectedFacility!.id;
        });

        if (!stillExists) {
          selectedFacility = null;
        }
      }

      errorMessage = null;
    } catch (_) {
      errorMessage = 'Unable to load nearby transportation facilities.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void setType(NearbyTransportFacilityType? type) {
    selectedType = type;

    if (selectedFacility != null &&
        type != null &&
        selectedFacility!.type != type) {
      selectedFacility = null;
    }

    notifyListeners();
  }

  void selectFacility(NearbyTransportFacilityModel facility) {
    selectedFacility = facility;
    notifyListeners();
  }

  int countForType(NearbyTransportFacilityType type) {
    return facilities.where((NearbyTransportFacilityModel facility) {
      return facility.type == type;
    }).length;
  }

  Future<bool> openDirections(NearbyTransportFacilityModel facility) async {
    final Uri uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination':
          '${facility.latitude},'
          '${facility.longitude}',
      'travelmode': 'driving',
    });

    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
