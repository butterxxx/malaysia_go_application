class UnifiedPlace {
  final String? id;
  final String name;
  final String? externalSource;
  final String? externalPlaceId;
  final double latitude;
  final double longitude;
  final String? formattedAddress;
  final String? addressLine1;
  final String? addressLine2;
  final String? houseNumber;
  final String? street;
  final String? postcode;
  final String? city;
  final String? state;
  final String? country;
  final String? countryCode;
  final List<String> categories;
  final String? placeType;
  final String? openingHoursRaw;
  final String? website;
  final String? phone;
  final String? imagePath;
  final String? imageUrl;
  final String? imageSource;
  final String? imageAttribution;
  final String? wikidataId;
  final String? wikipediaUrl;
  final String? wikimediaCommons;
  final double? rating;
  final int? priceTier;
  final double? entryFee;
  final bool isFromDatabase;

  const UnifiedPlace({
    required this.id,
    required this.name,
    required this.externalSource,
    required this.externalPlaceId,
    required this.latitude,
    required this.longitude,
    required this.formattedAddress,
    required this.addressLine1,
    required this.addressLine2,
    required this.houseNumber,
    required this.street,
    required this.postcode,
    required this.city,
    required this.state,
    required this.country,
    required this.countryCode,
    required this.categories,
    required this.placeType,
    required this.openingHoursRaw,
    required this.website,
    required this.phone,
    required this.imagePath,
    required this.imageUrl,
    required this.imageSource,
    required this.imageAttribution,
    required this.wikidataId,
    required this.wikipediaUrl,
    required this.wikimediaCommons,
    required this.rating,
    required this.priceTier,
    required this.entryFee,
    required this.isFromDatabase,
  });

  String? get displayImage {
    final local = imagePath?.trim();
    if (local != null && local.isNotEmpty) return local;
    final remote = imageUrl?.trim();
    if (remote != null && remote.isNotEmpty) return remote;
    return null;
  }

  factory UnifiedPlace.fromDb(Map<String, dynamic> row) {
    return UnifiedPlace(
      id: row['id']?.toString(),
      name: row['name']?.toString() ?? 'Unknown place',
      externalSource: row['external_source']?.toString(),
      externalPlaceId: row['external_place_id']?.toString(),
      latitude: _d(row['latitude']),
      longitude: _d(row['longitude']),
      formattedAddress: row['address']?.toString(),
      addressLine1: row['address_line1']?.toString(),
      addressLine2: row['address_line2']?.toString(),
      houseNumber: row['house_number']?.toString(),
      street: row['street']?.toString(),
      postcode: row['postcode']?.toString(),
      city: row['city']?.toString(),
      state: row['state']?.toString(),
      country: row['country']?.toString(),
      countryCode: row['country_code']?.toString(),
      categories: _strings(row['external_categories'] ?? row['categories']),
      placeType: row['place_type']?.toString(),
      openingHoursRaw: row['opening_hours_raw']?.toString(),
      website: row['website']?.toString(),
      phone: row['phone']?.toString(),
      imagePath: row['image_path']?.toString(),
      imageUrl: row['image_url']?.toString(),
      imageSource: row['image_source']?.toString(),
      imageAttribution: row['image_attribution']?.toString(),
      wikidataId: row['wikidata_id']?.toString(),
      wikipediaUrl: row['wikipedia_url']?.toString(),
      wikimediaCommons: row['wikimedia_commons']?.toString(),
      rating: _nd(row['rating']),
      priceTier: _ni(row['price_tier']),
      entryFee: _nd(row['entry_fee']),
      isFromDatabase: true,
    );
  }

  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  static double? _nd(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
  static int? _ni(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
  static List<String> _strings(dynamic v) => v is List ? v.map((e) => '$e').toList() : const [];
}
