enum NearbyTransportFacilityType {
  busStop,
  trainStation,
  ferryTerminal,
  bicycleStation,
  parking,
}

class NearbyTransportFacilityModel {
  final String id;
  final String name;
  final NearbyTransportFacilityType type;

  final double latitude;
  final double longitude;

  final double distanceKm;

  final String? detail;
  final String source;

  const NearbyTransportFacilityModel({
    required this.id,
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.detail,
    required this.source,
  });

  String get typeLabel {
    switch (type) {
      case NearbyTransportFacilityType.busStop:
        return 'Bus Stop';

      case NearbyTransportFacilityType.trainStation:
        return 'Train Station';

      case NearbyTransportFacilityType.ferryTerminal:
        return 'Ferry Terminal';

      case NearbyTransportFacilityType.bicycleStation:
        return 'Bicycle Station';

      case NearbyTransportFacilityType.parking:
        return 'Parking';
    }
  }

  String get formattedDistance {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()} m away';
    }

    return '${distanceKm.toStringAsFixed(1)} km away';
  }
}
