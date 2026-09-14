import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/nearby_transport_facility_model.dart';
import '../services/nearby_transport_facility_service.dart';

class NearbyTransportFacilityController extends ChangeNotifier {
  static const double _cacheLocationToleranceMetres = 250.0;

  static _NearbyFacilitySessionCache? _sessionCache;

  final NearbyTransportFacilityService service;

  NearbyTransportFacilityController({
    NearbyTransportFacilityService? service,
  }) : service = service ?? NearbyTransportFacilityService();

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

    if (_restoreSessionCacheIfValid()) {
      loading = false;
      errorMessage = null;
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

  bool _restoreSessionCacheIfValid() {
    final _NearbyFacilitySessionCache? cache = _sessionCache;
    final double? latitude = currentLatitude;
    final double? longitude = currentLongitude;

    if (cache == null || latitude == null || longitude == null) {
      return false;
    }

    final double distanceMetres = Geolocator.distanceBetween(
      latitude,
      longitude,
      cache.latitude,
      cache.longitude,
    );

    if (distanceMetres > _cacheLocationToleranceMetres) {
      return false;
    }

    facilities = List<NearbyTransportFacilityModel>.from(
      cache.facilities,
    );

    selectedType = cache.selectedType;

    if (cache.selectedFacilityId == null) {
      selectedFacility = null;
    } else {
      NearbyTransportFacilityModel? matchedFacility;

      for (final NearbyTransportFacilityModel facility in facilities) {
        if (facility.id == cache.selectedFacilityId) {
          matchedFacility = facility;
          break;
        }
      }

      selectedFacility = matchedFacility;
    }

    return true;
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
        NearbyTransportFacilityModel? matchedFacility;

        for (final NearbyTransportFacilityModel item in facilities) {
          if (item.id == selectedFacility!.id) {
            matchedFacility = item;
            break;
          }
        }

        selectedFacility = matchedFacility;
      }

      errorMessage = null;

      _saveSessionCache();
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

    _saveSessionCache();

    notifyListeners();
  }

  void selectFacility(NearbyTransportFacilityModel facility) {
    selectedFacility = facility;

    _saveSessionCache();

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
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  void _saveSessionCache() {
    final double? latitude = currentLatitude;
    final double? longitude = currentLongitude;

    if (latitude == null ||
        longitude == null ||
        facilities.isEmpty) {
      return;
    }

    _sessionCache = _NearbyFacilitySessionCache(
      latitude: latitude,
      longitude: longitude,
      facilities: List<NearbyTransportFacilityModel>.from(
        facilities,
      ),
      selectedType: selectedType,
      selectedFacilityId: selectedFacility?.id,
    );
  }
}

class _NearbyFacilitySessionCache {
  final double latitude;
  final double longitude;

  final List<NearbyTransportFacilityModel> facilities;

  final NearbyTransportFacilityType? selectedType;

  final String? selectedFacilityId;

  const _NearbyFacilitySessionCache({
    required this.latitude,
    required this.longitude,
    required this.facilities,
    required this.selectedType,
    required this.selectedFacilityId,
  });
}
