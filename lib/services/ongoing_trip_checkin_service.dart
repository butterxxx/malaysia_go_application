import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/database_link.dart';
import '../models/photo_checkin_reward_result.dart';

class OngoingTripCheckInService {
  OngoingTripCheckInService({
    SupabaseClient? client,
  }) : client = client ?? DatabaseLink.client;

  final SupabaseClient client;

  static const String checkInBucket = 'trip-checkins';

  Future<String> uploadCheckInPhoto({
    required String tripId,
    required String itineraryItemId,
    required Uint8List bytes,
    required String originalName,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('Selected photo is empty.');
    }

    final String extension = _extension(originalName);
    final String uid = client.auth.currentUser?.id ?? 'unknown';

    final String path =
        '$uid/$tripId/$itineraryItemId/'
        '${DateTime.now().millisecondsSinceEpoch}'
        '${extension.isEmpty ? '.jpg' : '.$extension'}';

    await client.storage.from(checkInBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: false,
            contentType: _contentType(extension),
          ),
        );

    return path;
  }

  String getPhotoPublicUrl(String photoPath) {
    return client.storage
        .from(checkInBucket)
        .getPublicUrl(photoPath);
  }

  Future<PhotoCheckInRewardResult> createPhotoCheckInAndReward({
    required String tripId,
    required String itineraryItemId,
    required String placeId,
    required String photoPath,
    required String photoUrl,
    double? latitude,
    double? longitude,
  }) async {
    final Map<String, dynamic> params = <String, dynamic>{
      'p_trip_id': tripId,
      'p_itinerary_item_id': itineraryItemId,
      'p_place_id': placeId,
      'p_photo_path': photoPath,
      'p_photo_url': photoUrl,
      if (latitude != null) 'p_checkin_latitude': latitude,
      if (longitude != null) 'p_checkin_longitude': longitude,
    };

    final dynamic raw = await client.rpc(
      'create_photo_checkin_and_reward',
      params: params,
    );

    return PhotoCheckInRewardResult.fromRpc(raw);
  }

  Future<PhotoCheckInRewardResult> uploadAndCheckIn({
    required String tripId,
    required String itineraryItemId,
    required String placeId,
    required Uint8List photoBytes,
    required String originalName,
    double? latitude,
    double? longitude,
  }) async {
    final String photoPath = await uploadCheckInPhoto(
      tripId: tripId,
      itineraryItemId: itineraryItemId,
      bytes: photoBytes,
      originalName: originalName,
    );

    final String photoUrl = getPhotoPublicUrl(photoPath);

    try {
      return await createPhotoCheckInAndReward(
        tripId: tripId,
        itineraryItemId: itineraryItemId,
        placeId: placeId,
        photoPath: photoPath,
        photoUrl: photoUrl,
        latitude: latitude,
        longitude: longitude,
      );
    } catch (_) {
      // Avoid leaving an orphaned upload when the database check-in fails.
      try {
        await client.storage.from(checkInBucket).remove(<String>[
          photoPath,
        ]);
      } catch (_) {
        // Ignore cleanup failure; preserve the original database error.
      }
      rethrow;
    }
  }

  String _extension(String name) {
    final int index = name.lastIndexOf('.');
    if (index < 0 || index == name.length - 1) {
      return '';
    }
    return name.substring(index + 1).toLowerCase();
  }

  String? _contentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
