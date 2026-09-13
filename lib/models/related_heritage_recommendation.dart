class RelatedHeritageRecommendation {
  final String placeId;
  final String name;
  final String city;
  final String? state;
  final String? imageUrl;

  final double latitude;
  final double longitude;
  final double distanceKm;

  final List<String> sharedThemes;

  final int themeScore;
  final int distanceScore;
  final int locationScore;
  final int totalScore;

  const RelatedHeritageRecommendation({
    required this.placeId,
    required this.name,
    required this.city,
    this.state,
    this.imageUrl,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.sharedThemes,
    required this.themeScore,
    required this.distanceScore,
    required this.locationScore,
    required this.totalScore,
  });
}