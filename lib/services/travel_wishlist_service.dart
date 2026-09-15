import 'package:flutter/foundation.dart';

import '../database/database_link.dart';
import '../models/travel_wishlist_models.dart';

class TravelWishlistService {
  TravelWishlistService._();

  static final client = DatabaseLink.client;

  static String? get currentUserId =>
      client.auth.currentUser?.id;

  // ============================================================
  // LISTS
  // ============================================================

  static Future<List<TravelWishlist>> loadMyWishlists() async {
    final userId = currentUserId;
    if (userId == null) return [];

    final raw = await client
        .from('trips')
        .select(
      'id, user_id, trip_name, destination_city, destination_state, '
          'description, is_public, public_slug, estimated_total_cost, '
          'total_distance_km, total_travel_minutes, duration_days, '
          'created_at, copied_from_trip_id, cover_place_id',
    )
        .eq('user_id', userId)
        .eq('is_deleted', false)
        .order('created_at', ascending: false);

    return _hydrateWishlists(
      List<Map<String, dynamic>>.from(raw),
    );
  }

  static Future<List<TravelWishlist>> loadExploreWishlists({
    String query = '',
  }) async {
    final userId = currentUserId;
    if (userId == null) return [];

    final raw = await client
        .from('trips')
        .select(
      'id, user_id, trip_name, destination_city, destination_state, '
          'description, is_public, public_slug, estimated_total_cost, '
          'total_distance_km, total_travel_minutes, duration_days, '
          'created_at, copied_from_trip_id, cover_place_id',
    )
        .eq('is_deleted', false)
        .neq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);

    var rows = List<Map<String, dynamic>>.from(raw);
    final normalized = query.trim().toLowerCase();

    if (normalized.isNotEmpty) {
      rows = rows.where((row) {
        final searchable = <String>[
          row['trip_name']?.toString() ?? '',
          row['destination_city']?.toString() ?? '',
          row['destination_state']?.toString() ?? '',
          row['description']?.toString() ?? '',
          row['public_slug']?.toString() ?? '',
        ].join(' ').toLowerCase();

        return searchable.contains(normalized);
      }).toList();
    }

