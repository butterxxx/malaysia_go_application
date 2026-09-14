import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';


class RouteCoordinate {
  final double latitude;
  final double longitude;

  const RouteCoordinate({
    required this.latitude,
    required this.longitude,
  });
}

class PhotoCheckInResult {
  final String checkInId;
  final int xpAwarded;
  final int pointsAwarded;
  final bool alreadyCheckedIn;
  final String photoUrl;

  const PhotoCheckInResult({
    required this.checkInId,
    required this.xpAwarded,
    required this.pointsAwarded,
    required this.alreadyCheckedIn,
    required this.photoUrl,
  });
}

class OngoingTripService {
  OngoingTripService({
    SupabaseClient? client,
  }) : supabase =
      client ??
          Supabase.instance.client;

  final SupabaseClient supabase;

  // ============================================================
  // TRIPS
  // ============================================================

  Future<List<Map<String, dynamic>>>
  loadTripsByStatus(
      String status,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw StateError(
        'Please login first.',
      );
    }

    final owned = await supabase
        .from('trips')
        .select()
        .eq('user_id', user.id)
        .eq(
      'trip_status',
      status,
    );

    List<dynamic> memberRows =
    const [];

    try {
      memberRows = await supabase
          .from('trip_members')
          .select(
        'trip_id, role',
      )
          .eq(
        'user_id',
        user.id,
      );
    } catch (_) {
      memberRows = const [];
    }

    final ownedIds = <String>{
      for (final raw in owned)
        (raw as Map)['id']
            .toString(),
    };

    final joinedIds = <String>[];
    final roleByTrip =
    <String, String>{};

    for (final raw in memberRows) {
      final row =
      Map<String, dynamic>.from(
        raw as Map,
      );

      final id =
          row['trip_id']
              ?.toString() ??
              '';

      if (id.isEmpty) {
        continue;
      }

      roleByTrip[id] =
          row['role']
              ?.toString() ??
              'editor';

      if (!ownedIds.contains(id)) {
        joinedIds.add(id);
      }
    }

    List<dynamic> joined =
    const [];

    if (joinedIds.isNotEmpty) {
      joined = await supabase
          .from('trips')
          .select()
          .inFilter(
        'id',
        joinedIds,
      )
          .eq(
        'trip_status',
        status,
      );
    }

    final merged =
    <String,
        Map<String, dynamic>>{};

    for (final raw in owned) {
      final row =
      Map<String, dynamic>.from(
        raw as Map,
      );

      row['_membership_role'] =
      'owner';

      merged[
      row['id'].toString()] = row;
    }

    for (final raw in joined) {
      final row =
      Map<String, dynamic>.from(
        raw as Map,
      );

      row['_membership_role'] =
          roleByTrip[
          row['id']
              .toString()] ??
              'editor';

      merged[
      row['id'].toString()] = row;
    }

    final result =
    merged.values.toList();

    result.sort(
          (a, b) {
        final ad =
        DateTime.tryParse(
          (a['start_date'] ??
              a['started_at'] ??
              '')
              .toString(),
        );

        final bd =
        DateTime.tryParse(
          (b['start_date'] ??
              b['started_at'] ??
              '')
              .toString(),
        );

        if (ad == null &&
            bd == null) {
          return 0;
        }

        if (ad == null) {
          return 1;
        }

        if (bd == null) {
          return -1;
        }

        return ad.compareTo(bd);
      },
    );

