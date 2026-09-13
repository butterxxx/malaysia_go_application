class HeritagePlace {
  final String id;
  final String name;
  final String city;
  final String? state;
  final String? address;
  final String? description;

  final double latitude;
  final double longitude;

  final String? imagePath;

  final double entryFee;
  final int averageVisitMinutes;

  final double? rating;

  final bool isActive;

  final String? placeType;

  final bool isFeatured;

  final int popularityScore;

  const HeritagePlace({
    required this.id,
    required this.name,
    required this.city,
    this.state,
    this.address,
    this.description,
    required this.latitude,
    required this.longitude,
    this.imagePath,
    required this.entryFee,
    required this.averageVisitMinutes,
    this.rating,
    required this.isActive,
    this.placeType,
    required this.isFeatured,
    required this.popularityScore,
  });

  factory HeritagePlace.fromMap(
      Map<String, dynamic> map,
      ) {
    return HeritagePlace(
      id: map['id'] as String,

      name: map['name'] as String,

      city: map['city'] as String,

      state: map['state'] as String?,

      address: map['address'] as String?,

      description:
      map['description'] as String?,

      latitude:
      (map['latitude'] as num).toDouble(),

      longitude:
      (map['longitude'] as num).toDouble(),

      imagePath:
      map['image_path'] as String?,

      entryFee:
      (map['entry_fee'] as num).toDouble(),

      averageVisitMinutes:
      map['average_visit_minutes'] as int,

      rating: map['rating'] == null
          ? null
          : (map['rating'] as num).toDouble(),

      isActive:
      map['is_active'] as bool,

      placeType:
      map['place_type'] as String?,

      isFeatured:
      map['is_featured'] as bool,

      popularityScore:
      map['popularity_score'] as int,
    );
  }
}