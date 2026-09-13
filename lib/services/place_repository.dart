import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/unified_place.dart';
import 'geoapify_place_service.dart';

class PlaceRepository {
  PlaceRepository({SupabaseClient? supabase, GeoapifyPlaceService? geoapify})
      : _supabase = supabase ?? Supabase.instance.client,
        _geoapify = geoapify ?? GeoapifyPlaceService();

  final SupabaseClient _supabase;
  final GeoapifyPlaceService _geoapify;

  Future<List<UnifiedPlace>> searchPlaces({
    required String query,
    double? biasLatitude,
    double? biasLongitude,
    bool includeExternal = true,
  }) async {
    final q = query.trim().replaceAll(',', ' ');
    if (q.isEmpty) return const [];

    final rows = await _supabase
        .from('places')
        .select()
        .or('name.ilike.%$q%,address.ilike.%$q%,city.ilike.%$q%,area_group.ilike.%$q%,place_type.ilike.%$q%')
        .eq('routing_enabled', true)
        .limit(30);

    final local = (rows as List)
        .whereType<Map>()
        .map((e) => UnifiedPlace.fromDb(Map<String, dynamic>.from(e)))
        .toList();

    if (!includeExternal || local.length >= 12) return local;

    final external = await _geoapify.searchByText(
      query: '$query Penang Malaysia',
      biasLatitude: biasLatitude,
      biasLongitude: biasLongitude,
      limit: 20,
    );

    return _merge(local, external);
  }

  Future<List<UnifiedPlace>> nearbyPlaces({
    required double latitude,
    required double longitude,
    required List<String> categories,
    int radiusMeters = 5000,
  }) async {
    final rows = await _supabase
        .from('places')
        .select()
        .eq('routing_enabled', true)
        .limit(500);

    final local = (rows as List)
        .whereType<Map>()
        .map((e) => UnifiedPlace.fromDb(Map<String, dynamic>.from(e)))
        .where((p) => _km(latitude, longitude, p.latitude, p.longitude) <= radiusMeters / 1000)
        .toList()
      ..sort((a, b) => _km(latitude, longitude, a.latitude, a.longitude)
          .compareTo(_km(latitude, longitude, b.latitude, b.longitude)));

    if (local.length >= 20) return local.take(50).toList();

    final external = await _geoapify.nearby(
      latitude: latitude,
      longitude: longitude,
      categories: categories,
      radiusMeters: radiusMeters,
      limit: 50,
    );
    return _merge(local, external).take(50).toList();
  }

  Future<UnifiedPlace> getDetails(UnifiedPlace place) async {
    if (place.externalSource == 'geoapify' &&
        place.externalPlaceId != null &&
        place.externalPlaceId!.isNotEmpty) {
      return await _geoapify.details(place.externalPlaceId!) ?? place;
    }
    return place;
  }

  Future<Map<String, dynamic>> saveExternalPlace(
      UnifiedPlace place, {
        String? areaGroup,
      }) async {
    final d = await getDetails(place);

    final payload = <String, dynamic>{
      'name': d.name,
      'external_source': 'geoapify',
      'external_place_id': d.externalPlaceId,
      'latitude': d.latitude,
      'longitude': d.longitude,
      'address': d.formattedAddress,
      'address_line1': d.addressLine1,
      'address_line2': d.addressLine2,
      'house_number': d.houseNumber,
      'street': d.street,
      'postcode': d.postcode,
      'city': d.city,
      'state': d.state,
      'country': d.country,
      'country_code': d.countryCode,
      'external_categories': d.categories,
      'place_type': d.placeType,
      'opening_hours_raw': d.openingHoursRaw,
      'website': d.website,
      'phone': d.phone,
      'image_url': d.imageUrl,
      'image_source': d.imageSource,
      'image_attribution': d.imageAttribution,
      'wikidata_id': d.wikidataId,
      'wikipedia_url': d.wikipediaUrl,
      'wikimedia_commons': d.wikimediaCommons,
      if (areaGroup != null) 'area_group': areaGroup,
      'routing_enabled': true,
      'enrichment_status': 'enriched',
      'enriched_at': DateTime.now().toIso8601String(),
    }..removeWhere((k, v) => v == null);

    final existing = d.externalPlaceId == null
        ? const []
        : await _supabase
        .from('places')
        .select('id')
        .eq('external_source', 'geoapify')
        .eq('external_place_id', d.externalPlaceId!)
        .limit(1);

    if ((existing as List).isNotEmpty) {
      return Map<String, dynamic>.from(
        await _supabase
            .from('places')
            .update(payload)
            .eq('id', existing.first['id'])
            .select()
            .single(),
      );
    }

    return Map<String, dynamic>.from(
      await _supabase.from('places').insert(payload).select().single(),
    );
  }

  List<UnifiedPlace> _merge(List<UnifiedPlace> a, List<UnifiedPlace> b) {
    final out = <UnifiedPlace>[...a];
    for (final x in b) {
      final dup = out.any((y) {
        if (x.externalPlaceId != null && x.externalPlaceId == y.externalPlaceId) return true;
        return _norm(x.name) == _norm(y.name) &&
            _km(x.latitude, x.longitude, y.latitude, y.longitude) < .15;
      });
      if (!dup) out.add(x);
    }
    return out;
  }

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  static double _km(double a, double b, double c, double d) {
    const r = 6371.0;
    double rad(double x) => x * pi / 180;
    final dLat = rad(c - a), dLon = rad(d - b);
    final h = sin(dLat / 2) * sin(dLat / 2) +
        cos(rad(a)) * cos(rad(c)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(h), sqrt(1 - h));
  }
}
