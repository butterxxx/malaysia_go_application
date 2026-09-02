import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/transport_destination_model.dart';
import '../models/transport_location_model.dart';
import '../services/geoapify_service.dart';

class TransportHomeController
    extends ChangeNotifier {
  final TextEditingController searchController =
  TextEditingController();

  final TextEditingController
  manualLocationController =
  TextEditingController();

  final FocusNode searchFocusNode =
  FocusNode();

  final Geocoding geocoding =
  Geocoding();

  final GeoapifyService
  _geoapifyService =
  GeoapifyService();

  TransportLocationModel? currentLocation;

  TransportDestinationModel?
  selectedDestination;

  List<TransportDestinationModel>
  destinationSuggestions = [];

  bool isDetectingLocation = false;
  bool isSettingManualLocation = false;
  bool isSearchingDestination = false;

  String? destinationSearchError;

  Timer? _searchDebounce;

  int _searchRequestId = 0;

  TransportHomeController() {
    searchController.addListener(
      _onSearchChanged,
    );

    searchFocusNode.addListener(
      _notifyChanges,
    );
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

  double? get latitude =>
      currentLocation?.latitude;

  double? get longitude =>
      currentLocation?.longitude;

  bool get hasCurrentLocation =>
      currentLocation != null;

  bool get hasSelectedDestination =>
      selectedDestination != null;

  bool get showDestinationSuggestions {
    return searchFocusNode.hasFocus &&
        (isSearchingDestination ||
            destinationSuggestions
                .isNotEmpty ||
            destinationSearchError !=
                null);
  }

  void _notifyChanges() {
    notifyListeners();
  }

  void _onSearchChanged() {
    final String query =
    searchController.text.trim();

    _searchDebounce?.cancel();

    _searchRequestId++;

    if (selectedDestination != null) {
      if (query ==
          selectedDestination!.name) {
        destinationSuggestions = [];
        destinationSearchError = null;
        isSearchingDestination = false;

        notifyListeners();
        return;
      }

      selectedDestination = null;
    }

    if (query.length < 2) {
      destinationSuggestions = [];
      destinationSearchError = null;
      isSearchingDestination = false;

      notifyListeners();
      return;
    }

    final int requestId =
        _searchRequestId;

    destinationSearchError = null;

    _searchDebounce = Timer(
      const Duration(
        milliseconds: 350,
      ),
          () {
        _loadDestinationSuggestions(
          query,
          requestId,
        );
      },
    );

    notifyListeners();
  }

  Future<void>
  _loadDestinationSuggestions(
      String query,
      int requestId,
      ) async {
    if (selectedDestination != null) {
      return;
    }

    isSearchingDestination = true;
    destinationSearchError = null;

    notifyListeners();

    try {
      final List<TransportDestinationModel>
      results =
      await _geoapifyService
          .autocompleteDestination(
        query: query,
        latitude: latitude,
        longitude: longitude,
      );

      if (requestId !=
          _searchRequestId) {
        return;
      }

      if (searchController.text.trim() !=
          query) {
        return;
      }

      if (selectedDestination != null) {
        return;
      }

      destinationSuggestions =
          results;

      if (results.isEmpty) {
        destinationSearchError =
        'No matching destinations found.';
      }
    } on TimeoutException {
      if (requestId ==
          _searchRequestId) {
        destinationSuggestions = [];

        destinationSearchError =
        'Destination search timed out.';
      }
    } catch (_) {
      if (requestId ==
          _searchRequestId) {
        destinationSuggestions = [];

        destinationSearchError =
        'Unable to load destination suggestions.';
      }
    } finally {
      if (requestId ==
          _searchRequestId) {
        isSearchingDestination =
        false;

        notifyListeners();
      }
    }
  }

  void selectDestination(
      TransportDestinationModel
      destination,
      ) {
    _searchDebounce?.cancel();

    _searchRequestId++;

    selectedDestination =
        destination;

    destinationSuggestions = [];

    destinationSearchError = null;

    isSearchingDestination = false;

    searchController.value =
        TextEditingValue(
          text: destination.name,
          selection:
          TextSelection.collapsed(
            offset:
            destination.name.length,
          ),
        );

    searchFocusNode.unfocus();

    notifyListeners();
  }

  void clearDestination() {
    _searchDebounce?.cancel();

    _searchRequestId++;

    selectedDestination = null;

    destinationSuggestions = [];

    destinationSearchError = null;

    isSearchingDestination = false;

    searchController.clear();

    searchFocusNode.requestFocus();

    notifyListeners();
  }

  void hideDestinationSuggestions() {
    destinationSuggestions = [];
    destinationSearchError = null;
    isSearchingDestination = false;

    notifyListeners();
  }

  Future<String?>
  detectCurrentLocation() async {
    if (isDetectingLocation) {
      return null;
    }

    isDetectingLocation = true;

    notifyListeners();

    try {
      final bool serviceEnabled =
      await Geolocator
          .isLocationServiceEnabled();

      if (!serviceEnabled) {
        return 'Please enable location services on your device.';
      }

      LocationPermission permission =
      await Geolocator
          .checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator
            .requestPermission();
      }

      if (permission ==
          LocationPermission.denied) {
        return 'Location permission was denied.';
      }

      if (permission ==
          LocationPermission
              .deniedForever) {
        return 'Location permission is permanently disabled. Please enable it from Settings.';
      }

      final Position position =
      await Geolocator
          .getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy:
          LocationAccuracy.high,
        ),
      ).timeout(
        const Duration(
          seconds: 15,
        ),
      );

      final String locationName =
      await _getLocationNameFromCoordinates(
        position.latitude,
        position.longitude,
      );

      currentLocation =
          TransportLocationModel(
            name: locationName,
            latitude:
            position.latitude,
            longitude:
            position.longitude,
          );

      return null;
    } on TimeoutException {
      return 'Location detection timed out. Please try again.';
    } catch (_) {
      return 'Unable to detect your current location.';
    } finally {
      isDetectingLocation = false;

      notifyListeners();
    }
  }

  Future<String?>
  setManualLocation(
      String locationName,
      ) async {
    final String value =
    locationName.trim();

    if (value.isEmpty) {
      return 'Please enter a location.';
    }

    if (isSettingManualLocation) {
      return null;
    }

    isSettingManualLocation = true;

    notifyListeners();

    try {
      final List<Location> results =
      await geocoding
          .locationFromAddress(
        value,
      );

      if (results.isEmpty) {
        return 'Location could not be found.';
      }

      final Location location =
          results.first;

      String displayName =
          value;

      try {
        displayName =
        await _getLocationNameFromCoordinates(
          location.latitude,
          location.longitude,
        );
      } catch (_) {
        displayName = value;
      }

      currentLocation =
          TransportLocationModel(
            name: displayName,
            latitude:
            location.latitude,
            longitude:
            location.longitude,
          );

      manualLocationController
          .clear();

      return null;
    } catch (_) {
      return 'Invalid location. Please enter another location.';
    } finally {
      isSettingManualLocation =
      false;

      notifyListeners();
    }
  }

  Future<String>
  _getLocationNameFromCoordinates(
      double latitude,
      double longitude,
      ) async {
    try {
      final List<Placemark>
      placemarks =
      await geocoding
          .placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isEmpty) {
        return _coordinateText(
          latitude,
          longitude,
        );
      }

      final Placemark place =
          placemarks.first;

      final List<String?> values = [
        place.street,
        place.subLocality,
        place.locality,
        place.administrativeArea,
      ];

      final List<String> parts = [];

      for (final String? value
      in values) {
        if (value == null) {
          continue;
        }

        final String trimmed =
        value.trim();

        if (trimmed.isEmpty) {
          continue;
        }

        if (!parts.contains(
          trimmed,
        )) {
          parts.add(trimmed);
        }
      }

      if (parts.isEmpty) {
        return _coordinateText(
          latitude,
          longitude,
        );
      }

      return parts.join(', ');
    } catch (_) {
      return _coordinateText(
        latitude,
        longitude,
      );
    }
  }

  String _coordinateText(
      double latitude,
      double longitude,
      ) {
    return '${latitude.toStringAsFixed(5)}, '
        '${longitude.toStringAsFixed(5)}';
  }

  Future<void> openAppSettings() async {
    await Geolocator
        .openAppSettings();
  }

  Future<void>
  openLocationSettings() async {
    await Geolocator
        .openLocationSettings();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();

    searchController.removeListener(
      _onSearchChanged,
    );

    searchFocusNode.removeListener(
      _notifyChanges,
    );

    searchController.dispose();

    manualLocationController
        .dispose();

    searchFocusNode.dispose();

    super.dispose();
  }
}