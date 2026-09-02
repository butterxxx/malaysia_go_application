import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/main_home_model.dart';

class MainHomeController extends ChangeNotifier {
  final MapController mapController = MapController();

  static const LatLng penangCenter =
  LatLng(
    5.4162,
    100.3360,
  );

  String _mapCategory = 'Attractions';

  String get mapCategory =>
      _mapCategory;

  final List<HomeFeatureItem> features = const [
    HomeFeatureItem(
      title: 'AI Travel Plan',
      image:
      'assets/images/cheerful_ai_travel_robot_badge.png',
      type:
      HomeFeatureType.aiTravelPlan,
    ),
    HomeFeatureItem(
      title: 'Cultural\nDiscovery',
      image:
      'assets/images/joyful_malaysian_tiger_mascot_badge.png',
      type:
      HomeFeatureType.culturalDiscovery,
    ),
    HomeFeatureItem(
      title: 'Mobility\nGuide',
      image:
      'assets/images/glossy_cartoon_city_bus_badge.png',
      type:
      HomeFeatureType.mobilityGuide,
    ),
    HomeFeatureItem(
      title: 'Rewards &\nAchievements',
      image:
      'assets/images/glossy_trophy_and_gifts_badge.png',
      type:
      HomeFeatureType.rewardsAchievements,
    ),
    HomeFeatureItem(
      title: 'Community',
      image:
      'assets/images/kawaii_tiger_community_badge.png',
      type:
      HomeFeatureType.community,
    ),
  ];

  final List<NearbyPlace> nearbyPlaces = const [
    NearbyPlace(
      name: 'KOMTAR',
      category: 'City Icon  ·  Landmark',
      distance: '1.1 km',
      rating: 4.5,
      image: 'assets/images/komtar.png',
    ),
    NearbyPlace(
      name: 'Khoo Kongsi',
      category: 'Heritage  ·  Clan House',
      distance: '0.8 km',
      rating: 4.6,
      image: 'assets/images/khookongsi1.png',
    ),
    NearbyPlace(
      name: 'Pinang Peranakan Mansion',
      category: 'History  ·  Peranakan',
      distance: '1.0 km',
      rating: 4.6,
      image:
      'assets/images/pinang_peranakan_mansion.jpg',
    ),
  ];

  void setMapCategory(
      String category,
      ) {
    if (_mapCategory == category) {
      return;
    }

    _mapCategory = category;
    notifyListeners();
  }

  void resetMap() {
    mapController.move(
      penangCenter,
      15.2,
    );
  }

  void zoomIn() {
    final camera =
        mapController.camera;

    final double nextZoom =
    (camera.zoom + 1)
        .clamp(
      11.0,
      19.0,
    )
        .toDouble();

    mapController.move(
      camera.center,
      nextZoom,
    );
  }

  void zoomOut() {
    final camera =
        mapController.camera;

    final double nextZoom =
    (camera.zoom - 1)
        .clamp(
      11.0,
      19.0,
    )
        .toDouble();

    mapController.move(
      camera.center,
      nextZoom,
    );
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }
}