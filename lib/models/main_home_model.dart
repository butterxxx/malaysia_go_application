enum HomeFeatureType {
  aiTravelPlan,
  culturalDiscovery,
  mobilityGuide,
  rewardsAchievements,
  community,
}

class HomeFeatureItem {
  final String title;
  final String image;
  final HomeFeatureType type;

  const HomeFeatureItem({
    required this.title,
    required this.image,
    required this.type,
  });
}

class NearbyPlace {
  final String name;
  final String category;
  final String distance;
  final double rating;
  final String image;

  const NearbyPlace({
    required this.name,
    required this.category,
    required this.distance,
    required this.rating,
    required this.image,
  });
}