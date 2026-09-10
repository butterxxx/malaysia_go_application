import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/nearby_transport_facility_model.dart';
import '../utils/transport_api_config.dart';

class NearbyTransportFacilityService {
  static const String _placesEndpoint =
      'https://api.geoapify.com/v2/places';

  static const double _earthRadiusKm =
  6371.0;

  static const double _defaultRadiusKm =
  2.0;

  static const int _maxBusStops = 20;
  static const int _maxFerryFacilities = 10;
  static const int _maxParkingFacilities = 20;

  final SupabaseClient _client;

  NearbyTransportFacilityService({
    SupabaseClient? client,
  }) : _client =
      client ?? Supabase.instance.client;

  Future<List<NearbyTransportFacilityModel>>
  getNearbyFacilities({
    required double latitude,
    required double longitude,
    double radiusKm = _defaultRadiusKm,
  }) async {
    final List<dynamic> results =
    await Future.wait<dynamic>([
      _safeLoadBusStops(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      ),
      _safeLoadGeoapifyFacilities(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      ),
    ]);

    final List<NearbyTransportFacilityModel>
    busStops =
    results[0]
    as List<NearbyTransportFacilityModel>;

    final List<NearbyTransportFacilityModel>
    externalFacilities =
    results[1]
    as List<NearbyTransportFacilityModel>;

    final List<NearbyTransportFacilityModel>
    combined = [
      ...busStops,
      ...externalFacilities,
    ];

    combined.sort(
          (a, b) =>
          a.distanceKm.compareTo(
            b.distanceKm,
          ),
    );

    return combined;
  }

