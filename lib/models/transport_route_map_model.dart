enum TransportRouteMapSectionType {
  walking,
  cycling,
  bus,
  ferry,
}

enum TransportRouteMapMarkerType {
  origin,
  destination,
  busStop,
  linkBikeStation,
  ferryTerminal,
}

class TransportRouteMapPoint {
  final double latitude;
  final double longitude;

  const TransportRouteMapPoint({
    required this.latitude,
    required this.longitude,
  });
}

class TransportRouteMapSection {
  final TransportRouteMapSectionType type;

  final String title;
  final String? subtitle;
  final String? serviceNumber;

  final int sourceSegmentIndex;

  final List<TransportRouteMapPoint> points;

  const TransportRouteMapSection({
    required this.type,
    required this.title,
    this.subtitle,
    this.serviceNumber,
    required this.sourceSegmentIndex,
    required this.points,
  });
}

class TransportRouteMapMarker {
  final TransportRouteMapMarkerType type;

  final String title;

  final TransportRouteMapPoint point;

  const TransportRouteMapMarker({
    required this.type,
    required this.title,
    required this.point,
  });
}

class TransportRouteMapData {
  final List<TransportRouteMapSection> sections;
  final List<TransportRouteMapMarker> markers;

  const TransportRouteMapData({
    required this.sections,
    required this.markers,
  });

  List<TransportRouteMapPoint> get allPoints {
    final List<TransportRouteMapPoint> result = [];

    for (final TransportRouteMapSection section
    in sections) {
      result.addAll(
        section.points,
      );
    }

    for (final TransportRouteMapMarker marker
    in markers) {
      result.add(
        marker.point,
      );
    }

    return result;
  }
}