import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/nearby_transport_facility_controller.dart';
import '../models/nearby_transport_facility_model.dart';
import '../widgets/nearby_transport_facility_widget.dart';

class NearbyTransportFacilityPage extends StatefulWidget {
  const NearbyTransportFacilityPage({
    super.key,
  });

  @override
  State<NearbyTransportFacilityPage> createState() =>
      _NearbyTransportFacilityPageState();
}

class _NearbyTransportFacilityPageState
    extends State<NearbyTransportFacilityPage> {
  static const Color _blue = Color(0xFF1649B5);

  static const LatLng _defaultPenangLocation = LatLng(
    5.4141,
    100.3288,
  );

  final NearbyTransportFacilityController _controller =
  NearbyTransportFacilityController();

  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();

    _controller.addListener(
      _controllerChanged,
    );

    _load();
  }

  Future<void> _load() async {
    await _controller.load();

    if (!mounted) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback(
          (_) {
        if (!mounted) {
          return;
        }

        final double? latitude =
            _controller.currentLatitude;

        final double? longitude =
            _controller.currentLongitude;

        if (latitude == null ||
            longitude == null) {
          return;
        }

        try {
          _mapController.move(
            LatLng(
              latitude,
              longitude,
            ),
            15.5,
          );
        } catch (_) {}
      },
    );
  }

  void _controllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller.removeListener(
      _controllerChanged,
    );

    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 19,
            color: Color(0xFF1A2B54),
          ),
        ),
        centerTitle: true,
        title: const Text(
          'Nearby Transportation',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF163B88),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_controller.isLoading &&
        _controller.currentLatitude == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_controller.errorMessage != null &&
        _controller.currentLatitude == null) {
      return _buildError();
    }

    return Column(
      children: [
        _buildMap(),
        _buildFilters(),
        Expanded(
          child: _buildFacilityList(),
        ),
      ],
    );
  }

  Widget _buildMap() {
    final double latitude =
        _controller.currentLatitude ??
            _defaultPenangLocation.latitude;

    final double longitude =
        _controller.currentLongitude ??
            _defaultPenangLocation.longitude;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        14,
        10,
        14,
        7,
      ),
      height: 255,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          20,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              0.06,
            ),
            blurRadius: 12,
            offset: const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          20,
        ),
        child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: LatLng(
              latitude,
              longitude,
            ),
            initialZoom: 15.5,
          ),
          children: [
            TileLayer(
              urlTemplate:
              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName:
              'my.edu.tarumt.malaysia_go_application',
            ),
            MarkerLayer(
              markers: _buildMarkers(),
            ),
            RichAttributionWidget(
              attributions: const [
                TextSourceAttribution(
                  'OpenStreetMap contributors',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Marker> _buildMarkers() {
    final List<Marker> markers = [];

    final double? currentLatitude =
        _controller.currentLatitude;

    final double? currentLongitude =
        _controller.currentLongitude;

    if (currentLatitude != null &&
        currentLongitude != null) {
      markers.add(
        Marker(
          width: 48,
          height: 48,
          point: LatLng(
            currentLatitude,
            currentLongitude,
          ),
          child: const _CurrentLocationMarker(),
        ),
      );
    }

    for (final facility
    in _controller.filteredFacilities) {
      markers.add(
        Marker(
          width: 42,
          height: 42,
          point: LatLng(
            facility.latitude,
            facility.longitude,
          ),
          child: GestureDetector(
            onTap: () {
              _selectFacility(
                facility,
              );
            },
            child: _FacilityMapMarker(
              facility: facility,
              selected:
              _controller.selectedFacilityId ==
                  facility.id,
            ),
          ),
        ),
      );
    }

    return markers;
  }

  Widget _buildFilters() {
    return Container(
      height: 58,
      color: const Color(0xFFF8FAFE),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 9,
        ),
        scrollDirection: Axis.horizontal,
        itemCount:
        NearbyFacilityFilter.values.length,
        separatorBuilder: (_, __) =>
        const SizedBox(
          width: 8,
        ),
        itemBuilder: (context, index) {
          final NearbyFacilityFilter filter =
          NearbyFacilityFilter.values[index];

          final bool selected =
              _controller.selectedFilter ==
                  filter;

          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: Text(
              _controller.filterLabel(
                filter,
              ),
            ),
            onSelected: (_) {
              _controller.setFilter(
                filter,
              );
            },
            backgroundColor: Colors.white,
            selectedColor: _blue,
            side: BorderSide(
              color: selected
                  ? _blue
                  : const Color(
                0xFFDDE5F5,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                18,
              ),
            ),
            labelStyle: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: selected
                  ? Colors.white
                  : const Color(
                0xFF35518C,
              ),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFacilityList() {
    final List<NearbyTransportFacilityModel>
    facilities =
        _controller.filteredFacilities;

    if (facilities.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(
              height: 100,
            ),
            Icon(
              Icons.location_off_outlined,
              size: 44,
              color: Color(0xFF9AA8C5),
            ),
            SizedBox(
              height: 12,
            ),
            Center(
              child: Text(
                'No nearby facilities found.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF73809A),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(
          bottom: 20,
        ),
        physics:
        const AlwaysScrollableScrollPhysics(),
        itemCount: facilities.length,
        itemBuilder: (context, index) {
          final NearbyTransportFacilityModel
          facility =
          facilities[index];

          return NearbyTransportFacilityCard(
            facility: facility,
            selected:
            _controller.selectedFacilityId ==
                facility.id,
            onTap: () {
              _selectFacility(
                facility,
              );
            },
            onNavigate: () {
              _openGoogleMaps(
                facility,
              );
            },
          );
        },
      ),
    );
  }

  void _selectFacility(
      NearbyTransportFacilityModel facility,
      ) {
    _controller.selectFacility(
      facility.id,
    );

    try {
      _mapController.move(
        LatLng(
          facility.latitude,
          facility.longitude,
        ),
        16.5,
      );
    } catch (_) {}
  }

  Future<void> _openGoogleMaps(
      NearbyTransportFacilityModel facility,
      ) async {
    final double? originLatitude =
        _controller.currentLatitude;

    final double? originLongitude =
        _controller.currentLongitude;

    if (originLatitude == null ||
        originLongitude == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Current location is unavailable.',
          ),
        ),
      );

      return;
    }

    final Uri googleMapsUri = Uri.parse(
      'https://www.google.com/maps/dir/'
          '?api=1'
          '&origin=$originLatitude,$originLongitude'
          '&destination=${facility.latitude},${facility.longitude}'
          '&travelmode=walking',
    );

    try {
      final bool opened =
      await launchUrl(
        googleMapsUri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) {
        throw Exception(
          'Google Maps could not be opened.',
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open Google Maps.',
          ),
        ),
      );
    }
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(
          30,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_off_outlined,
              size: 48,
              color: Color(0xFF8290AC),
            ),
            const SizedBox(
              height: 14,
            ),
            Text(
              _controller.errorMessage ??
                  'Unable to load nearby facilities.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF63708A),
              ),
            ),
            const SizedBox(
              height: 18,
            ),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Try Again',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrentLocationMarker
    extends StatelessWidget {
  const _CurrentLocationMarker();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Center(
      child: Container(
        width: 31,
        height: 31,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(
            0xFF1669F7,
          ),
          border: Border.all(
            color: Colors.white,
            width: 4,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(
                0xFF1669F7,
              ).withOpacity(
                0.30,
              ),
              blurRadius: 10,
              spreadRadius: 5,
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityMapMarker
    extends StatelessWidget {
  final NearbyTransportFacilityModel
  facility;

  final bool selected;

  const _FacilityMapMarker({
    required this.facility,
    required this.selected,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    final IconData icon;
    final Color color;

    switch (facility.type) {
      case NearbyTransportFacilityType
          .busStop:
        icon =
            Icons.directions_bus_rounded;
        color =
        const Color(0xFF19AA77);
        break;

      case NearbyTransportFacilityType
          .ferry:
        icon =
            Icons.directions_boat_rounded;
        color =
        const Color(0xFF1685DC);
        break;

      case NearbyTransportFacilityType
          .parking:
        icon =
            Icons.local_parking_rounded;
        color =
        const Color(0xFF1675E5);
        break;
    }

    return Center(
      child: AnimatedContainer(
        duration: const Duration(
          milliseconds: 150,
        ),
        width: selected ? 40 : 34,
        height: selected ? 40 : 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(
                0.18,
              ),
              blurRadius: 7,
              offset: const Offset(
                0,
                3,
              ),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: selected ? 21 : 18,
          color: Colors.white,
        ),
      ),
    );
  }
}