    return _hydrateWishlists(rows);
  }

  static Future<List<TravelWishlist>> loadSavedWishlists() async {
    final userId = currentUserId;
    if (userId == null) return [];

    final savesRaw = await client
        .from('travel_wishlist_saves')
        .select('trip_id, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final ids = List<Map<String, dynamic>>.from(savesRaw)
        .map((row) => row['trip_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    if (ids.isEmpty) return [];

    final raw = await client
        .from('trips')
        .select(
      'id, user_id, trip_name, destination_city, destination_state, '
          'description, is_public, public_slug, estimated_total_cost, '
          'total_distance_km, total_travel_minutes, duration_days, '
          'created_at, copied_from_trip_id, cover_place_id',
    )
        .inFilter('id', ids)
        .eq('is_deleted', false);

    final hydrated = await _hydrateWishlists(
      List<Map<String, dynamic>>.from(raw),
    );

    hydrated.sort(
          (a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)),
    );

    return hydrated;
  }

  // ============================================================
  // DETAIL
  // ============================================================

  static Future<WishlistDetailData> loadDetail(
      String tripId,
      ) async {
    final trip = await client
        .from('trips')
        .select(
      'id, user_id, trip_name, destination_city, destination_state, '
          'description, is_public, public_slug, estimated_total_cost, '
          'total_distance_km, total_travel_minutes, duration_days, '
          'created_at, copied_from_trip_id, cover_place_id',
    )
        .eq('id', tripId)
        .eq('is_deleted', false)
        .maybeSingle();

    if (trip == null) {
      throw Exception(
        'This travel plan is no longer available or you do not have permission to view it.',
      );
    }

    final wishlist = (await _hydrateWishlists([
      Map<String, dynamic>.from(trip),
    ])).first;

    final daysRaw = await client
        .from('itinerary_days')
        .select('id, day_number, title')
        .eq('trip_id', tripId)
        .order('day_number', ascending: true);

    final dayRows = List<Map<String, dynamic>>.from(daysRaw);

    if (dayRows.isEmpty) {
      return WishlistDetailData(
        wishlist: wishlist,
        days: const [],
      );
    }

    final dayIds = dayRows
        .map((row) => row['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    final itemsRaw = await client
        .from('itinerary_items')
        .select(
      'id, itinerary_day_id, place_id, sequence_no, '
          'visit_duration_minutes, estimated_visit_cost, notes',
    )
        .inFilter('itinerary_day_id', dayIds)
        .order('sequence_no', ascending: true);

    final itemRows = List<Map<String, dynamic>>.from(itemsRaw);
    final placeIds = itemRows
        .map((row) => row['place_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> placesById = {};

    if (placeIds.isNotEmpty) {
      final placesRaw = await client
          .from('places')
          .select(
        'id, name, city, state, address, image_url, rating, '
            'entry_fee, average_visit_minutes',
      )
          .inFilter('id', placeIds);

      for (final row in List<Map<String, dynamic>>.from(placesRaw)) {
        final id = row['id']?.toString() ?? '';
        if (id.isNotEmpty) placesById[id] = row;
      }
    }

    final days = <WishlistDay>[];

    for (final day in dayRows) {
      final dayId = day['id']?.toString() ?? '';
      final dayItems = <WishlistPlaceItem>[];

      for (final item in itemRows.where(
            (row) => row['itinerary_day_id']?.toString() == dayId,
      )) {
        final placeId = item['place_id']?.toString() ?? '';
        final place = placesById[placeId] ?? const <String, dynamic>{};

        dayItems.add(
          WishlistPlaceItem(
            itemId: item['id']?.toString() ?? '',
            placeId: placeId,
            sequenceNo:
            (item['sequence_no'] as num?)?.toInt() ?? 0,
            name: place['name']?.toString() ?? 'Place',
            city: place['city']?.toString() ?? '',
            state: place['state']?.toString() ?? '',
            address: place['address']?.toString() ?? '',
            imageUrl: place['image_url']?.toString() ?? '',
            rating: (place['rating'] as num?)?.toDouble(),
            entryFee: () {
              final double? itemCost =
              (item['estimated_visit_cost'] as num?)?.toDouble();

              final double placeFee =
                  (place['entry_fee'] as num?)?.toDouble() ?? 0;

              // Existing itinerary rows may store 0 even when the
              // place table has a real entry fee. Prefer a positive
              // itinerary cost; otherwise fall back to places.entry_fee.
              if (itemCost != null && itemCost > 0) {
                return itemCost;
              }

              return placeFee;
            }(),
            visitMinutes:
            (item['visit_duration_minutes'] as num?)?.toInt() ??
                (place['average_visit_minutes'] as num?)?.toInt() ??
                60,
            notes: item['notes']?.toString() ?? '',
          ),
        );
      }

      days.add(
        WishlistDay(
          id: dayId,
          dayNumber: (day['day_number'] as num?)?.toInt() ?? 1,
          title: day['title']?.toString() ?? 'Day',
          items: dayItems,
        ),
      );
    }

    return WishlistDetailData(
      wishlist: wishlist,
      days: days,
    );
  }

  // ============================================================
  // CREATE / EDIT / DELETE
  // ============================================================

  static Future<String> createWishlist({
    required String title,
    required String description,
    required String destinationCity,
    required String destinationState,
    required bool isPublic,
  }) async {
    final result = await client.rpc(
      'create_travel_wishlist',
      params: {
        'p_title': title,
        'p_description': description,
        'p_destination_city': destinationCity,
        'p_destination_state': destinationState,
        'p_is_public': isPublic,
      },
    );

    return result.toString();
  }

  static Future<void> updateWishlist({
    required String tripId,
    required String title,
    required String description,
    required String destinationCity,
    required String destinationState,
    required bool isPublic,
  }) async {
    await client.rpc(
      'update_travel_wishlist',
      params: {
        'p_trip_id': tripId,
        'p_title': title,
        'p_description': description,
        'p_destination_city': destinationCity,
        'p_destination_state': destinationState,
        'p_is_public': isPublic,
      },
    );
  }

  static Future<void> deleteWishlist(
      String tripId,
      ) async {
    await client.rpc(
      'delete_travel_wishlist',
      params: {
        'p_trip_id': tripId,
      },
    );
  }

  static Future<String> setPublic(
      String tripId,
      bool isPublic,
      ) async {
    final result = await client.rpc(
      'set_travel_wishlist_public',
      params: {
        'p_trip_id': tripId,
        'p_is_public': isPublic,
      },
    );

    return result?.toString() ?? '';
  }

  // ============================================================
  // SAVE / COPY
  // ============================================================

  static Future<bool> toggleSave(
      String tripId,
      ) async {
    final result = await client.rpc(
      'toggle_travel_wishlist_save',
      params: {
        'p_trip_id': tripId,
      },
    );

    return result == true;
  }

  static Future<String> copyWishlist(
      String tripId,
      ) async {
    final result = await client.rpc(
      'copy_travel_wishlist',
      params: {
        'p_source_trip_id': tripId,
      },
    );

    return result.toString();
  }

  // ============================================================
  // PLACE ACTIONS
  // ============================================================

  static Future<void> addPlace({
    required String tripId,
    required String placeId,
    int dayNumber = 1,
  }) async {
    await client.rpc(
      'add_place_to_travel_wishlist',
      params: {
        'p_trip_id': tripId,
        'p_place_id': placeId,
        'p_day_number': dayNumber,
      },
    );
  }

  static Future<void> removePlace({
    required String tripId,
    required String itemId,
  }) async {
    await client.rpc(
      'remove_place_from_travel_wishlist',
      params: {
        'p_trip_id': tripId,
        'p_item_id': itemId,
      },
    );
  }

  static Future<List<WishlistPlaceSearchResult>> searchPlaces(
      String query,
      ) async {
    final raw = await client
        .from('places')
        .select(
      'id, name, city, state, address, image_url, rating, '
          'entry_fee, average_visit_minutes, place_type',
    )
        .eq('is_active', true)
        .order('planner_priority', ascending: false)
        .limit(80);

    var rows = List<Map<String, dynamic>>.from(raw);
    final normalized = query.trim().toLowerCase();

    if (normalized.isNotEmpty) {
      rows = rows.where((row) {
        final searchable = <String>[
          row['name']?.toString() ?? '',
          row['city']?.toString() ?? '',
          row['state']?.toString() ?? '',
          row['address']?.toString() ?? '',
          row['place_type']?.toString() ?? '',
        ].join(' ').toLowerCase();

        return searchable.contains(normalized);
      }).toList();
    }

    return rows
        .map(WishlistPlaceSearchResult.fromMap)
        .toList(growable: false);
  }

  // ============================================================
  // HYDRATE CARD DATA
  // ============================================================

  static Future<List<TravelWishlist>> _hydrateWishlists(
      List<Map<String, dynamic>> rows,
      ) async {
    if (rows.isEmpty) return [];

    final myId = currentUserId ?? '';
    final tripIds = rows
        .map((row) => row['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    final ownerIds = rows
        .map((row) => row['user_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final coverIds = rows
        .map((row) => row['cover_place_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> profiles = {};
    if (ownerIds.isNotEmpty) {
      try {
        final profileRaw = await client
            .from('profiles')
            .select('id, full_name, avatar_url')
            .inFilter('id', ownerIds);

        for (final row in List<Map<String, dynamic>>.from(profileRaw)) {
          final id = row['id']?.toString() ?? '';
          if (id.isNotEmpty) profiles[id] = row;
        }
      } catch (e) {
        debugPrint('Wishlist profile hydrate error: $e');
      }
    }

    final Map<String, String> coverImages = {};
    if (coverIds.isNotEmpty) {
      final coverRaw = await client
          .from('places')
          .select('id, image_url')
          .inFilter('id', coverIds);

      for (final row in List<Map<String, dynamic>>.from(coverRaw)) {
        coverImages[row['id']?.toString() ?? ''] =
            row['image_url']?.toString() ?? '';
      }
    }

    final daysRaw = await client
        .from('itinerary_days')
        .select('id, trip_id')
        .inFilter('trip_id', tripIds);

    final dayRows = List<Map<String, dynamic>>.from(daysRaw);
    final dayIds = dayRows
        .map((row) => row['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    final Map<String, String> tripByDay = {
      for (final row in dayRows)
        row['id']?.toString() ?? '':
        row['trip_id']?.toString() ?? '',
    };

    final Map<String, int> placeCount = {};
    final Map<String, int> visitMinutes = {};
    final Map<String, String> firstPlaceId = {};

    if (dayIds.isNotEmpty) {
      final itemsRaw = await client
          .from('itinerary_items')
          .select(
        'id, itinerary_day_id, place_id, visit_duration_minutes, sequence_no',
      )
          .inFilter('itinerary_day_id', dayIds)
          .order('sequence_no', ascending: true);

      for (final item in List<Map<String, dynamic>>.from(itemsRaw)) {
        final dayId = item['itinerary_day_id']?.toString() ?? '';
        final tripId = tripByDay[dayId] ?? '';
        if (tripId.isEmpty) continue;

        placeCount[tripId] = (placeCount[tripId] ?? 0) + 1;
        visitMinutes[tripId] =
            (visitMinutes[tripId] ?? 0) +
                ((item['visit_duration_minutes'] as num?)?.toInt() ?? 0);

        final placeId = item['place_id']?.toString() ?? '';
        if (placeId.isNotEmpty) {
          firstPlaceId.putIfAbsent(tripId, () => placeId);
        }
      }
    }

    final missingCoverPlaceIds = firstPlaceId.values
        .where((id) => id.isNotEmpty && !coverImages.containsKey(id))
        .toSet()
        .toList();

    if (missingCoverPlaceIds.isNotEmpty) {
      final coverRaw = await client
          .from('places')
          .select('id, image_url')
          .inFilter('id', missingCoverPlaceIds);

      for (final row in List<Map<String, dynamic>>.from(coverRaw)) {
        coverImages[row['id']?.toString() ?? ''] =
            row['image_url']?.toString() ?? '';
      }
    }

    final Map<String, int> saveCount = {};
    final Set<String> savedByMe = {};

    final saveRaw = await client
        .from('travel_wishlist_saves')
        .select('trip_id, user_id')
        .inFilter('trip_id', tripIds);

    for (final row in List<Map<String, dynamic>>.from(saveRaw)) {
      final tripId = row['trip_id']?.toString() ?? '';
      if (tripId.isEmpty) continue;
      saveCount[tripId] = (saveCount[tripId] ?? 0) + 1;
      if (row['user_id']?.toString() == myId) {
        savedByMe.add(tripId);
      }
    }

    return rows.map((row) {
      final id = row['id']?.toString() ?? '';
      final ownerId = row['user_id']?.toString() ?? '';
      final profile = profiles[ownerId] ?? const <String, dynamic>{};
      final explicitCoverId =
          row['cover_place_id']?.toString() ?? '';
      final fallbackCoverId = firstPlaceId[id] ?? '';
      final coverId =
      explicitCoverId.isNotEmpty ? explicitCoverId : fallbackCoverId;

      return TravelWishlist(
        id: id,
        userId: ownerId,
        title: row['trip_name']?.toString() ?? 'Travel Wishlist',
        destinationCity:
        row['destination_city']?.toString() ?? '',
        destinationState:
        row['destination_state']?.toString() ?? '',
        description: row['description']?.toString() ?? '',
        isPublic: row['is_public'] == true,
        publicSlug: row['public_slug']?.toString() ?? '',
        estimatedTotalCost:
        (row['estimated_total_cost'] as num?)?.toDouble() ?? 0,
        totalDistanceKm:
        (row['total_distance_km'] as num?)?.toDouble() ?? 0,
        totalTravelMinutes:
        (row['total_travel_minutes'] as num?)?.toInt() ?? 0,
        durationDays:
        (row['duration_days'] as num?)?.toInt() ?? 1,
        createdAt: DateTime.tryParse(
          row['created_at']?.toString() ?? '',
        ),
        creatorName:
        profile['full_name']?.toString().trim().isNotEmpty == true
            ? profile['full_name'].toString().trim()
            : (ownerId == myId ? 'You' : 'Malaysia GO Traveler'),
        creatorAvatarUrl:
        profile['avatar_url']?.toString() ?? '',
        coverImageUrl: coverImages[coverId] ?? '',
        placeCount: placeCount[id] ?? 0,
        totalVisitMinutes: visitMinutes[id] ?? 0,
        saveCount: saveCount[id] ?? 0,
        isSavedByMe: savedByMe.contains(id),
        isMine: ownerId == myId,
        copiedFromTripId:
        row['copied_from_trip_id']?.toString(),
      );
    }).toList(growable: false);
  }
}