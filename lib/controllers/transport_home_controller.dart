import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/transport_location_model.dart';
import '../services/transport_place_service.dart';
import '../utils/transport_location_matcher.dart';

class TransportHomeController extends ChangeNotifier {
  static TransportLocationModel? _sessionCurrentLocation;

  static TransportLocationModel? _sessionSelectedDestination;

  static final List<TransportLocationModel> _sessionSelectedDestinations = [];

  static String _sessionSearchText = '';

  final TransportPlaceService placeService;

  final TextEditingController searchController = TextEditingController();

  final TextEditingController additionalDestinationController =
  TextEditingController();

  final TextEditingController manualLocationController =
  TextEditingController();

  final FocusNode searchFocusNode = FocusNode();

  final FocusNode additionalDestinationFocusNode = FocusNode();

  TransportLocationModel? currentLocation;
  TransportLocationModel? selectedDestination;

  final List<TransportLocationModel> selectedDestinations = [];

  List<TransportLocationModel> destinationSuggestions = [];

  List<TransportLocationModel> additionalDestinationSuggestions = [];

  List<TransportLocationModel> manualLocationSuggestions = [];

  bool isDetectingLocation = false;
  bool isSearchingDestination = false;
  bool isSearchingAdditionalDestination = false;
  bool isSearchingManualLocation = false;
  bool isResolvingDestination = false;
  bool isResolvingAdditionalDestination = false;

  String? additionalDestinationError;

  Timer? _destinationDebounce;
  Timer? _additionalDestinationDebounce;
  Timer? _manualLocationDebounce;

  int _destinationRequestId = 0;
  int _additionalDestinationRequestId = 0;
  int _manualRequestId = 0;