  Future<List<NearbyTransportFacilityModel>>
  _safeLoadBusStops({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    try {
      return await _loadBusStops(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      );
    } catch (_) {
      return [];
    }
  }

  Future<List<NearbyTransportFacilityModel>>
  _safeLoadGeoapifyFacilities({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    try {
      return await _loadGeoapifyFacilities(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      );
    } catch (_) {
      return [];
    }
  }

  Future<List<NearbyTransportFacilityModel>>
  _loadBusStops({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    final List<Map<String, dynamic>>
    stopRows =
    await _pagedSelect(
      table: 'transit_stop',
      columns:
      'stop_id,stop_code,stop_name,latitude,longitude',
    );

    final Map<String, List<String>>
    routesByStop =
    await _loadRoutesByStop();

    final List<NearbyTransportFacilityModel>
    result = [];

    for (final Map<String, dynamic> row
    in stopRows) {
      final double stopLatitude =
      _toDouble(
        row['latitude'],
      );

      final double stopLongitude =
      _toDouble(
        row['longitude'],
      );

      if (stopLatitude == 0 ||
          stopLongitude == 0) {
        continue;
      }

      if (!_isPenangIsland(
        stopLatitude,
        stopLongitude,
      )) {
        continue;
      }

      final double distanceKm =
      _distanceKm(
        latitude,
        longitude,
        stopLatitude,
        stopLongitude,
      );

      if (distanceKm > radiusKm) {
        continue;
      }

      final String stopId =
      row['stop_id'].toString();

      final String stopName =
      row['stop_name']
          ?.toString()
          .trim()
          .isNotEmpty ==
          true
          ? row['stop_name'].toString()
          : 'Bus Stop';

      result.add(
        NearbyTransportFacilityModel(
          id: 'bus_$stopId',
          name: stopName,
          type:
          NearbyTransportFacilityType
              .busStop,
          latitude: stopLatitude,
          longitude: stopLongitude,
          distanceKm: distanceKm,
          routeNumbers:
          routesByStop[stopId] ??
              const [],
        ),
      );
    }

    result.sort(
          (a, b) =>
          a.distanceKm.compareTo(
            b.distanceKm,
          ),
    );

    if (result.length > _maxBusStops) {
      return result
          .take(_maxBusStops)
          .toList();
    }

    return result;
  }

  Future<Map<String, List<String>>>
  _loadRoutesByStop() async {
    try {
      final List<Map<String, dynamic>>
      rows =
      await _pagedSelect(
        table: 'transit_stop_routes',
        columns: '*',
      );

      final Map<String, Set<String>>
      routeSets = {};

      for (final Map<String, dynamic> row
      in rows) {
        final String? stopId =
        _firstString(
          row,
          const [
            'stop_id',
          ],
        );

        final String? routeNumber =
        _firstString(
          row,
          const [
            'route_short_name',
            'route_number',
            'route_name',
            'route_id',
          ],
        );

        if (stopId == null ||
            routeNumber == null) {
          continue;
        }

        routeSets.putIfAbsent(
          stopId,
              () => <String>{},
        );

        routeSets[stopId]!.add(
          routeNumber,
        );
      }

      final Map<String, List<String>>
      output = {};

      for (final entry
      in routeSets.entries) {
        final List<String> routes =
        entry.value.toList()
          ..sort(
            _compareRouteNumbers,
          );

        output[entry.key] = routes;
      }

      return output;
    } catch (_) {
      return {};
    }
  }

  Future<List<NearbyTransportFacilityModel>>
  _loadGeoapifyFacilities({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    final String apiKey =
        TransportApiConfig.geoapifyApiKey;

    if (apiKey.isEmpty ||
        apiKey == 'YOUR_GEOAPIFY_API_KEY') {
      return [];
    }

    final int radiusMeters =
    (radiusKm * 1000).round();

    final Uri uri =
    Uri.parse(
      _placesEndpoint,
    ).replace(
      queryParameters: {
        'categories':
        'public_transport.ferry,parking',
        'filter':
        'circle:$longitude,$latitude,$radiusMeters',
        'bias':
        'proximity:$longitude,$latitude',
        'limit': '50',
        'lang': 'en',
        'apiKey': apiKey,
      },
    );

    final Map<String, dynamic> json =
    await _getJson(
      uri,
    );

    final dynamic features =
    json['features'];

    if (features is! List) {
      return [];
    }

    final List<NearbyTransportFacilityModel>
    ferryFacilities = [];

    final List<NearbyTransportFacilityModel>
    parkingFacilities = [];

    final Set<String> seenIds = {};

    for (final dynamic feature
    in features) {
      if (feature is! Map) {
        continue;
      }

      final dynamic rawProperties =
      feature['properties'];

      if (rawProperties is! Map) {
        continue;
      }

      final Map<String, dynamic>
      properties =
      Map<String, dynamic>.from(
        rawProperties,
      );

      final double facilityLatitude =
      _toDouble(
        properties['lat'],
      );

      final double facilityLongitude =
      _toDouble(
        properties['lon'],
      );

      if (facilityLatitude == 0 ||
          facilityLongitude == 0) {
        continue;
      }

      if (!_isPenangIsland(
        facilityLatitude,
        facilityLongitude,
      )) {
        continue;
      }

      final NearbyTransportFacilityType?
      type =
      _facilityTypeFromProperties(
        properties,
      );

      if (type == null) {
        continue;
      }

      final String placeId =
          properties['place_id']
              ?.toString() ??
              '${facilityLatitude}_'
                  '$facilityLongitude';

      if (!seenIds.add(placeId)) {
        continue;
      }

      final String name =
      _facilityName(
        properties,
        type,
      );

      final String? address =
      _nullableString(
        properties['formatted'],
      );

      double distanceKm =
          _toDouble(
            properties['distance'],
          ) /
              1000;

      if (distanceKm <= 0) {
        distanceKm =
            _distanceKm(
              latitude,
              longitude,
              facilityLatitude,
              facilityLongitude,
            );
      }

      if (distanceKm > radiusKm) {
        continue;
      }

      final NearbyTransportFacilityModel
      facility =
      NearbyTransportFacilityModel(
        id:
        '${type.name}_$placeId',
        name: name,
        type: type,
        latitude: facilityLatitude,
        longitude: facilityLongitude,
        distanceKm: distanceKm,
        address: address,
      );

      if (type ==
          NearbyTransportFacilityType
              .ferry) {
        ferryFacilities.add(
          facility,
        );
      } else if (type ==
          NearbyTransportFacilityType
              .parking) {
        parkingFacilities.add(
          facility,
        );
      }
    }

    ferryFacilities.sort(
          (a, b) =>
          a.distanceKm.compareTo(
            b.distanceKm,
          ),
    );

    parkingFacilities.sort(
          (a, b) =>
          a.distanceKm.compareTo(
            b.distanceKm,
          ),
    );

    return [
      ...ferryFacilities.take(
        _maxFerryFacilities,
      ),
      ...parkingFacilities.take(
        _maxParkingFacilities,
      ),
    ];
  }

  NearbyTransportFacilityType?
  _facilityTypeFromProperties(
      Map<String, dynamic> properties,
      ) {
    final dynamic rawCategories =
    properties['categories'];

    if (rawCategories is! List) {
      return null;
    }

    final List<String> categories =
    rawCategories
        .map(
          (item) =>
          item.toString(),
    )
        .toList();

    if (categories.any(
          (category) =>
      category ==
          'public_transport.ferry' ||
          category.startsWith(
            'public_transport.ferry.',
          ),
    )) {
      return NearbyTransportFacilityType
          .ferry;
    }

    if (categories.any(
          (category) =>
      category == 'parking' ||
          category.startsWith(
            'parking.',
          ),
    )) {
      return NearbyTransportFacilityType
          .parking;
    }

    return null;
  }

  String _facilityName(
      Map<String, dynamic> properties,
      NearbyTransportFacilityType type,
      ) {
    final String? name =
    _nullableString(
      properties['name'],
    );

    if (name != null) {
      return name;
    }

    final String? addressLine =
    _nullableString(
      properties['address_line1'],
    );

    if (addressLine != null) {
      return addressLine;
    }

    switch (type) {
      case NearbyTransportFacilityType
          .ferry:
        return 'Ferry Terminal';

      case NearbyTransportFacilityType
          .parking:
        return 'Parking';

      case NearbyTransportFacilityType
          .busStop:
        return 'Bus Stop';
    }
  }

  Future<
      List<Map<String, dynamic>>>
  _pagedSelect({
    required String table,
    required String columns,
  }) async {
    const int pageSize = 1000;

    int start = 0;

    final List<Map<String, dynamic>>
    result = [];

    while (true) {
      final dynamic response =
      await _client
          .from(table)
          .select(columns)
          .range(
        start,
        start + pageSize - 1,
      );

      if (response is! List) {
        break;
      }

      for (final dynamic row
      in response) {
        if (row is Map) {
          result.add(
            Map<String, dynamic>.from(
              row,
            ),
          );
        }
      }

      if (response.length < pageSize) {
        break;
      }

      start += pageSize;
    }

    return result;
  }

  Future<Map<String, dynamic>> _getJson(
      Uri uri,
      ) async {
    final HttpClient client =
    HttpClient();

    try {
      final HttpClientRequest request =
      await client
          .getUrl(uri)
          .timeout(
        const Duration(
          seconds: 20,
        ),
      );

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json',
      );

      final HttpClientResponse response =
      await request
          .close()
          .timeout(
        const Duration(
          seconds: 25,
        ),
      );

      final String body =
      await utf8.decoder
          .bind(response)
          .join();

      if (response.statusCode != 200) {
        throw Exception(
          'Places request failed '
              '(${response.statusCode}).',
        );
      }

      final dynamic decoded =
      jsonDecode(body);

      if (decoded
      is! Map<String, dynamic>) {
        throw Exception(
          'Invalid Places response.',
        );
      }

      return decoded;
    } finally {
      client.close(
        force: true,
      );
    }
  }

  static double _distanceKm(
      double latitude1,
      double longitude1,
      double latitude2,
      double longitude2,
      ) {
    final double latDifference =
    _toRadians(
      latitude2 - latitude1,
    );

    final double lonDifference =
    _toRadians(
      longitude2 - longitude1,
    );

    final double a =
        math.sin(latDifference / 2) *
            math.sin(
              latDifference / 2,
            ) +
            math.cos(
              _toRadians(latitude1),
            ) *
                math.cos(
                  _toRadians(latitude2),
                ) *
                math.sin(
                  lonDifference / 2,
                ) *
                math.sin(
                  lonDifference / 2,
                );

    final double c =
        2 *
            math.atan2(
              math.sqrt(a),
              math.sqrt(1 - a),
            );

    return _earthRadiusKm * c;
  }

  static double _toRadians(
      double value,
      ) {
    return value * math.pi / 180;
  }

  static double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  static String? _nullableString(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    final String text =
    value.toString().trim();

    return text.isEmpty ? null : text;
  }

  static String? _firstString(
      Map<String, dynamic> map,
      List<String> keys,
      ) {
    for (final String key in keys) {
      final String? value =
      _nullableString(
        map[key],
      );

      if (value != null) {
        return value;
      }
    }

    return null;
  }

  static int _compareRouteNumbers(
      String a,
      String b,
      ) {
    final int? numberA =
    int.tryParse(
      a.replaceAll(
        RegExp(r'[^0-9]'),
        '',
      ),
    );

    final int? numberB =
    int.tryParse(
      b.replaceAll(
        RegExp(r'[^0-9]'),
        '',
      ),
    );

    if (numberA != null &&
        numberB != null &&
        numberA != numberB) {
      return numberA.compareTo(
        numberB,
      );
    }

    return a.compareTo(b);
  }

  static bool _isPenangIsland(
      double latitude,
      double longitude,
      ) {
    return latitude >= 5.20 &&
        latitude <= 5.55 &&
        longitude >= 100.15 &&
        longitude <= 100.36;
  }
}