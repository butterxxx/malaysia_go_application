import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../models/unified_place.dart';

class GeoapifyPlaceService {
  GeoapifyPlaceService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  String get _apiKey {
    final key = dotenv.env['GEOAPIFY_API_KEY']?.trim();
    if (key == null || key.isEmpty) throw StateError('Missing GEOAPIFY_API_KEY');
    return key;
  }

  Future<List<UnifiedPlace>> searchByText({
    required String query,
    double? biasLatitude,
    double? biasLongitude,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'text': query,
      'format': 'geojson',
      'limit': '$limit',
      'filter': 'countrycode:my',
      'apiKey': _apiKey,
    };
    if (biasLatitude != null && biasLongitude != null) {
      params['bias'] = 'proximity:$biasLongitude,$biasLatitude';
    }

    final r = await _client.get(Uri.https('api.geoapify.com', '/v1/geocode/search', params));
    _ok(r);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    return (body['features'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => _fromFeature(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<UnifiedPlace>> nearby({
    required double latitude,
    required double longitude,
    required List<String> categories,
    int radiusMeters = 5000,
    int limit = 40,
  }) async {
    if (categories.isEmpty) return const [];
    final params = <String, String>{
      'categories': categories.join(','),
      'filter': 'circle:$longitude,$latitude,$radiusMeters',
      'bias': 'proximity:$longitude,$latitude',
      'limit': '$limit',
      'apiKey': _apiKey,
    };

    final r = await _client.get(Uri.https('api.geoapify.com', '/v2/places', params));
    _ok(r);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    return (body['features'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => _fromFeature(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<UnifiedPlace?> details(String placeId) async {
    final r = await _client.get(Uri.https('api.geoapify.com', '/v2/place-details', {
      'id': placeId,
      'features': 'details',
      'apiKey': _apiKey,
    }));
    _ok(r);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final features = body['features'] as List? ?? const [];
    if (features.isEmpty) return null;
    return _fromFeature(Map<String, dynamic>.from(features.first as Map));
  }

  UnifiedPlace _fromFeature(Map<String, dynamic> feature) {
    final p = Map<String, dynamic>.from((feature['properties'] as Map?) ?? const {});
    final wiki = Map<String, dynamic>.from((p['wiki_and_media'] as Map?) ?? const {});
    final image = _s(wiki['image']);
    final categories = (p['categories'] as List? ?? const []).map((e) => '$e').toList();

    return UnifiedPlace(
      id: null,
      name: _s(p['name']) ?? _s(p['address_line1']) ?? 'Unknown place',
      externalSource: 'geoapify',
      externalPlaceId: _s(p['place_id']),
      latitude: _d(p['lat']),
      longitude: _d(p['lon']),
      formattedAddress: _s(p['formatted']),
      addressLine1: _s(p['address_line1']),
      addressLine2: _s(p['address_line2']),
      houseNumber: _s(p['housenumber']),
      street: _s(p['street']),
      postcode: _s(p['postcode']),
      city: _s(p['city']),
      state: _s(p['state']),
      country: _s(p['country']),
      countryCode: _s(p['country_code']),
      categories: categories,
      placeType: _type(categories),
      openingHoursRaw: _s(p['opening_hours']),
      website: _s(p['website']),
      phone: _s(p['phone']),
      imagePath: null,
      imageUrl: image,
      imageSource: image == null ? null : 'geoapify_wiki_media',
      imageAttribution: _s(wiki['wikimedia_commons']) != null ? 'Wikimedia Commons' : null,
      wikidataId: _s(wiki['wikidata']),
      wikipediaUrl: _s(wiki['wikipedia']),
      wikimediaCommons: _s(wiki['wikimedia_commons']),
      rating: null,
      priceTier: null,
      entryFee: null,
      isFromDatabase: false,
    );
  }

  static String? _type(List<String> c) {
    final s = c.join(' ').toLowerCase();
    if (s.contains('restaurant')) return 'restaurant';
    if (s.contains('cafe')) return 'cafe';
    if (s.contains('museum')) return 'museum';
    if (s.contains('shopping_mall')) return 'shopping_mall';
    if (s.contains('park')) return 'park';
    if (s.contains('attraction')) return 'attraction';
    return c.isEmpty ? null : c.first;
  }

  static String? _s(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }

  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  static void _ok(http.Response r) {
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Geoapify ${r.statusCode}: ${r.body}');
    }
  }
}
