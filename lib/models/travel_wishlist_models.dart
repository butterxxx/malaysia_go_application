class TravelWishlist {
  const TravelWishlist({
    required this.id,
    required this.userId,
    required this.title,
    required this.destinationCity,
    required this.destinationState,
    required this.description,
    required this.isPublic,
    required this.publicSlug,
    required this.estimatedTotalCost,
    required this.totalDistanceKm,
    required this.totalTravelMinutes,
    required this.durationDays,
    required this.createdAt,
    required this.creatorName,
    required this.creatorAvatarUrl,
    required this.coverImageUrl,
    required this.placeCount,
    required this.totalVisitMinutes,
    required this.saveCount,
    required this.isSavedByMe,
    required this.isMine,
    this.copiedFromTripId,
  });

  final String id;
  final String userId;
  final String title;
  final String destinationCity;
  final String destinationState;
  final String description;
  final bool isPublic;
  final String publicSlug;
  final double estimatedTotalCost;
  final double totalDistanceKm;
  final int totalTravelMinutes;
  final int durationDays;
  final DateTime? createdAt;
  final String creatorName;
  final String creatorAvatarUrl;
  final String coverImageUrl;
  final int placeCount;
  final int totalVisitMinutes;
  final int saveCount;
  final bool isSavedByMe;
  final bool isMine;
  final String? copiedFromTripId;

  String get locationLabel {
    final parts = <String>[
      if (destinationCity.trim().isNotEmpty) destinationCity.trim(),
      if (destinationState.trim().isNotEmpty &&
          destinationState.trim() != destinationCity.trim())
        destinationState.trim(),
    ];
    return parts.isEmpty ? 'Malaysia' : parts.join(', ');
  }

  String get shareCode => publicSlug;

  String get visitTimeLabel {
    if (totalVisitMinutes <= 0) return 'No time estimate';
    final h = totalVisitMinutes ~/ 60;
    final m = totalVisitMinutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  TravelWishlist copyWith({
    bool? isPublic,
    bool? isSavedByMe,
    int? saveCount,
  }) {
    return TravelWishlist(
      id: id,
      userId: userId,
      title: title,
      destinationCity: destinationCity,
      destinationState: destinationState,
      description: description,
      isPublic: isPublic ?? this.isPublic,
      publicSlug: publicSlug,
      estimatedTotalCost: estimatedTotalCost,
      totalDistanceKm: totalDistanceKm,
      totalTravelMinutes: totalTravelMinutes,
      durationDays: durationDays,
      createdAt: createdAt,
      creatorName: creatorName,
      creatorAvatarUrl: creatorAvatarUrl,
      coverImageUrl: coverImageUrl,
      placeCount: placeCount,
      totalVisitMinutes: totalVisitMinutes,
      saveCount: saveCount ?? this.saveCount,
      isSavedByMe: isSavedByMe ?? this.isSavedByMe,
      isMine: isMine,
      copiedFromTripId: copiedFromTripId,
    );
  }
}

class WishlistDay {
  const WishlistDay({
    required this.id,
    required this.dayNumber,
    required this.title,
    required this.items,
  });

  final String id;
  final int dayNumber;
  final String title;
  final List<WishlistPlaceItem> items;
}

class WishlistPlaceItem {
  const WishlistPlaceItem({
    required this.itemId,
    required this.placeId,
    required this.sequenceNo,
    required this.name,
    required this.city,
    required this.state,
    required this.address,
    required this.imageUrl,
    required this.rating,
    required this.entryFee,
    required this.visitMinutes,
    required this.notes,
  });

  final String itemId;
  final String placeId;
  final int sequenceNo;
  final String name;
  final String city;
  final String state;
  final String address;
  final String imageUrl;
  final double? rating;
  final double entryFee;
  final int visitMinutes;
  final String notes;
}

class WishlistDetailData {
  const WishlistDetailData({
    required this.wishlist,
    required this.days,
  });

  final TravelWishlist wishlist;
  final List<WishlistDay> days;

  List<WishlistPlaceItem> get allItems =>
      days.expand((day) => day.items).toList(growable: false);
}

class WishlistPlaceSearchResult {
  const WishlistPlaceSearchResult({
    required this.id,
    required this.name,
    required this.city,
    required this.state,
    required this.address,
    required this.imageUrl,
    required this.rating,
    required this.entryFee,
    required this.averageVisitMinutes,
    required this.placeType,
  });

  final String id;
  final String name;
  final String city;
  final String state;
  final String address;
  final String imageUrl;
  final double? rating;
  final double entryFee;
  final int averageVisitMinutes;
  final String placeType;

  factory WishlistPlaceSearchResult.fromMap(Map<String, dynamic> map) {
    return WishlistPlaceSearchResult(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Place',
      city: map['city']?.toString() ?? '',
      state: map['state']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      imageUrl: map['image_url']?.toString() ?? '',
      rating: (map['rating'] as num?)?.toDouble(),
      entryFee: (map['entry_fee'] as num?)?.toDouble() ?? 0,
      averageVisitMinutes:
      (map['average_visit_minutes'] as num?)?.toInt() ?? 60,
      placeType: map['place_type']?.toString() ?? 'attraction',
    );
  }
}