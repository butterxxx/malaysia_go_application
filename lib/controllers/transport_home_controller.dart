import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/transport_location_model.dart';

class TransportHomeController extends ChangeNotifier {
  final TextEditingController searchController =
  TextEditingController();

  final TextEditingController manualLocationController =
  TextEditingController();

  final FocusNode searchFocusNode = FocusNode();

  final Geocoding geocoding = Geocoding();

  TransportLocationModel? currentLocation;

  bool isDetectingLocation = false;

  TransportHomeController() {
    searchController.addListener(_notifyChanges);
  }

  String get currentLocationName {
    if (isDetectingLocation) {
      return 'Detecting current location...';
    }

    if (currentLocation == null) {
      return 'Set your current location';
    }

    return currentLocation!.name;
  }

  double? get latitude {
    return currentLocation?.latitude;
  }

  double? get longitude {
    return currentLocation?.longitude;
  }

  bool get hasCurrentLocation {
    return currentLocation != null;
  }

  void _notifyChanges() {
    notifyListeners();
  }

  Future<String?> detectCurrentLocation() async {
    if (isDetectingLocation) {
      return null;
    }

    isDetectingLocation = true;
    notifyListeners();

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        isDetectingLocation = false;
        notifyListeners();

        return 'Please enable location services on your device.';
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        isDetectingLocation = false;
        notifyListeners();

        return 'Location permission was denied.';
      }

      if (permission ==
          LocationPermission.deniedForever) {
        isDetectingLocation = false;
        notifyListeners();

        return 'Location permission is disabled. Please enable it from your device settings.';
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      String locationName =
          '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)}';

      try {
        final List<Placemark> placemarks =
        await geocoding.placemarkFromCoordinates(
          position.latitude,
          position.longitude,
          locale: const Locale('en', 'MY'),
        );

        if (placemarks.isNotEmpty) {
          final Placemark place = placemarks.first;

          final List<String?> values = [
            place.subLocality,
            place.locality,
            place.administrativeArea,
          ];

          final List<String> parts = values
              .where(
                (value) =>
            value != null &&
                value.trim().isNotEmpty,
          )
              .map(
                (value) => value!.trim(),
          )
              .toSet()
              .toList();

          if (parts.isNotEmpty) {
            locationName = parts.join(', ');
          }
        }
      } catch (_) {}

      currentLocation = TransportLocationModel(
        name: locationName,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      isDetectingLocation = false;
      notifyListeners();

      return null;
    } catch (_) {
      isDetectingLocation = false;
      notifyListeners();

      return 'Unable to detect your current location.';
    }
  }

  Future<String?> setManualLocation(
      String locationName,
      ) async {
    final String value = locationName.trim();

    if (value.isEmpty) {
      return 'Please enter a location.';
    }

    try {
      final List<Location> results =
      await geocoding.locationFromAddress(
        value,
        locale: const Locale('en', 'MY'),
      );

      if (results.isEmpty) {
        return 'Location could not be found.';
      }

      final Location location = results.first;

      currentLocation = TransportLocationModel(
        name: value,
        latitude: location.latitude,
        longitude: location.longitude,
      );

      manualLocationController.clear();

      notifyListeners();

      return null;
    } catch (_) {
      return 'Invalid location. Please enter another location.';
    }
  }

  void clearDestination() {
    searchController.clear();
    searchFocusNode.requestFocus();
  }

  @override
  void dispose() {
    searchController.removeListener(_notifyChanges);
    searchController.dispose();
    manualLocationController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }
}