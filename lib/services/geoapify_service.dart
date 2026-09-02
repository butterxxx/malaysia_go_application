import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/transport_destination_model.dart';

class GeoapifyService {
  static const String _apiKey = '54916a3a6f7a4e2da43e53ec9ff67a59';

  Future<List<TransportDestinationModel>>
  autocompleteDestination({
    required String query,
    double? latitude,
    double? longitude,
  }) async {
    final String value = query.trim();

    if (value.length < 2) {
      return [];
    }

    if (_apiKey.isEmpty) {
      throw Exception(
        'Geoapify API key is missing.',
      );
    }

    final Map<String, String> parameters = {
      'text': value,
      'format': 'json',
      'filter': 'countrycode:my',
      'lang': 'en',
      'limit': '5',
      'apiKey': _apiKey,
    };

    if (latitude != null && longitude != null) {
      parameters['bias'] =
      'proximity:$longitude,$latitude';
    }

    final Uri uri = Uri.https(
      'api.geoapify.com',
      '/v1/geocode/autocomplete',
      parameters,
    );

    final http.Response response =
    await http.get(uri).timeout(
      const Duration(seconds: 12),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Unable to retrieve destination suggestions.',
      );
    }

    final dynamic decoded =
    jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      return [];
    }

    final dynamic rawResults =
    decoded['results'];

    if (rawResults is! List) {
      return [];
    }

    final List<TransportDestinationModel>
    destinations = [];

    final Set<String> duplicateCheck = {};

    for (final dynamic item in rawResults) {
      if (item is! Map<String, dynamic>) {
        continue;
      }

      final double? latitude =
      _toDouble(item['lat']);

      final double? longitude =
      _toDouble(item['lon']);

      if (latitude == null ||
          longitude == null) {
        continue;
      }

      final String formattedAddress =
      (item['formatted'] ?? '')
          .toString()
          .trim();

      final String addressLine1 =
      (item['address_line1'] ?? '')
          .toString()
          .trim();

      final String resultName =
      (item['name'] ?? '')
          .toString()
          .trim();

      String name = resultName;

      if (name.isEmpty) {
        name = addressLine1;
      }

      if (name.isEmpty) {
        name = formattedAddress;
      }

      if (name.isEmpty) {
        continue;
      }

      final String address =
      formattedAddress.isNotEmpty
          ? formattedAddress
          : name;

      final String placeId =
      (item['place_id'] ?? '')
          .toString()
          .trim();

      final String uniqueKey =
      placeId.isNotEmpty
          ? placeId
          : '$latitude,$longitude';

      if (!duplicateCheck.add(uniqueKey)) {
        continue;
      }

      destinations.add(
        TransportDestinationModel(
          placeId: placeId,
          name: name,
          address: address,
          latitude: latitude,
          longitude: longitude,
        ),
      );
    }

    return destinations;
  }

  double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value);
    }

    return null;
  }
}