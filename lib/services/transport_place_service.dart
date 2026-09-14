import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../models/transport_location_model.dart';

class TransportPlaceService {
  static const String _apiKey = '54916a3a6f7a4e2da43e53ec9ff67a59';

  static const String _autocompleteUrl =
      'https://api.geoapify.com/v1/geocode/autocomplete';

  static const String _searchUrl = 'https://api.geoapify.com/v1/geocode/search';

  static const String _reverseUrl =
      'https://api.geoapify.com/v1/geocode/reverse';

  static const String _penangFilter = 'rect:100.1700,5.1000,100.5600,5.6500';

  static const String _penangBias = 'proximity:100.3900,5.4000';

  Future<List<TransportLocationModel>> autocomplete(String query) async {
    final String value = query.trim();

    if (value.length < 2) {
      return [];
    }

    final Uri uri = Uri.parse(_autocompleteUrl).replace(
      queryParameters: {
        'text': value,
        'format': 'json',
        'filter': _penangFilter,
        'bias': _penangBias,
        'limit': '6',
        'lang': 'en',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('Unable to retrieve location suggestions.');
    }

    final Map<String, dynamic> data = jsonDecode(response.body);

    final List<dynamic> results = data['results'] as List<dynamic>? ?? [];

    return results
        .map(_locationFromGeoapify)
        .whereType<TransportLocationModel>()
        .toList();
  }

  Future<TransportLocationModel?> searchOne(String query) async {
    final String value = query.trim();

    if (value.isEmpty) {
      return null;
    }

    final Uri uri = Uri.parse(_searchUrl).replace(
      queryParameters: {
        'text': value,
        'format': 'json',
        'filter': _penangFilter,
        'bias': _penangBias,
        'limit': '1',
        'lang': 'en',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('Unable to search location.');
    }

    final Map<String, dynamic> data = jsonDecode(response.body);

    final List<dynamic> results = data['results'] as List<dynamic>? ?? [];

    if (results.isEmpty) {
      return null;
    }

    return _locationFromGeoapify(results.first);
  }

  Future<TransportLocationModel?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    final Uri uri = Uri.parse(_reverseUrl).replace(
      queryParameters: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'format': 'json',
        'lang': 'en',
        'apiKey': _apiKey,
      },
    );

    final http.Response response = await http.get(uri);

    if (response.statusCode != 200) {
      return null;
    }

    final Map<String, dynamic> data = jsonDecode(response.body);

    final List<dynamic> results = data['results'] as List<dynamic>? ?? [];

    if (results.isEmpty) {
      return null;
    }

    final Map<String, dynamic> result = Map<String, dynamic>.from(
      results.first as Map,
    );

    final double? resultLatitude = double.tryParse(
      result['lat']?.toString() ?? '',
    );

    final double? resultLongitude = double.tryParse(
      result['lon']?.toString() ?? '',
    );

    if (resultLatitude == null || resultLongitude == null) {
      return null;
    }

    if (!_isInsidePenangBounds(
      latitude: resultLatitude,
      longitude: resultLongitude,
    )) {
      return null;
    }

    final String name = _buildShortName(result);

    return TransportLocationModel(
      name: name,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<TransportLocationModel> getCurrentLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Please enable location services.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Location permission is required.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. Please enable it in settings.',
      );
    }

    final Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    final TransportLocationModel? location = await reverseGeocode(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    if (location != null) {
      return location;
    }

    return TransportLocationModel(
      name: 'Current Location',
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  TransportLocationModel? _locationFromGeoapify(dynamic raw) {
    if (raw is! Map) {
      return null;
    }

    final Map<String, dynamic> item = Map<String, dynamic>.from(raw);

    final dynamic latValue = item['lat'];
    final dynamic lonValue = item['lon'];

    if (latValue == null || lonValue == null) {
      return null;
    }

    final double? latitude = double.tryParse(latValue.toString());

    final double? longitude = double.tryParse(lonValue.toString());

    if (latitude == null || longitude == null) {
      return null;
    }

    if (!_isInsidePenangBounds(latitude: latitude, longitude: longitude)) {
      return null;
    }

    final String name = _buildDisplayName(item);

    return TransportLocationModel(
      name: name,
      latitude: latitude,
      longitude: longitude,
    );
  }

  bool _isInsidePenangBounds({
    required double latitude,
    required double longitude,
  }) {
    return latitude >= 5.1000 &&
        latitude <= 5.6500 &&
        longitude >= 100.1700 &&
        longitude <= 100.5600;
  }

  String _buildDisplayName(Map<String, dynamic> item) {
    final String? formatted = item['formatted']?.toString().trim();

    if (formatted != null && formatted.isNotEmpty) {
      return formatted;
    }

    return _buildShortName(item);
  }

  String _buildShortName(Map<String, dynamic> item) {
    final List<String> parts = [];

    void addPart(dynamic value) {
      if (value == null) {
        return;
      }

      final String text = value.toString().trim();

      if (text.isEmpty) {
        return;
      }

      if (!parts.contains(text)) {
        parts.add(text);
      }
    }

    addPart(item['name']);
    addPart(item['suburb']);
    addPart(item['city']);
    addPart(item['county']);
    addPart(item['state']);

    if (parts.isEmpty) {
      return 'Selected Location';
    }

    return parts.take(3).join(', ');
  }
}
