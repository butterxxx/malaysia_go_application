import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/nearby_transport_facility_model.dart';
import '../services/nearby_transport_facility_service.dart';

enum NearbyFacilityFilter {
  all,
  busStop,
  ferry,
  parking,
}

class NearbyTransportFacilityController
    extends ChangeNotifier {
  final NearbyTransportFacilityService
  service;

  NearbyTransportFacilityController({
    NearbyTransportFacilityService?
    service,
  }) : service =
      service ??
          NearbyTransportFacilityService();

  bool isLoading = false;

  String? errorMessage;

  double? currentLatitude;
  double? currentLongitude;

  NearbyFacilityFilter selectedFilter =
      NearbyFacilityFilter.all;

  String? selectedFacilityId;

  List<NearbyTransportFacilityModel>
  facilities = [];

  List<NearbyTransportFacilityModel>
  get filteredFacilities {
    switch (selectedFilter) {
      case NearbyFacilityFilter.all:
        return facilities;

      case NearbyFacilityFilter.busStop:
        return facilities
            .where(
              (item) =>
          item.type ==
              NearbyTransportFacilityType
                  .busStop,
        )
            .toList();

      case NearbyFacilityFilter.ferry:
        return facilities
            .where(
              (item) =>
          item.type ==
              NearbyTransportFacilityType
                  .ferry,
        )
            .toList();

      case NearbyFacilityFilter.parking:
        return facilities
            .where(
              (item) =>
          item.type ==
              NearbyTransportFacilityType
                  .parking,
        )
            .toList();
    }
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;

    notifyListeners();

    try {
      final bool serviceEnabled =
      await Geolocator
          .isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception(
          'Please enable location services.',
        );
      }

      LocationPermission permission =
      await Geolocator
          .checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator
            .requestPermission();
      }

      if (permission ==
          LocationPermission.denied) {
        throw Exception(
          'Location permission is required.',
        );
      }

      if (permission ==
          LocationPermission
              .deniedForever) {
        throw Exception(
          'Location permission is permanently denied. '
              'Please enable it in Settings.',
        );
      }

      final Position position =
      await Geolocator
          .getCurrentPosition(
        desiredAccuracy:
        LocationAccuracy.high,
      );

      currentLatitude =
          position.latitude;

      currentLongitude =
          position.longitude;

      facilities =
      await service
          .getNearbyFacilities(
        latitude:
        position.latitude,
        longitude:
        position.longitude,
      );

      facilities.sort(
            (a, b) =>
            a.distanceKm.compareTo(
              b.distanceKm,
            ),
      );
    } catch (error) {
      errorMessage =
          error
              .toString()
              .replaceFirst(
            'Exception: ',
            '',
          );
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void setFilter(
      NearbyFacilityFilter filter,
      ) {
    selectedFilter = filter;
    selectedFacilityId = null;

    notifyListeners();
  }

  void selectFacility(
      String? facilityId,
      ) {
    selectedFacilityId = facilityId;

    notifyListeners();
  }

  String filterLabel(
      NearbyFacilityFilter filter,
      ) {
    switch (filter) {
      case NearbyFacilityFilter.all:
        return 'All';

      case NearbyFacilityFilter.busStop:
        return 'Bus Stop';

      case NearbyFacilityFilter.ferry:
        return 'Ferry';

      case NearbyFacilityFilter.parking:
        return 'Parking';
    }
  }
}