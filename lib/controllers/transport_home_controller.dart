import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/transport_location_model.dart';
import '../services/transport_place_service.dart';

class TransportHomeController extends ChangeNotifier {
  final TransportPlaceService placeService;

  final TextEditingController searchController =
  TextEditingController();

  final TextEditingController manualLocationController =
  TextEditingController();

  final FocusNode searchFocusNode = FocusNode();

  TransportLocationModel? currentLocation;
  TransportLocationModel? selectedDestination;

  List<TransportLocationModel>
  destinationSuggestions = [];

  List<TransportLocationModel>
  manualLocationSuggestions = [];

  bool isDetectingLocation = false;
  bool isSearchingDestination = false;
  bool isSearchingManualLocation = false;
  bool isResolvingDestination = false;

  Timer? _destinationDebounce;
  Timer? _manualLocationDebounce;

  int _destinationRequestId = 0;
  int _manualRequestId = 0;

  TransportHomeController({
    TransportPlaceService? placeService,
  }) : placeService =
      placeService ??
          TransportPlaceService();

  String get currentLocationName {
    if (isDetectingLocation) {
      return 'Detecting current location...';
    }

    if (currentLocation == null) {
      return 'Set your current location';
    }

    return currentLocation!.name;
  }

  bool get hasCurrentLocation =>
      currentLocation != null;

  double? get latitude =>
      currentLocation?.latitude;

  double? get longitude =>
      currentLocation?.longitude;

  Future<String?> detectCurrentLocation() async {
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
      await Geolocator.checkPermission();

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
          LocationPermission.deniedForever) {
        return 'Location permission is disabled. Please enable it from your device settings.';
      }

      final Position position =
      await Geolocator
          .getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      TransportLocationModel? location;

      try {
        location =
        await placeService
            .reverseGeocode(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } catch (_) {}

      currentLocation =
          location ??
              TransportLocationModel(
                name:
                '${position.latitude.toStringAsFixed(5)}, '
                    '${position.longitude.toStringAsFixed(5)}',
                latitude: position.latitude,
                longitude: position.longitude,
              );

      manualLocationController.text =
          currentLocation!.name;

      manualLocationSuggestions = [];

      notifyListeners();

      return null;
    } catch (_) {
      return 'Unable to detect your current location.';
    } finally {
      isDetectingLocation = false;
      notifyListeners();
    }
  }

  void onDestinationChanged(
      String value,
      ) {
    selectedDestination = null;

    _destinationDebounce?.cancel();

    final String query = value.trim();

    if (query.length < 2) {
      destinationSuggestions = [];
      isSearchingDestination = false;
      notifyListeners();
      return;
    }

    isSearchingDestination = true;
    notifyListeners();

    _destinationDebounce = Timer(
      const Duration(milliseconds: 350),
          () {
        _loadDestinationSuggestions(
          query,
        );
      },
    );
  }

  Future<void>
  _loadDestinationSuggestions(
      String query,
      ) async {
    final int requestId =
    ++_destinationRequestId;

    try {
      final List<TransportLocationModel>
      results =
      await placeService.autocomplete(
        query,
      );

      if (requestId !=
          _destinationRequestId) {
        return;
      }

      destinationSuggestions = results;
    } catch (_) {
      if (requestId !=
          _destinationRequestId) {
        return;
      }

      destinationSuggestions = [];
    } finally {
      if (requestId ==
          _destinationRequestId) {
        isSearchingDestination = false;
        notifyListeners();
      }
    }
  }

  void selectDestination(
      TransportLocationModel location,
      ) {
    selectedDestination = location;

    searchController.text =
        location.name;

    destinationSuggestions = [];
    isSearchingDestination = false;

    notifyListeners();
  }

  Future<TransportLocationModel?>
  resolveDestination() async {
    final String query =
    searchController.text.trim();

    if (query.isEmpty) {
      return null;
    }

    if (selectedDestination != null) {
      return selectedDestination;
    }

    isResolvingDestination = true;
    destinationSuggestions = [];
    notifyListeners();

    try {
      final TransportLocationModel?
      location =
      await placeService.searchOne(
        query,
      );

      if (location != null) {
        selectDestination(location);
      }

      return location;
    } finally {
      isResolvingDestination = false;
      notifyListeners();
    }
  }

  void onManualLocationChanged(
      String value,
      ) {
    _manualLocationDebounce?.cancel();

    final String query = value.trim();

    if (query.length < 2) {
      manualLocationSuggestions = [];
      isSearchingManualLocation = false;
      notifyListeners();
      return;
    }

    isSearchingManualLocation = true;
    notifyListeners();

    _manualLocationDebounce = Timer(
      const Duration(milliseconds: 350),
          () {
        _loadManualLocationSuggestions(
          query,
        );
      },
    );
  }

  Future<void>
  _loadManualLocationSuggestions(
      String query,
      ) async {
    final int requestId =
    ++_manualRequestId;

    try {
      final List<TransportLocationModel>
      results =
      await placeService.autocomplete(
        query,
      );

      if (requestId !=
          _manualRequestId) {
        return;
      }

      manualLocationSuggestions =
          results;
    } catch (_) {
      if (requestId !=
          _manualRequestId) {
        return;
      }

      manualLocationSuggestions = [];
    } finally {
      if (requestId ==
          _manualRequestId) {
        isSearchingManualLocation = false;
        notifyListeners();
      }
    }
  }

  void setManualLocation(
      TransportLocationModel location,
      ) {
    currentLocation = location;

    manualLocationController.text =
        location.name;

    manualLocationSuggestions = [];

    notifyListeners();
  }

  Future<String?>
  resolveManualLocation() async {
    final String query =
    manualLocationController.text.trim();

    if (query.isEmpty) {
      return 'Please enter a location.';
    }

    try {
      final TransportLocationModel?
      location =
      await placeService.searchOne(
        query,
      );

      if (location == null) {
        return 'Location could not be found.';
      }

      setManualLocation(location);

      return null;
    } catch (_) {
      return 'Unable to find this location.';
    }
  }

  void prepareManualLocationEditor() {
    manualLocationController.text =
        currentLocation?.name ?? '';

    manualLocationController.selection =
        TextSelection.fromPosition(
          TextPosition(
            offset:
            manualLocationController
                .text.length,
          ),
        );

    manualLocationSuggestions = [];
    isSearchingManualLocation = false;

    notifyListeners();
  }

  void clearDestination() {
    _destinationDebounce?.cancel();

    searchController.clear();
    selectedDestination = null;
    destinationSuggestions = [];
    isSearchingDestination = false;

    notifyListeners();

    searchFocusNode.requestFocus();
  }

  void clearDestinationSuggestions() {
    destinationSuggestions = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _destinationDebounce?.cancel();
    _manualLocationDebounce?.cancel();

    searchController.dispose();
    manualLocationController.dispose();
    searchFocusNode.dispose();

    super.dispose();
  }
}