enum NearbyTransportFacilityType {
  busStop,
  ferry,
  parking,
}

class NearbyTransportFacilityModel {
  final String id;
  final String name;
  final NearbyTransportFacilityType type;

  final double latitude;
  final double longitude;

  final double distanceKm;

  final String? address;

  final List<String> routeNumbers;

  const NearbyTransportFacilityModel({
    required this.id,
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.address,
    this.routeNumbers = const [],
  });

  String get typeLabel {
    switch (type) {
      case NearbyTransportFacilityType.busStop:
        return 'Bus Stop';

      case NearbyTransportFacilityType.ferry:
        return 'Ferry';

      case NearbyTransportFacilityType.parking:
        return 'Parking';
    }
  }

  int get estimatedWalkingMinutes {
    final int minutes =
    (distanceKm / 4.8 * 60).ceil();

    return minutes < 1 ? 1 : minutes;
  }

  String get formattedDistance {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()} m';
    }

    return '${distanceKm.toStringAsFixed(1)} km';
  }

  String get routeText {
    if (routeNumbers.isEmpty) {
      return '';
    }

    return routeNumbers.join(', ');
  }
}