  TransportHomeController({TransportPlaceService? placeService})
      : placeService = placeService ?? TransportPlaceService() {
    currentLocation = _sessionCurrentLocation;

    selectedDestination = _sessionSelectedDestination;

    selectedDestinations.addAll(_sessionSelectedDestinations);

    searchController.text = _sessionSearchText;

    if (currentLocation != null) {
      manualLocationController.text = currentLocation!.name;
    }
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

  bool get hasCurrentLocation => currentLocation != null;

  double? get latitude => currentLocation?.latitude;

  double? get longitude => currentLocation?.longitude;

  bool get hasSelectedDestinations => selectedDestinations.isNotEmpty;

  bool get isMultiDestination => selectedDestinations.length >= 2;

  bool get canAddDestination => selectedDestinations.isNotEmpty;

  Future<String?> detectCurrentLocation() async {
    if (isDetectingLocation) {
      return null;
    }

    isDetectingLocation = true;
    notifyListeners();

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

      TransportLocationModel? location;

      try {
        location = await placeService.reverseGeocode(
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

      _sessionCurrentLocation = currentLocation;

      manualLocationController.text = currentLocation!.name;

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

  void onDestinationChanged(String value) {
    selectedDestination = null;

    _sessionSelectedDestination = null;
    _sessionSearchText = value;

    if (selectedDestinations.isNotEmpty &&
        value.trim() != selectedDestinations.first.name.trim()) {
      selectedDestinations.clear();
      _sessionSelectedDestinations.clear();
    }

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

    _destinationDebounce = Timer(const Duration(milliseconds: 350), () {
      _loadDestinationSuggestions(query);
    });
  }

  Future<void> _loadDestinationSuggestions(String query) async {
    final int requestId = ++_destinationRequestId;

    try {
      final List<TransportLocationModel> results = await placeService
          .autocomplete(query);

      if (requestId != _destinationRequestId) {
        return;
      }

      destinationSuggestions = results;
    } catch (_) {
      if (requestId != _destinationRequestId) {
        return;
      }

      destinationSuggestions = [];
    } finally {
      if (requestId == _destinationRequestId) {
        isSearchingDestination = false;

        notifyListeners();
      }
    }
  }

  void selectDestination(TransportLocationModel location) {
    selectedDestination = location;

    _sessionSelectedDestination = location;
    _sessionSearchText = location.name;

    searchController.text = location.name;

    destinationSuggestions = [];
    isSearchingDestination = false;

    notifyListeners();
  }

  Future<TransportLocationModel?> resolveDestination() async {
    final String query = searchController.text.trim();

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
      final TransportLocationModel? location = await placeService.searchOne(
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

  String? setPrimaryJourneyDestination(TransportLocationModel location) {
    if (currentLocation != null && _samePlace(currentLocation!, location)) {
      return 'The destination cannot be the same as your starting point.';
    }

    selectedDestination = location;

    searchController.text = location.name;

    destinationSuggestions = [];
    isSearchingDestination = false;

    selectedDestinations
      ..clear()
      ..add(location);

    _sessionSelectedDestination = location;
    _sessionSearchText = location.name;
    _sessionSelectedDestinations
      ..clear()
      ..add(location);

    notifyListeners();

    return null;
  }

  void prepareAdditionalDestinationSearch() {
    _additionalDestinationDebounce?.cancel();

    additionalDestinationController.clear();

    additionalDestinationSuggestions = [];

    isSearchingAdditionalDestination = false;

    isResolvingAdditionalDestination = false;

    additionalDestinationError = null;

    notifyListeners();
  }

  void onAdditionalDestinationChanged(String value) {
    _additionalDestinationDebounce?.cancel();

    if (additionalDestinationError != null) {
      additionalDestinationError = null;
    }

    final String query = value.trim();

    if (query.length < 2) {
      additionalDestinationSuggestions = [];

      isSearchingAdditionalDestination = false;

      notifyListeners();

      return;
    }

    isSearchingAdditionalDestination = true;

    notifyListeners();

    _additionalDestinationDebounce = Timer(
      const Duration(milliseconds: 350),
          () {
        _loadAdditionalDestinationSuggestions(query);
      },
    );
  }

  Future<void> _loadAdditionalDestinationSuggestions(String query) async {
    final int requestId = ++_additionalDestinationRequestId;

    try {
      final List<TransportLocationModel> results = await placeService
          .autocomplete(query);

      if (requestId != _additionalDestinationRequestId) {
        return;
      }

      additionalDestinationSuggestions = results;
    } catch (_) {
      if (requestId != _additionalDestinationRequestId) {
        return;
      }

      additionalDestinationSuggestions = [];
    } finally {
      if (requestId == _additionalDestinationRequestId) {
        isSearchingAdditionalDestination = false;

        notifyListeners();
      }
    }
  }

  Future<TransportLocationModel?> resolveAdditionalDestination() async {
    final String query = additionalDestinationController.text.trim();

    if (query.isEmpty) {
      return null;
    }

    isResolvingAdditionalDestination = true;

    additionalDestinationSuggestions = [];

    notifyListeners();

    try {
      return await placeService.searchOne(query);
    } finally {
      isResolvingAdditionalDestination = false;

      notifyListeners();
    }
  }

  void setAdditionalDestinationError(String? message) {
    additionalDestinationError = message;
    notifyListeners();
  }

  String? addJourneyDestination(TransportLocationModel location) {
    if (selectedDestinations.isEmpty) {
      return 'Please select your first destination first.';
    }

    if (currentLocation != null && _samePlace(currentLocation!, location)) {
      return 'The destination cannot be the same as your starting point.';
    }

    final bool duplicated = selectedDestinations.any((
        TransportLocationModel item,
        ) {
      return _samePlace(item, location);
    });

    if (duplicated) {
      return 'This destination has already been added.';
    }

    selectedDestinations.add(location);

    _sessionSelectedDestinations
      ..clear()
      ..addAll(selectedDestinations);

    additionalDestinationController.clear();

    additionalDestinationSuggestions = [];

    isSearchingAdditionalDestination = false;

    additionalDestinationError = null;

    notifyListeners();

    return null;
  }

  void removeJourneyDestinationAt(int index) {
    if (index < 0 || index >= selectedDestinations.length) {
      return;
    }

    selectedDestinations.removeAt(index);

    _sessionSelectedDestinations
      ..clear()
      ..addAll(selectedDestinations);

    if (selectedDestinations.isEmpty) {
      selectedDestination = null;
      _sessionSelectedDestination = null;
      _sessionSearchText = '';

      searchController.clear();

      destinationSuggestions = [];

      isSearchingDestination = false;
    } else if (index == 0) {
      selectedDestination = selectedDestinations.first;
      _sessionSelectedDestination = selectedDestination;
      _sessionSearchText = selectedDestinations.first.name;

      searchController.text = selectedDestinations.first.name;

      destinationSuggestions = [];

      isSearchingDestination = false;
    }

    notifyListeners();
  }

  void clearJourneyDestinations() {
    selectedDestinations.clear();
    _sessionSelectedDestinations.clear();

    clearDestination();
  }

  void onManualLocationChanged(String value) {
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

    _manualLocationDebounce = Timer(const Duration(milliseconds: 350), () {
      _loadManualLocationSuggestions(query);
    });
  }

  Future<void> _loadManualLocationSuggestions(String query) async {
    final int requestId = ++_manualRequestId;

    try {
      final List<TransportLocationModel> results = await placeService
          .autocomplete(query);

      if (requestId != _manualRequestId) {
        return;
      }

      manualLocationSuggestions = results;
    } catch (_) {
      if (requestId != _manualRequestId) {
        return;
      }

      manualLocationSuggestions = [];
    } finally {
      if (requestId == _manualRequestId) {
        isSearchingManualLocation = false;

        notifyListeners();
      }
    }
  }

  void setManualLocation(TransportLocationModel location) {
    currentLocation = location;
    _sessionCurrentLocation = location;

    manualLocationController.text = location.name;

    manualLocationSuggestions = [];

    notifyListeners();
  }

  Future<String?> resolveManualLocation() async {
    final String query = manualLocationController.text.trim();

    if (query.isEmpty) {
      return 'Please enter a location.';
    }

    try {
      final TransportLocationModel? location = await placeService.searchOne(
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
    manualLocationController.text = currentLocation?.name ?? '';

    manualLocationController.selection = TextSelection.fromPosition(
      TextPosition(offset: manualLocationController.text.length),
    );

    manualLocationSuggestions = [];

    isSearchingManualLocation = false;

    notifyListeners();
  }

  void clearDestination() {
    _destinationDebounce?.cancel();

    searchController.clear();

    selectedDestination = null;
    _sessionSelectedDestination = null;
    _sessionSearchText = '';

    destinationSuggestions = [];

    isSearchingDestination = false;

    notifyListeners();

    searchFocusNode.requestFocus();
  }

  void clearDestinationSuggestions() {
    destinationSuggestions = [];

    notifyListeners();
  }

  bool _samePlace(
      TransportLocationModel first,
      TransportLocationModel second,
      ) {
    return TransportLocationMatcher.isSamePlace(
      first,
      second,
    );
  }

  @override
  void dispose() {
    _destinationDebounce?.cancel();

    _additionalDestinationDebounce?.cancel();

    _manualLocationDebounce?.cancel();

    searchController.dispose();

    additionalDestinationController.dispose();

    manualLocationController.dispose();

    searchFocusNode.dispose();

    additionalDestinationFocusNode.dispose();

    super.dispose();
  }
}