    return result;
  }

  // ============================================================
  // ITINERARY
  // ============================================================

  Future<List<Map<String, dynamic>>>
  loadItinerary(
      String tripId,
      ) async {
    final daysRaw = await supabase
        .from('itinerary_days')
        .select()
        .eq(
      'trip_id',
      tripId,
    );

    final days = (daysRaw as List)
        .map(
          (e) =>
      Map<String, dynamic>.from(
        e as Map,
      ),
    )
        .toList();

    days.sort(
          (a, b) =>
          _dayNumber(a).compareTo(
            _dayNumber(b),
          ),
    );

    for (final day in days) {
      final dayId =
          day['id']
              ?.toString() ??
              '';

      if (dayId.isEmpty) {
        day['stops'] =
        <Map<String, dynamic>>[];
        continue;
      }

      List<dynamic> itemsRaw;

      try {
        itemsRaw = await supabase
            .from(
          'itinerary_items',
        )
            .select()
            .eq(
          'itinerary_day_id',
          dayId,
        );
      } catch (_) {
        itemsRaw = await supabase
            .from(
          'itinerary_items',
        )
            .select()
            .eq(
          'day_id',
          dayId,
        );
      }

      final items = itemsRaw
          .map(
            (e) =>
        Map<String, dynamic>.from(
          e as Map,
        ),
      )
          .toList();

      items.sort(
            (a, b) =>
            _itemOrder(a).compareTo(
              _itemOrder(b),
            ),
      );

      for (final item in items) {
        final placeId =
        _firstString(
          item,
          const [
            'place_id',
            'destination_place_id',
          ],
        );

        if (placeId.isEmpty) {
          continue;
        }

        try {
          final place =
          await supabase
              .from('places')
              .select()
              .eq(
            'id',
            placeId,
          )
              .maybeSingle();

          if (place != null) {
            item['place'] =
            Map<String, dynamic>.from(
              place,
            );
          }
        } catch (_) {}
      }

      day['stops'] = items;
    }

    return days;
  }

  // ============================================================
  // CHECK-INS
  // ============================================================

  Future<List<Map<String, dynamic>>>
  loadCheckIns(
      String tripId,
      ) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      return [];
    }

    try {
      final rows = await supabase
          .from('trip_checkins')
          .select()
          .eq(
        'trip_id',
        tripId,
      )
          .eq(
        'user_id',
        user.id,
      )
          .order(
        'checked_in_at',
        ascending: true,
      );

      return (rows as List)
          .map(
            (e) =>
        Map<String, dynamic>.from(
          e as Map,
        ),
      )
          .toList();
    } catch (e) {
      // Do not silently pretend the user has zero check-ins if the
      // schema/query itself is broken.
      throw StateError(
        'Unable to load check-ins: $e',
      );
    }
  }

  Future<PhotoCheckInResult>
  checkInWithPhoto({
    required String tripId,
    required String placeId,
    required Uint8List photoBytes,
    required String fileExtension,
    String? itineraryItemId,
  }) async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw StateError(
        'Please login first.',
      );
    }

    if (tripId.trim().isEmpty) {
      throw StateError(
        'Trip ID is missing.',
      );
    }

    if (placeId.trim().isEmpty) {
      throw StateError(
        'Place ID is missing.',
      );
    }

    if (photoBytes.isEmpty) {
      throw StateError(
        'A photo is required before check-in.',
      );
    }

    final String ext =
    _safeImageExtension(
      fileExtension,
    );

    final String fileName =
        '${DateTime.now().millisecondsSinceEpoch}.$ext';

    final String storagePath =
        '${user.id}/$tripId/$placeId/$fileName';

    final String contentType =
    _contentTypeForExtension(
      ext,
    );

    await supabase.storage
        .from('trip-checkins')
        .uploadBinary(
      storagePath,
      photoBytes,
      fileOptions: FileOptions(
        upsert: false,
        contentType:
        contentType,
      ),
    );

    final String photoUrl =
    supabase.storage
        .from('trip-checkins')
        .getPublicUrl(
      storagePath,
    );

    try {
      final dynamic raw =
      await supabase.rpc(
        'create_photo_checkin_and_reward',
        params: {
          'p_trip_id':
          tripId,
          'p_place_id':
          placeId,
          'p_itinerary_item_id':
          itineraryItemId == null ||
              itineraryItemId
                  .trim()
                  .isEmpty
              ? null
              : itineraryItemId,
          'p_photo_path':
          storagePath,
          'p_photo_url':
          photoUrl,
        },
      );

      final map =
      raw is Map
          ? Map<String,
          dynamic>.from(
        raw,
      )
          : <String, dynamic>{};

      final bool already =
          map['already_checked_in'] ==
              true;

      if (already) {
        // The newly uploaded file is not needed.
        try {
          await supabase.storage
              .from('trip-checkins')
              .remove([
            storagePath,
          ]);
        } catch (_) {}
      }

      return PhotoCheckInResult(
        checkInId:
        (map['checkin_id'] ?? '')
            .toString(),
        xpAwarded:
        _asInt(
          map['xp_awarded'],
        ),
        pointsAwarded:
        _asInt(
          map['points_awarded'],
        ),
        alreadyCheckedIn:
        already,
        photoUrl: photoUrl,
      );
    } catch (e) {
      // Prevent orphaned storage objects if the DB transaction fails.
      try {
        await supabase.storage
            .from('trip-checkins')
            .remove([
          storagePath,
        ]);
      } catch (_) {}

      rethrow;
    }
  }


  // ============================================================
  // ROAD ROUTE GEOMETRY
  // ============================================================
  //
  // OSM provides the map tiles. Geoapify routing provides the actual
  // road-following geometry, matching the AI itinerary map behaviour.
  //
  // No attraction or city is hardcoded. The waypoints come entirely
  // from the saved itinerary's place coordinates.
  // ============================================================

  Future<List<RouteCoordinate>>
  loadRoadRouteForStops(
      List<Map<String, dynamic>> stops, {
        String mode = 'drive',
      }) async {
    final String apiKey =
    (dotenv.env['GEOAPIFY_API_KEY'] ??
        dotenv.env['GEOAPIFY_KEY'] ??
        '')
        .trim();

    if (apiKey.isEmpty) {
      throw StateError(
        'Geoapify API key is missing from .env.',
      );
    }

    final coordinates =
    <RouteCoordinate>[];

    for (final stop in stops) {
      final place =
      _placeFromStop(stop);

      final double lat =
      _asDouble(
        place['latitude'] ??
            stop['latitude'],
      );

      final double lng =
      _asDouble(
        place['longitude'] ??
            stop['longitude'],
      );

      if (lat == 0 || lng == 0) {
        continue;
      }

      coordinates.add(
        RouteCoordinate(
          latitude: lat,
          longitude: lng,
        ),
      );
    }

    if (coordinates.length < 2) {
      return coordinates;
    }

    final String waypoints =
    coordinates
        .map(
          (p) =>
      '${p.latitude},${p.longitude}',
    )
        .join('|');

    final Uri uri = Uri.https(
      'api.geoapify.com',
      '/v1/routing',
      {
        'waypoints': waypoints,
        'mode': mode,
        'apiKey': apiKey,
      },
    );

    final response =
    await http.get(uri);

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw StateError(
        'Unable to load road route '
            '(HTTP ${response.statusCode}).',
      );
    }

    final dynamic decoded =
    jsonDecode(
      response.body,
    );

    if (decoded is! Map) {
      throw StateError(
        'Invalid route response.',
      );
    }

    final features =
    decoded['features'];

    if (features is! List ||
        features.isEmpty) {
      return [];
    }

    final first =
        features.first;

    if (first is! Map) {
      return [];
    }

    final geometry =
    first['geometry'];

    if (geometry is! Map) {
      return [];
    }

    return _parseGeoJsonGeometry(
      Map<String, dynamic>.from(
        geometry,
      ),
    );
  }

  List<RouteCoordinate>
  _parseGeoJsonGeometry(
      Map<String, dynamic> geometry,
      ) {
    final String type =
    (geometry['type'] ?? '')
        .toString();

    final dynamic coordinates =
    geometry['coordinates'];

    final result =
    <RouteCoordinate>[];

    if (type == 'LineString' &&
        coordinates is List) {
      _appendLineString(
        coordinates,
        result,
      );
    } else if (type ==
        'MultiLineString' &&
        coordinates is List) {
      for (final line
      in coordinates) {
        if (line is List) {
          _appendLineString(
            line,
            result,
          );
        }
      }
    }

    return result;
  }

  void _appendLineString(
      List<dynamic> line,
      List<RouteCoordinate> output,
      ) {
    for (final point in line) {
      if (point is! List ||
          point.length < 2) {
        continue;
      }

      // GeoJSON coordinate order is longitude, latitude.
      final double lng =
      _asDouble(point[0]);

      final double lat =
      _asDouble(point[1]);

      if (lat == 0 || lng == 0) {
        continue;
      }

      output.add(
        RouteCoordinate(
          latitude: lat,
          longitude: lng,
        ),
      );
    }
  }

  Map<String, dynamic> _placeFromStop(
      Map<String, dynamic> stop,
      ) {
    final rawPlace =
    stop['place'];

    if (rawPlace is Map) {
      return Map<String, dynamic>.from(
        rawPlace,
      );
    }

    final rawPlaces =
    stop['places'];

    if (rawPlaces is Map) {
      return Map<String, dynamic>.from(
        rawPlaces,
      );
    }

    return stop;
  }

  // ============================================================
  // CROWD
  // ============================================================

  Future<Map<String, dynamic>?>
  loadCrowd(
      String placeId,
      ) async {
    if (placeId.isEmpty) {
      return null;
    }

    try {
      final rows = await supabase
          .from(
        'place_crowd_forecasts',
      )
          .select()
          .eq(
        'place_id',
        placeId,
      )
          .limit(1);

      if ((rows as List).isEmpty) {
        return null;
      }

      return Map<String, dynamic>.from(
        rows.first as Map,
      );
    } catch (_) {
      return null;
    }
  }

  // ============================================================
  // REWARD BALANCE
  // ============================================================

  Future<Map<String, dynamic>>
  loadMyRewardBalance() async {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      return {
        'xp': 0,
        'points': 0,
      };
    }

    try {
      final row = await supabase
          .from('profiles')
          .select('xp, points')
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      if (row == null) {
        return {
          'xp': 0,
          'points': 0,
        };
      }

      return {
        'xp': _asInt(
          row['xp'],
        ),
        'points': _asInt(
          row['points'],
        ),
      };
    } catch (_) {
      return {
        'xp': 0,
        'points': 0,
      };
    }
  }

  // ============================================================
  // COMPLETE TRIP
  // ============================================================

  Future<void> completeTrip(
      String tripId, {
        String? reason,
      }) async {
    await supabase.rpc(
      'complete_ongoing_trip',
      params: {
        'p_trip_id': tripId,
        'p_completion_reason':
        reason?.trim().isEmpty == true
            ? null
            : reason?.trim(),
      },
    );
  }

  Future<void> softDeleteTrip({
    required String tripId,
    required String reason,
  }) async {
    final cleaned =
    reason.trim();

    if (cleaned.isEmpty) {
      throw StateError(
        'Please choose a reason.',
      );
    }

    await supabase.rpc(
      'soft_delete_trip',
      params: {
        'p_trip_id': tripId,
        'p_reason': cleaned,
      },
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static int _dayNumber(
      Map<String, dynamic> row,
      ) {
    for (final key in const [
      'day_number',
      'day_index',
      'sequence',
      'sort_order',
    ]) {
      final value = row[key];

      if (value is num) {
        return value.toInt();
      }

      final parsed =
      int.tryParse(
        value?.toString() ?? '',
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return 0;
  }

  static int _itemOrder(
      Map<String, dynamic> row,
      ) {
    for (final key in const [
      'sequence_no',
      'stop_order',
      'sort_order',
      'sequence',
      'item_order',
      'position',
    ]) {
      final value = row[key];

      if (value is num) {
        return value.toInt();
      }

      final parsed =
      int.tryParse(
        value?.toString() ?? '',
      );

      if (parsed != null) {
        return parsed;
      }
    }

    return 0;
  }

  static String _firstString(
      Map<String, dynamic> row,
      List<String> keys,
      ) {
    for (final key in keys) {
      final value = row[key];

      if (value != null &&
          value
              .toString()
              .trim()
              .isNotEmpty) {
        return value
            .toString()
            .trim();
      }
    }

    return '';
  }

  static double _asDouble(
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

  static int _asInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  static String _safeImageExtension(
      String value,
      ) {
    final lower =
    value
        .trim()
        .toLowerCase()
        .replaceAll('.', '');

    switch (lower) {
      case 'png':
        return 'png';
      case 'webp':
        return 'webp';
      case 'jpeg':
      case 'jpg':
      default:
        return 'jpg';
    }
  }

  static String _contentTypeForExtension(
      String ext,
      ) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
