import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/nearby_transport_facility_model.dart';
import '../models/transport_gtfs_model.dart';
import 'transport_gtfs_service.dart';

class NearbyTransportFacilityService {
  static const List<String> _overpassUrls = [
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  static const double defaultRadiusKm = 5.0;

  static const double _parkingRadiusKm = 5.0;
  static const double _trainRadiusKm = 15.0;

  final SupabaseClient _client;
  final TransportGtfsService gtfsService;

  NearbyTransportFacilityService({
    SupabaseClient? client,
    TransportGtfsService? gtfsService,
  }) : _client = client ?? Supabase.instance.client,
       gtfsService = gtfsService ?? TransportGtfsService();

  Future<List<NearbyTransportFacilityModel>> getNearbyFacilities({
    required double latitude,
    required double longitude,
    double radiusKm = defaultRadiusKm,
  }) async {
    final List<List<NearbyTransportFacilityModel>> groups = await Future.wait([
      _loadBusStops(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      ),
      _loadBicycleStations(
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
      ),
      _loadParking(latitude: latitude, longitude: longitude),
      _loadFerryTerminals(latitude: latitude, longitude: longitude),
      _loadTrainStations(latitude: latitude, longitude: longitude),
    ]);

    final List<NearbyTransportFacilityModel> result = [];

    for (final List<NearbyTransportFacilityModel> group in groups) {
      result.addAll(group);
    }

    final List<NearbyTransportFacilityModel> unique = _removeFacilityDuplicates(
      result,
    );

    unique.sort((
      NearbyTransportFacilityModel first,
      NearbyTransportFacilityModel second,
    ) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    return unique;
  }

  Future<List<NearbyTransportFacilityModel>> _loadBusStops({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    try {
      await gtfsService.ensureLoaded();

      final List<NearbyTransportFacilityModel> result = [];

      for (final TransportGtfsStop stop in gtfsService.stops) {
        if (!_isPenangIsland(stop.latitude, stop.longitude)) {
          continue;
        }

        final double distanceKm = _distanceKm(
          latitude,
          longitude,
          stop.latitude,
          stop.longitude,
        );

        if (distanceKm > radiusKm) {
          continue;
        }

        final String name = stop.stopName.trim();

        result.add(
          NearbyTransportFacilityModel(
            id: 'gtfs_${stop.stopId}',
            name: name.isEmpty ? 'Bus Stop' : name,
            type: NearbyTransportFacilityType.busStop,
            latitude: stop.latitude,
            longitude: stop.longitude,
            distanceKm: distanceKm,
            source: 'GTFS',
          ),
        );
      }

      final List<NearbyTransportFacilityModel> unique =
          _removeFacilityDuplicates(result);

      unique.sort((
        NearbyTransportFacilityModel first,
        NearbyTransportFacilityModel second,
      ) {
        return first.distanceKm.compareTo(second.distanceKm);
      });

      return unique.take(30).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<NearbyTransportFacilityModel>> _loadBicycleStations({
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    try {
      final dynamic response = await _client
          .from('linkbike_station')
          .select()
          .order('station_no');

      if (response is! List) {
        return [];
      }

      final List<NearbyTransportFacilityModel> result = [];

      for (final dynamic raw in response) {
        if (raw is! Map) {
          continue;
        }

        final bool isActive = _toBool(raw['is_active'], defaultValue: true);

        if (!isActive) {
          continue;
        }

        final String accessType =
            raw['access_type']?.toString().trim().toLowerCase() ?? '';

        if (accessType == 'private') {
          continue;
        }

        final String name =
            (raw['station_name'] ?? raw['name'] ?? 'LinkBike Station')
                .toString()
                .trim();

        final String normalisedName = name.toLowerCase();

        if (normalisedName.contains('intel08') ||
            normalisedName.contains('intel09')) {
          continue;
        }

        final double? stationLatitude = _toDouble(raw['latitude']);

        final double? stationLongitude = _toDouble(raw['longitude']);

        if (stationLatitude == null ||
            stationLongitude == null ||
            stationLatitude == 0 ||
            stationLongitude == 0) {
          continue;
        }

        if (!_isPenangIsland(stationLatitude, stationLongitude)) {
          continue;
        }

        final double distanceKm = _distanceKm(
          latitude,
          longitude,
          stationLatitude,
          stationLongitude,
        );

        if (distanceKm > radiusKm) {
          continue;
        }

        final int totalDocks = _toInt(raw['total_docks']);

        final String id =
            (raw['linkbike_station_id'] ??
                    raw['station_id'] ??
                    raw['id'] ??
                    raw['station_no'] ??
                    '')
                .toString();

        result.add(
          NearbyTransportFacilityModel(
            id: 'linkbike_$id',
            name: name.isEmpty ? 'LinkBike Station' : name,
            type: NearbyTransportFacilityType.bicycleStation,
            latitude: stationLatitude,
            longitude: stationLongitude,
            distanceKm: distanceKm,
            detail: totalDocks > 0 ? '$totalDocks docks' : null,
            source: 'LinkBike',
          ),
        );
      }

      final List<NearbyTransportFacilityModel> unique =
          _removeFacilityDuplicates(result);

      unique.sort((
        NearbyTransportFacilityModel first,
        NearbyTransportFacilityModel second,
      ) {
        return first.distanceKm.compareTo(second.distanceKm);
      });

      return unique.take(30).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<NearbyTransportFacilityModel>> _loadParking({
    required double latitude,
    required double longitude,
  }) async {
    final int radiusMetres = (_parkingRadiusKm * 1000).round();

    final String query =
        '''
[out:json][timeout:25];
nwr["amenity"="parking"](around:$radiusMetres,$latitude,$longitude);
out tags center;
''';

    final List<Map<String, dynamic>> elements = await _requestOverpass(query);

    final List<NearbyTransportFacilityModel> result = [];

    for (final Map<String, dynamic> item in elements) {
      final Map<String, dynamic> tags = _tagsFromItem(item);

      final double? itemLatitude = _osmLatitude(item);

      final double? itemLongitude = _osmLongitude(item);

      if (itemLatitude == null || itemLongitude == null) {
        continue;
      }

      if (!_isPenangIsland(itemLatitude, itemLongitude)) {
        continue;
      }

      final double distanceKm = _distanceKm(
        latitude,
        longitude,
        itemLatitude,
        itemLongitude,
      );

      if (distanceKm > _parkingRadiusKm) {
        continue;
      }

      final String access =
          tags['access']?.toString().trim().toLowerCase() ?? '';

      if (access == 'no') {
        continue;
      }

      final String rawName =
          (tags['name:en'] ?? tags['name'] ?? tags['official_name'] ?? '')
              .toString()
              .trim();

      final String parkingType = tags['parking']?.toString().trim() ?? '';

      final String name;

      if (rawName.isNotEmpty) {
        name = rawName;
      } else if (parkingType.isNotEmpty) {
        name = '${_formatTagValue(parkingType)} Parking';
      } else {
        name = 'Parking Area';
      }

      final List<String> details = [];

      if (parkingType.isNotEmpty) {
        details.add(_formatTagValue(parkingType));
      }

      if (access == 'private') {
        details.add('Private');
      } else if (access == 'customers') {
        details.add('Customers');
      } else if (access == 'permissive') {
        details.add('Permissive');
      } else if (access == 'destination') {
        details.add('Destination Access');
      }

      final String fee = tags['fee']?.toString().trim().toLowerCase() ?? '';

      if (fee == 'yes') {
        details.add('Paid');
      } else if (fee == 'no') {
        details.add('Free');
      }

      final String capacity = tags['capacity']?.toString().trim() ?? '';

      if (capacity.isNotEmpty) {
        details.add('$capacity spaces');
      }

      final String elementType = item['type']?.toString() ?? 'osm';

      final String elementId = item['id']?.toString() ?? '';

      result.add(
        NearbyTransportFacilityModel(
          id: 'osm_parking_${elementType}_$elementId',
          name: name,
          type: NearbyTransportFacilityType.parking,
          latitude: itemLatitude,
          longitude: itemLongitude,
          distanceKm: distanceKm,
          detail: details.isEmpty ? null : details.join(' · '),
          source: 'OpenStreetMap',
        ),
      );
    }

    final List<NearbyTransportFacilityModel> unique = _removeFacilityDuplicates(
      result,
    );

    unique.sort((
      NearbyTransportFacilityModel first,
      NearbyTransportFacilityModel second,
    ) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    return unique.take(40).toList();
  }

  Future<List<NearbyTransportFacilityModel>> _loadFerryTerminals({
    required double latitude,
    required double longitude,
  }) async {
    const List<Map<String, dynamic>> terminals = [
      {
        'id': 'raja_tun_uda',
        'name': 'Raja Tun Uda Ferry Terminal',
        'latitude': 5.4144453,
        'longitude': 100.3420128,
      },
      {
        'id': 'sultan_abdul_halim',
        'name': 'Sultan Abdul Halim Ferry Terminal',
        'latitude': 5.3948602,
        'longitude': 100.3653495,
      },
    ];

    final List<NearbyTransportFacilityModel> result = [];

    for (final Map<String, dynamic> terminal in terminals) {
      final double terminalLatitude = terminal['latitude'] as double;

      final double terminalLongitude = terminal['longitude'] as double;

      final double distanceKm = _distanceKm(
        latitude,
        longitude,
        terminalLatitude,
        terminalLongitude,
      );

      result.add(
        NearbyTransportFacilityModel(
          id: 'ferry_${terminal['id']}',
          name: terminal['name'] as String,
          type: NearbyTransportFacilityType.ferryTerminal,
          latitude: terminalLatitude,
          longitude: terminalLongitude,
          distanceKm: distanceKm,
          detail: 'Penang Ferry',
          source: 'Malaysia GO',
        ),
      );
    }

    result.sort((
      NearbyTransportFacilityModel first,
      NearbyTransportFacilityModel second,
    ) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    return result;
  }

  Future<List<NearbyTransportFacilityModel>> _loadTrainStations({
    required double latitude,
    required double longitude,
  }) async {
    final int radiusMetres = (_trainRadiusKm * 1000).round();

    final String query =
        '''
[out:json][timeout:25];
nwr["railway"~"^(station|halt)\$"](around:$radiusMetres,$latitude,$longitude);
out tags center;
''';

    final List<Map<String, dynamic>> elements = await _requestOverpass(query);

    final List<NearbyTransportFacilityModel> result = [];

    for (final Map<String, dynamic> item in elements) {
      final Map<String, dynamic> tags = _tagsFromItem(item);

      final double? itemLatitude = _osmLatitude(item);

      final double? itemLongitude = _osmLongitude(item);

      if (itemLatitude == null || itemLongitude == null) {
        continue;
      }

      if (!_isPenangMainland(itemLatitude, itemLongitude)) {
        continue;
      }

      if (!_isNormalTrainStation(tags)) {
        continue;
      }

      final double distanceKm = _distanceKm(
        latitude,
        longitude,
        itemLatitude,
        itemLongitude,
      );

      if (distanceKm > _trainRadiusKm) {
        continue;
      }

      final String rawName =
          (tags['name:en'] ?? tags['name'] ?? tags['official_name'] ?? '')
              .toString()
              .trim();

      final String operator = tags['operator']?.toString().trim() ?? '';

      final String network = tags['network']?.toString().trim() ?? '';

      final String railway =
          tags['railway']?.toString().trim().toLowerCase() ?? '';

      String? detail;

      if (operator.isNotEmpty) {
        detail = operator;
      } else if (network.isNotEmpty) {
        detail = network;
      } else if (railway == 'halt') {
        detail = 'Railway Halt';
      } else {
        detail = 'Railway Station';
      }

      final String elementType = item['type']?.toString() ?? 'osm';

      final String elementId = item['id']?.toString() ?? '';

      result.add(
        NearbyTransportFacilityModel(
          id: 'osm_train_${elementType}_$elementId',
          name: rawName.isEmpty ? 'Train Station' : rawName,
          type: NearbyTransportFacilityType.trainStation,
          latitude: itemLatitude,
          longitude: itemLongitude,
          distanceKm: distanceKm,
          detail: detail,
          source: 'OpenStreetMap',
        ),
      );
    }

    final List<NearbyTransportFacilityModel> unique = _removeFacilityDuplicates(
      result,
    );

    unique.sort((
      NearbyTransportFacilityModel first,
      NearbyTransportFacilityModel second,
    ) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    return unique.take(10).toList();
  }

  bool _isNormalTrainStation(Map<String, dynamic> tags) {
    final String railway =
        tags['railway']?.toString().trim().toLowerCase() ?? '';

    final String station =
        tags['station']?.toString().trim().toLowerCase() ?? '';

    final String funicular =
        tags['funicular']?.toString().trim().toLowerCase() ?? '';

    final String tram = tags['tram']?.toString().trim().toLowerCase() ?? '';

    final String subway = tags['subway']?.toString().trim().toLowerCase() ?? '';

    final String monorail =
        tags['monorail']?.toString().trim().toLowerCase() ?? '';

    final String lightRail =
        tags['light_rail']?.toString().trim().toLowerCase() ?? '';

    final String name = (tags['name:en'] ?? tags['name'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    if (station == 'funicular' ||
        railway == 'funicular' ||
        funicular == 'yes') {
      return false;
    }

    if (station == 'tram' || tram == 'yes') {
      return false;
    }

    if (station == 'subway' || subway == 'yes') {
      return false;
    }

    if (station == 'monorail' || monorail == 'yes') {
      return false;
    }

    if (station == 'light_rail' || lightRail == 'yes') {
      return false;
    }

    if (name.contains('funicular') ||
        name.contains('penang hill') ||
        name.contains('bukit bendera')) {
      return false;
    }

    return railway == 'station' || railway == 'halt';
  }

  Future<List<Map<String, dynamic>>> _requestOverpass(String query) async {
    final Completer<List<Map<String, dynamic>>> completer =
        Completer<List<Map<String, dynamic>>>();

    int remaining = _overpassUrls.length;

    for (final String endpoint in _overpassUrls) {
      _requestOverpassEndpoint(endpoint: endpoint, query: query).then((
        List<Map<String, dynamic>>? result,
      ) {
        if (result != null && !completer.isCompleted) {
          completer.complete(result);
          return;
        }

        remaining--;

        if (remaining == 0 && !completer.isCompleted) {
          completer.complete([]);
        }
      });
    }

    return completer.future;
  }

  Future<List<Map<String, dynamic>>?> _requestOverpassEndpoint({
    required String endpoint,
    required String query,
  }) async {
    final List<Map<String, dynamic>>? postResult = await _tryOverpassPost(
      endpoint: endpoint,
      query: query,
    );

    if (postResult != null) {
      return postResult;
    }

    return _tryOverpassGet(endpoint: endpoint, query: query);
  }

  Future<List<Map<String, dynamic>>?> _tryOverpassPost({
    required String endpoint,
    required String query,
  }) async {
    try {
      final String body = 'data=${Uri.encodeQueryComponent(query)}';

      final http.Response response = await http
          .post(
            Uri.parse(endpoint),
            headers: const {
              'Accept': 'application/json',
              'Content-Type':
                  'application/x-www-form-urlencoded; charset=UTF-8',
              'User-Agent': 'MalaysiaGO/1.0 TransportationModule',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      return _decodeOverpassResponse(response);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>?> _tryOverpassGet({
    required String endpoint,
    required String query,
  }) async {
    try {
      final Uri uri = Uri.parse(
        endpoint,
      ).replace(queryParameters: {'data': query});

      final http.Response response = await http
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'MalaysiaGO/1.0 TransportationModule',
            },
          )
          .timeout(const Duration(seconds: 25));

      return _decodeOverpassResponse(response);
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>>? _decodeOverpassResponse(http.Response response) {
    if (response.statusCode != 200) {
      return null;
    }

    try {
      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        return null;
      }

      final dynamic rawElements = decoded['elements'];

      if (rawElements is! List) {
        return null;
      }

      final List<Map<String, dynamic>> result = [];

      for (final dynamic raw in rawElements) {
        if (raw is! Map) {
          continue;
        }

        result.add(Map<String, dynamic>.from(raw));
      }

      return result;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _tagsFromItem(Map<String, dynamic> item) {
    final dynamic rawTags = item['tags'];

    if (rawTags is! Map) {
      return <String, dynamic>{};
    }

    return Map<String, dynamic>.from(rawTags);
  }

  double? _osmLatitude(Map<String, dynamic> item) {
    final double? direct = _toDouble(item['lat']);

    if (direct != null) {
      return direct;
    }

    final dynamic rawCenter = item['center'];

    if (rawCenter is Map) {
      return _toDouble(rawCenter['lat']);
    }

    return null;
  }

  double? _osmLongitude(Map<String, dynamic> item) {
    final double? direct = _toDouble(item['lon']);

    if (direct != null) {
      return direct;
    }

    final dynamic rawCenter = item['center'];

    if (rawCenter is Map) {
      return _toDouble(rawCenter['lon']);
    }

    return null;
  }

  List<NearbyTransportFacilityModel> _removeFacilityDuplicates(
    List<NearbyTransportFacilityModel> items,
  ) {
    final List<NearbyTransportFacilityModel> sorted =
        List<NearbyTransportFacilityModel>.from(items);

    sorted.sort((
      NearbyTransportFacilityModel first,
      NearbyTransportFacilityModel second,
    ) {
      return first.distanceKm.compareTo(second.distanceKm);
    });

    final List<NearbyTransportFacilityModel> result = [];

    for (final NearbyTransportFacilityModel candidate in sorted) {
      final bool duplicate = result.any((
        NearbyTransportFacilityModel existing,
      ) {
        if (existing.type != candidate.type) {
          return false;
        }

        final double distanceBetween = _distanceKm(
          existing.latitude,
          existing.longitude,
          candidate.latitude,
          candidate.longitude,
        );

        final String existingName = _normaliseFacilityName(existing.name);

        final String candidateName = _normaliseFacilityName(candidate.name);

        if (existingName == candidateName && distanceBetween <= 0.12) {
          return true;
        }

        if (candidate.type == NearbyTransportFacilityType.trainStation &&
            distanceBetween <= 0.20) {
          return true;
        }

        if (candidate.type == NearbyTransportFacilityType.ferryTerminal &&
            distanceBetween <= 0.15) {
          return true;
        }

        if (candidate.type == NearbyTransportFacilityType.bicycleStation &&
            existingName == candidateName &&
            distanceBetween <= 0.05) {
          return true;
        }

        if (candidate.type == NearbyTransportFacilityType.busStop &&
            existingName == candidateName &&
            distanceBetween <= 0.05) {
          return true;
        }

        if (candidate.type == NearbyTransportFacilityType.parking) {
          final bool bothGeneric =
              _isGenericParkingName(existingName) &&
              _isGenericParkingName(candidateName);

          if (bothGeneric && distanceBetween <= 0.05) {
            return true;
          }

          if (existingName == candidateName && distanceBetween <= 0.10) {
            return true;
          }
        }

        return false;
      });

      if (!duplicate) {
        result.add(candidate);
      }
    }

    return result;
  }

  String _normaliseFacilityName(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _isGenericParkingName(String value) {
    return value == 'parking area' ||
        value == 'parking' ||
        value == 'surface parking' ||
        value == 'multi storey parking' ||
        value == 'underground parking' ||
        value == 'street side parking';
  }

  bool _isPenangIsland(double latitude, double longitude) {
    return latitude >= 5.10 &&
        latitude <= 5.55 &&
        longitude >= 100.17 &&
        longitude <= 100.36;
  }

  bool _isPenangMainland(double latitude, double longitude) {
    return latitude >= 5.20 &&
        latitude <= 5.50 &&
        longitude > 100.36 &&
        longitude <= 100.50;
  }

  double _distanceKm(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    const double earthRadiusKm = 6371.0;

    final double lat1 = _radians(latitude1);

    final double lat2 = _radians(latitude2);

    final double dLat = _radians(latitude2 - latitude1);

    final double dLon = _radians(longitude2 - longitude1);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusKm * c;
  }

  double _radians(double value) {
    return value * math.pi / 180;
  }

  String _formatTagValue(String value) {
    final String cleaned = value
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim();

    if (cleaned.isEmpty) {
      return value;
    }

    return cleaned
        .split(RegExp(r'\s+'))
        .map((String part) {
          if (part.isEmpty) {
            return part;
          }

          return '${part[0].toUpperCase()}'
              '${part.substring(1).toLowerCase()}';
        })
        .join(' ');
  }

  static double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _toBool(dynamic value, {required bool defaultValue}) {
    if (value is bool) {
      return value;
    }

    if (value == null) {
      return defaultValue;
    }

    final String text = value.toString().trim().toLowerCase();

    if (text == 'true' || text == '1') {
      return true;
    }

    if (text == 'false' || text == '0') {
      return false;
    }

    return defaultValue;
  }
}
