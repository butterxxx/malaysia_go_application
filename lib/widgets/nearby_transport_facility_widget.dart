import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/nearby_transport_facility_controller.dart';
import '../models/nearby_transport_facility_model.dart';
import '../utils/transport_module_colors.dart';

class NearbyTransportFacilityWidget extends StatefulWidget {
  final NearbyTransportFacilityController controller;

  final MapController mapController;

  final String? openingRouteId;

  final VoidCallback onMapReady;
  final VoidCallback onFitFacilities;

  final Future<void> Function() onCurrentLocation;

  final ValueChanged<NearbyTransportFacilityType?> onTypeSelected;

  final ValueChanged<NearbyTransportFacilityModel> onFacilitySelected;

  final Future<void> Function(NearbyTransportFacilityModel) onViewRoute;

  const NearbyTransportFacilityWidget({
    super.key,
    required this.controller,
    required this.mapController,
    required this.openingRouteId,
    required this.onMapReady,
    required this.onFitFacilities,
    required this.onCurrentLocation,
    required this.onTypeSelected,
    required this.onFacilitySelected,
    required this.onViewRoute,
  });

  @override
  State<NearbyTransportFacilityWidget> createState() =>
      _NearbyTransportFacilityWidgetState();
}

class _NearbyTransportFacilityWidgetState
    extends State<NearbyTransportFacilityWidget>
    with SingleTickerProviderStateMixin {
  final ScrollController _facilityScrollController = ScrollController();

  final ValueNotifier<double> _panelTopNotifier = ValueNotifier<double>(0);

  final Map<String, GlobalKey> _facilityKeys = <String, GlobalKey>{};

  late final AnimationController _panelAnimationController;

  Animation<double>? _panelAnimation;

  double _availableHeight = 0;

  bool _panelInitialised = false;

  static const double _expandedTopFactor = 0.14;
  static const double _middleTopFactor = 0.50;
  static const double _collapsedTopFactor = 0.78;

  static const double _initialTopFactor = 0.62;

  static const double _estimatedTileExtent = 86;

  @override
  void initState() {
    super.initState();

    _panelAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 230),
    );

    _panelAnimationController.addListener(_onPanelAnimationTick);
  }

  @override
  void dispose() {
    _panelAnimationController.removeListener(_onPanelAnimationTick);

    _panelAnimationController.dispose();

    _panelTopNotifier.dispose();

    _facilityScrollController.dispose();

    super.dispose();
  }

  String _facilityKeyId(NearbyTransportFacilityModel facility) {
    return '${facility.type.name}_${facility.id}';
  }

  GlobalKey _facilityKey(NearbyTransportFacilityModel facility) {
    final String id = _facilityKeyId(facility);

    return _facilityKeys.putIfAbsent(id, () => GlobalKey());
  }

  void _onPanelAnimationTick() {
    final Animation<double>? animation = _panelAnimation;

    if (animation == null) {
      return;
    }

    _panelTopNotifier.value = animation.value;
  }

  double get _minimumPanelTop {
    return _availableHeight * _expandedTopFactor;
  }

  double get _middlePanelTop {
    return _availableHeight * _middleTopFactor;
  }

  double get _maximumPanelTop {
    return _availableHeight * _collapsedTopFactor;
  }

  double _clampPanelTop(double value) {
    return value.clamp(_minimumPanelTop, _maximumPanelTop).toDouble();
  }

  void _initialisePanel(double height) {
    _availableHeight = height;

    if (!_panelInitialised) {
      _panelInitialised = true;

      _panelTopNotifier.value = height * _initialTopFactor;

      return;
    }

    final double current = _panelTopNotifier.value;

    if (current < _minimumPanelTop || current > _maximumPanelTop) {
      _panelTopNotifier.value = _clampPanelTop(current);
    }
  }

  void _handlePanelDragStart() {
    if (_panelAnimationController.isAnimating) {
      _panelAnimationController.stop();
    }
  }

  void _handlePanelDragUpdate(double delta) {
    if (_availableHeight <= 0) {
      return;
    }

    final double next = _panelTopNotifier.value + delta;

    _panelTopNotifier.value = _clampPanelTop(next);
  }

  void _handlePanelDragEnd(double velocity) {
    if (_availableHeight <= 0) {
      return;
    }

    final double current = _panelTopNotifier.value;

    double target;

    if (velocity < -700) {
      target = _nextHigherSnap(current);
    } else if (velocity > 700) {
      target = _nextLowerSnap(current);
    } else {
      target = _nearestSnap(current);
    }

    _animatePanelTo(target);
  }

  double _nearestSnap(double current) {
    final List<double> positions = [
      _minimumPanelTop,
      _middlePanelTop,
      _maximumPanelTop,
    ];

    double nearest = positions.first;

    double nearestDistance = (current - nearest).abs();

    for (final double position in positions.skip(1)) {
      final double distance = (current - position).abs();

      if (distance < nearestDistance) {
        nearest = position;

        nearestDistance = distance;
      }
    }

    return nearest;
  }

  double _nextHigherSnap(double current) {
    if (current > _middlePanelTop + 10) {
      return _middlePanelTop;
    }

    return _minimumPanelTop;
  }

  double _nextLowerSnap(double current) {
    if (current < _middlePanelTop - 10) {
      return _middlePanelTop;
    }

    return _maximumPanelTop;
  }

  void _animatePanelTo(
    double target, {
    Duration duration = const Duration(milliseconds: 230),
  }) {
    if (_availableHeight <= 0) {
      return;
    }

    final double begin = _panelTopNotifier.value;

    final double end = _clampPanelTop(target);

    if ((begin - end).abs() < 1) {
      _panelTopNotifier.value = end;

      return;
    }

    _panelAnimationController.stop();

    _panelAnimationController.duration = duration;

    _panelAnimation = Tween<double>(begin: begin, end: end).animate(
      CurvedAnimation(
        parent: _panelAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _panelAnimationController.forward(from: 0);
  }

  void _handleMarkerSelected(NearbyTransportFacilityModel facility) {
    widget.onFacilitySelected(facility);

    if (_availableHeight > 0) {
      _animatePanelTo(_middlePanelTop);
    }

    Future<void>.delayed(const Duration(milliseconds: 260), () async {
      if (!mounted) {
        return;
      }

      await _scrollToFacility(facility);
    });
  }

  void _handleCardSelected(NearbyTransportFacilityModel facility) {
    widget.onFacilitySelected(facility);
  }

  void _handleTypeSelected(NearbyTransportFacilityType? type) {
    widget.onTypeSelected(type);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_facilityScrollController.hasClients) {
        return;
      }

      _facilityScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _scrollToFacility(NearbyTransportFacilityModel facility) async {
    if (!_facilityScrollController.hasClients) {
      return;
    }

    final List<NearbyTransportFacilityModel> facilities =
        widget.controller.filteredFacilities;

    final int index = facilities.indexWhere((
      NearbyTransportFacilityModel item,
    ) {
      return item.id == facility.id && item.type == facility.type;
    });

    if (index < 0) {
      return;
    }

    final GlobalKey key = _facilityKey(facility);

    BuildContext? cardContext = key.currentContext;

    if (cardContext != null) {
      await Scrollable.ensureVisible(
        cardContext,
        alignment: 0.02,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );

      return;
    }

    final double maxScroll = _facilityScrollController.position.maxScrollExtent;

    final double approximateOffset = math.min(
      maxScroll,
      math.max(0, index * _estimatedTileExtent),
    );

    await _facilityScrollController.animateTo(
      approximateOffset,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );

    if (!mounted) {
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 60));

    if (!mounted) {
      return;
    }

    cardContext = key.currentContext;

    if (cardContext == null) {
      return;
    }

    await Scrollable.ensureVisible(
      cardContext,
      alignment: 0.02,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double height = constraints.maxHeight;

        _initialisePanel(height);

        return Stack(
          children: [
            Positioned.fill(
              child: _FixedMapArea(
                controller: widget.controller,
                mapController: widget.mapController,
                onMapReady: widget.onMapReady,
                onFitFacilities: widget.onFitFacilities,
                onCurrentLocation: widget.onCurrentLocation,
                onTypeSelected: _handleTypeSelected,
                onMarkerSelected: _handleMarkerSelected,
              ),
            ),
            ValueListenableBuilder<double>(
              valueListenable: _panelTopNotifier,
              child: _FacilityPanel(
                controller: widget.controller,
                scrollController: _facilityScrollController,
                facilityKeyBuilder: _facilityKey,
                openingRouteId: widget.openingRouteId,
                onFacilitySelected: _handleCardSelected,
                onViewRoute: widget.onViewRoute,
                onDragStart: _handlePanelDragStart,
                onDragUpdate: _handlePanelDragUpdate,
                onDragEnd: _handlePanelDragEnd,
              ),
              builder: (BuildContext context, double panelTop, Widget? child) {
                return Positioned(
                  top: panelTop,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: child!,
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _FixedMapArea extends StatelessWidget {
  final NearbyTransportFacilityController controller;

  final MapController mapController;

  final VoidCallback onMapReady;

  final VoidCallback onFitFacilities;

  final Future<void> Function() onCurrentLocation;

  final ValueChanged<NearbyTransportFacilityType?> onTypeSelected;

  final ValueChanged<NearbyTransportFacilityModel> onMarkerSelected;

  const _FixedMapArea({
    required this.controller,
    required this.mapController,
    required this.onMapReady,
    required this.onFitFacilities,
    required this.onCurrentLocation,
    required this.onTypeSelected,
    required this.onMarkerSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
      child: Column(
        children: [
          _CategoryBar(controller: controller, onTypeSelected: onTypeSelected),
          const SizedBox(height: 8),
          Expanded(
            child: _MapCard(
              controller: controller,
              mapController: mapController,
              onMapReady: onMapReady,
              onFitFacilities: onFitFacilities,
              onCurrentLocation: onCurrentLocation,
              onMarkerSelected: onMarkerSelected,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final NearbyTransportFacilityController controller;

  final ValueChanged<NearbyTransportFacilityType?> onTypeSelected;

  const _CategoryBar({required this.controller, required this.onTypeSelected});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          _CategoryChip(
            label: 'All',
            selected: controller.selectedType == null,
            colour: TransportModuleColors.primaryBlue,
            onTap: () {
              onTypeSelected(null);
            },
          ),
          ...NearbyTransportFacilityType.values.map((
            NearbyTransportFacilityType type,
          ) {
            return _CategoryChip(
              label: _shortTypeLabel(type),
              selected: controller.selectedType == type,
              colour: _facilityColour(type),
              onTap: () {
                onTypeSelected(type);
              },
            );
          }),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;

  final bool selected;

  final Color colour;

  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.colour,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: Material(
        color: selected ? colour : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? colour : const Color(0xFFDDE6F0),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF5F6F82),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  final NearbyTransportFacilityController controller;

  final MapController mapController;

  final VoidCallback onMapReady;

  final VoidCallback onFitFacilities;

  final Future<void> Function() onCurrentLocation;

  final ValueChanged<NearbyTransportFacilityModel> onMarkerSelected;

  const _MapCard({
    required this.controller,
    required this.mapController,
    required this.onMapReady,
    required this.onFitFacilities,
    required this.onCurrentLocation,
    required this.onMarkerSelected,
  });

  @override
  Widget build(BuildContext context) {
    final LatLng current = LatLng(
      controller.currentLatitude!,
      controller.currentLongitude!,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: FlutterMap(
                  mapController: mapController,
                  options: MapOptions(
                    initialCenter: current,
                    initialZoom: 14,
                    onMapReady: onMapReady,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.malaysia_go',
                    ),
                    MarkerLayer(markers: _buildMarkers()),
                    RichAttributionWidget(
                      attributions: const [
                        TextSourceAttribution('OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: _MapRoundButton(
                icon: Icons.fit_screen_rounded,
                tooltip: 'View nearby facilities',
                onTap: onFitFacilities,
              ),
            ),
            Positioned(
              right: 10,
              top: 56,
              child: _MapRoundButton(
                icon: controller.locating
                    ? Icons.hourglass_top_rounded
                    : Icons.my_location_rounded,
                tooltip: 'Current location',
                onTap: controller.locating
                    ? () {}
                    : () {
                        onCurrentLocation();
                      },
              ),
            ),
            if (controller.loading)
              const Positioned(
                left: 10,
                top: 10,
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: TransportModuleColors.brightBlue,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Marker> _buildMarkers() {
    final List<Marker> markers = [];

    for (final NearbyTransportFacilityModel facility
        in controller.filteredFacilities) {
      final bool selected =
          controller.selectedFacility?.id == facility.id &&
          controller.selectedFacility?.type == facility.type;

      markers.add(
        Marker(
          point: LatLng(facility.latitude, facility.longitude),
          width: selected ? 48 : 42,
          height: selected ? 48 : 42,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              onMarkerSelected(facility);
            },
            child: Tooltip(
              message: facility.name,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? _facilityColour(facility.type)
                        : Colors.white,
                    width: selected ? 2.5 : 1,
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33000000), blurRadius: 5),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: _facilityColour(facility.type),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _facilityIcon(facility.type),
                    color: Colors.white,
                    size: selected ? 21 : 18,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    markers.add(
      Marker(
        point: LatLng(
          controller.currentLatitude!,
          controller.currentLongitude!,
        ),
        width: 44,
        height: 44,
        child: Tooltip(
          message: 'Your current location',
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: TransportModuleColors.brightBlue,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 6),
              ],
            ),
            child: Container(
              width: 15,
              height: 15,
              decoration: const BoxDecoration(
                color: TransportModuleColors.brightBlue,
                shape: BoxShape.circle,
              ),
              child: Container(
                margin: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return markers;
  }
}

class _FacilityPanel extends StatelessWidget {
  final NearbyTransportFacilityController controller;

  final ScrollController scrollController;

  final GlobalKey Function(NearbyTransportFacilityModel) facilityKeyBuilder;

  final String? openingRouteId;

  final ValueChanged<NearbyTransportFacilityModel> onFacilitySelected;

  final Future<void> Function(NearbyTransportFacilityModel) onViewRoute;

  final VoidCallback onDragStart;

  final ValueChanged<double> onDragUpdate;

  final ValueChanged<double> onDragEnd;

  const _FacilityPanel({
    required this.controller,
    required this.scrollController,
    required this.facilityKeyBuilder,
    required this.openingRouteId,
    required this.onFacilitySelected,
    required this.onViewRoute,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final List<NearbyTransportFacilityModel> facilities =
        controller.filteredFacilities;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (_) {
              onDragStart();
            },
            onVerticalDragUpdate: (DragUpdateDetails details) {
              onDragUpdate(details.delta.dy);
            },
            onVerticalDragEnd: (DragEndDetails details) {
              onDragEnd(details.primaryVelocity ?? 0);
            },
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC7D1DE),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 0, 15, 9),
            child: Row(
              children: [
                const Icon(
                  Icons.near_me_rounded,
                  color: TransportModuleColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Nearby Facilities',
                    style: TextStyle(
                      color: TransportModuleColors.primaryBlue,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${facilities.length}',
                    style: const TextStyle(
                      color: TransportModuleColors.primaryBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE6ECF4)),
          if (controller.loading)
            const LinearProgressIndicator(
              minHeight: 2,
              color: TransportModuleColors.brightBlue,
            ),
          Expanded(
            child: facilities.isEmpty
                ? _EmptyFacilities(type: controller.selectedType)
                : ListView.builder(
                    controller: scrollController,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 7, 12, 24),
                    itemCount: facilities.length,
                    itemBuilder: (BuildContext context, int index) {
                      final NearbyTransportFacilityModel facility =
                          facilities[index];

                      final bool selected =
                          controller.selectedFacility?.id == facility.id &&
                          controller.selectedFacility?.type == facility.type;

                      final bool openingRoute = openingRouteId == facility.id;

                      final bool routeBusy = openingRouteId != null;

                      return Container(
                        key: facilityKeyBuilder(facility),
                        child: _FacilityTile(
                          facility: facility,
                          selected: selected,
                          openingRoute: openingRoute,
                          routeBusy: routeBusy,
                          onTap: () {
                            onFacilitySelected(facility);
                          },
                          onViewRoute: () {
                            onViewRoute(facility);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FacilityTile extends StatelessWidget {
  final NearbyTransportFacilityModel facility;

  final bool selected;

  final bool openingRoute;

  final bool routeBusy;

  final VoidCallback onTap;

  final VoidCallback onViewRoute;

  const _FacilityTile({
    required this.facility,
    required this.selected,
    required this.openingRoute,
    required this.routeBusy,
    required this.onTap,
    required this.onViewRoute,
  });

  @override
  Widget build(BuildContext context) {
    final Color colour = _facilityColour(facility.type);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: selected ? colour.withValues(alpha: 0.07) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 10, 8, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? colour : const Color(0xFFE3E9F1),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colour.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _facilityIcon(facility.type),
                    color: colour,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        facility.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 12.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${facility.typeLabel} · '
                        '${facility.formattedDistance}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF718096),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (facility.detail != null &&
                          facility.detail!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          facility.detail!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF9AA6B5),
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                TextButton(
                  onPressed: routeBusy ? null : onViewRoute,
                  style: TextButton.styleFrom(
                    foregroundColor: colour,
                    disabledForegroundColor: const Color(0xFFA8B3C1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 5,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: openingRoute
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colour,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.route_rounded,
                              size: 14,
                              color: routeBusy
                                  ? const Color(0xFFA8B3C1)
                                  : colour,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'View Route',
                              style: TextStyle(
                                color: routeBusy
                                    ? const Color(0xFFA8B3C1)
                                    : colour,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 1),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 14,
                              color: routeBusy
                                  ? const Color(0xFFA8B3C1)
                                  : colour,
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyFacilities extends StatelessWidget {
  final NearbyTransportFacilityType? type;

  const _EmptyFacilities({required this.type});

  @override
  Widget build(BuildContext context) {
    final String name = type == null
        ? 'transportation facilities'
        : _shortTypeLabel(type!).toLowerCase();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_searching_rounded,
              color: Color(0xFFA1ADBB),
              size: 36,
            ),
            const SizedBox(height: 9),
            Text(
              'No $name found nearby.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF718096),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapRoundButton extends StatelessWidget {
  final IconData icon;

  final String tooltip;

  final VoidCallback onTap;

  const _MapRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        elevation: 3,
        shadowColor: const Color(0x33000000),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              color: TransportModuleColors.primaryBlue,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }
}

Color _facilityColour(NearbyTransportFacilityType type) {
  switch (type) {
    case NearbyTransportFacilityType.busStop:
      return const Color(0xFF1677FF);

    case NearbyTransportFacilityType.trainStation:
      return const Color(0xFF8854D0);

    case NearbyTransportFacilityType.ferryTerminal:
      return const Color(0xFF00A8C6);

    case NearbyTransportFacilityType.bicycleStation:
      return const Color(0xFF27AE60);

    case NearbyTransportFacilityType.parking:
      return const Color(0xFFFF9800);
  }
}

IconData _facilityIcon(NearbyTransportFacilityType type) {
  switch (type) {
    case NearbyTransportFacilityType.busStop:
      return Icons.directions_bus_rounded;

    case NearbyTransportFacilityType.trainStation:
      return Icons.train_rounded;

    case NearbyTransportFacilityType.ferryTerminal:
      return Icons.directions_boat_rounded;

    case NearbyTransportFacilityType.bicycleStation:
      return Icons.pedal_bike_rounded;

    case NearbyTransportFacilityType.parking:
      return Icons.local_parking_rounded;
  }
}

String _shortTypeLabel(NearbyTransportFacilityType type) {
  switch (type) {
    case NearbyTransportFacilityType.busStop:
      return 'Bus';

    case NearbyTransportFacilityType.trainStation:
      return 'Train';

    case NearbyTransportFacilityType.ferryTerminal:
      return 'Ferry';

    case NearbyTransportFacilityType.bicycleStation:
      return 'Bicycle';

    case NearbyTransportFacilityType.parking:
      return 'Parking';
  }
}
