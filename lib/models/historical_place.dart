class HistoricalPlace {
  final String id;
  final String placeId;
  final String recognitionLabel;

  final String heritageTitle;
  final String heritageDescription;

  final int? builtYear;

  final String? culturalSignificance;

  final bool isActive;

  const HistoricalPlace({
    required this.id,
    required this.placeId,
    required this.recognitionLabel,
    required this.heritageTitle,
    required this.heritageDescription,
    this.builtYear,
    this.culturalSignificance,
    required this.isActive,
  });

  factory HistoricalPlace.fromMap(
      Map<String, dynamic> map,
      ) {
    return HistoricalPlace(
      id: map['id'].toString(),

      placeId:
      map['place_id'].toString(),

      recognitionLabel:
      map['recognition_label']?.toString() ?? '',

      heritageTitle:
      map['heritage_title']?.toString() ?? '',

      heritageDescription:
      map['heritage_description']?.toString() ?? '',

      builtYear:
      map['built_year'] == null
          ? null
          : (map['built_year'] as num).toInt(),

      culturalSignificance:
      map['cultural_significance']?.toString(),

      isActive:
      map['is_active'] as bool? ?? true,
    );
  }
}