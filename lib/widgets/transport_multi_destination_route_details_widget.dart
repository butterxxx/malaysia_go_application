import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_route_map_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_route_map_widget.dart';

class TransportMultiDestinationRouteDetailsWidget extends StatelessWidget {
  final TransportMultiDestinationLeg leg;

  final TransportRecommendationModel selected;

  final TransportRouteMapData? mapData;

  final MapController mapController;

  final bool loadingMap;
  final bool locating;

  final VoidCallback onMapReady;
  final VoidCallback onFitRoute;

  final Future<void> Function() onCurrentLocation;

  final ValueChanged<TransportRecommendationModel> onRecommendationSelected;

  final VoidCallback onConfirm;

  const TransportMultiDestinationRouteDetailsWidget({
    super.key,
    required this.leg,
    required this.selected,
    required this.mapData,
    required this.mapController,
    required this.loadingMap,
    required this.locating,
    required this.onMapReady,
    required this.onFitRoute,
    required this.onCurrentLocation,
    required this.onRecommendationSelected,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            children: [
              _MapRouteCard(
                leg: leg,
                selected: selected,
                mapData: mapData,
                mapController: mapController,
                loadingMap: loadingMap,
                locating: locating,
                onMapReady: onMapReady,
                onFitRoute: onFitRoute,
                onCurrentLocation: onCurrentLocation,
              ),

              const SizedBox(height: 17),

              const Text(
                'Choose Transportation',
                style: TextStyle(
                  color: Color(0xFF172B4D),
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 10),

              ...leg.recommendations.map((
                TransportRecommendationModel recommendation,
              ) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _TransportOptionTile(
                    recommendation: recommendation,
                    selected: recommendation.id == selected.id,
                    recommended: recommendation.id == leg.bestRecommendation.id,
                    onTap: () {
                      onRecommendationSelected(recommendation);
                    },
                  ),
                );
              }),
            ],
          ),
        ),

        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: loadingMap ? null : onConfirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1677FF),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(
                    0xFF1677FF,
                  ).withValues(alpha: 0.45),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: loadingMap
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapRouteCard extends StatelessWidget {
  final TransportMultiDestinationLeg leg;

  final TransportRecommendationModel selected;

  final TransportRouteMapData? mapData;

  final MapController mapController;

  final bool loadingMap;
  final bool locating;

  final VoidCallback onMapReady;
  final VoidCallback onFitRoute;

  final Future<void> Function() onCurrentLocation;

  const _MapRouteCard({
    required this.leg,
    required this.selected,
    required this.mapData,
    required this.mapController,
    required this.loadingMap,
    required this.locating,
    required this.onMapReady,
    required this.onFitRoute,
    required this.onCurrentLocation,
  });

  @override
  Widget build(BuildContext context) {
    final String originShort = _shortPlaceName(leg.from.name);

    final String destinationShort = _shortPlaceName(leg.to.name);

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
      clipBehavior: Clip.none,
      child: Column(
        children: [
          SizedBox(
            height: 66,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 102, 7),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$originShort → $destinationShort',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF172B4D),
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          selected.routeSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF718096),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  right: -1,
                  bottom: -23,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 102,
                      height: 102,
                      child: Image.asset(
                        'assets/images/transport/transporttiger.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            height: 220,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _MapContent(
                        mapData: mapData,
                        mapController: mapController,
                        loadingMap: loadingMap,
                        onMapReady: onMapReady,
                      ),
                    ),

                    Positioned(
                      right: 10,
                      top: 10,
                      child: _MapRoundButton(
                        icon: Icons.fit_screen_rounded,
                        tooltip: 'View full route',
                        onTap: onFitRoute,
                      ),
                    ),

                    Positioned(
                      right: 10,
                      top: 56,
                      child: _MapRoundButton(
                        icon: locating
                            ? Icons.hourglass_top_rounded
                            : Icons.my_location_rounded,
                        tooltip: 'Current location',
                        onTap: locating
                            ? () {}
                            : () {
                                onCurrentLocation();
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.schedule_rounded,
                    label: 'Total Time',
                    value: selected.formattedDuration,
                  ),
                ),

                const _MetricDivider(),

                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Total Cost',
                    value: recommendationCost(selected),
                  ),
                ),

                const _MetricDivider(),

                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.location_on_rounded,
                    label: 'Distance',
                    value: selected.formattedDistance,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapContent extends StatelessWidget {
  final TransportRouteMapData? mapData;

  final MapController mapController;

  final bool loadingMap;

  final VoidCallback onMapReady;

  const _MapContent({
    required this.mapData,
    required this.mapController,
    required this.loadingMap,
    required this.onMapReady,
  });

  @override
  Widget build(BuildContext context) {
    if (loadingMap) {
      return Container(
        color: const Color(0xFFEAF3FF),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: TransportModuleColors.brightBlue,
        ),
      );
    }

    if (mapData == null) {
      return Container(
        color: const Color(0xFFF4F7FB),
        alignment: Alignment.center,
        child: const Icon(
          Icons.map_outlined,
          color: TransportModuleColors.greyText,
          size: 34,
        ),
      );
    }

    return TransportRouteMapWidget(
      mapController: mapController,
      data: mapData!,
      selectedSectionIndex: null,
      onMapReady: onMapReady,
    );
  }
}

class _TransportOptionTile extends StatelessWidget {
  final TransportRecommendationModel recommendation;

  final bool selected;
  final bool recommended;

  final VoidCallback onTap;

  const _TransportOptionTile({
    required this.recommendation,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color colour = recommendationModeColour(recommendation);

    return Material(
      color: selected ? colour.withValues(alpha: 0.07) : Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? colour : const Color(0xFFE1E7F0),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Radio<String>(
                  value: recommendation.id,
                  groupValue: selected ? recommendation.id : '',
                  onChanged: (_) {
                    onTap();
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ),

              const SizedBox(width: 6),

              _ModeIcon(recommendation: recommendation, size: 36),

              const SizedBox(width: 9),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            transportRecommendationName(recommendation),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF172B4D),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),

                        if (recommended) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Best',
                              style: TextStyle(
                                color: Color(0xFF1677FF),
                                fontSize: 7.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 4),

                    Text(
                      '${recommendation.formattedDuration} · '
                      '${recommendation.formattedDistance} · '
                      '${recommendationCost(recommendation)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF718096),
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeIcon extends StatelessWidget {
  final TransportRecommendationModel recommendation;

  final double size;

  const _ModeIcon({required this.recommendation, required this.size});

  @override
  Widget build(BuildContext context) {
    final Color colour = recommendationModeColour(recommendation);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(
        recommendationModeIcon(recommendation),
        color: Colors.white,
        size: size * 0.55,
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;

  final String label;
  final String value;

  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF3FF),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 15,
              color: TransportModuleColors.primaryBlue,
            ),
          ),

          const SizedBox(width: 6),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF7B899B),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF172B4D),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: const Color(0xFFE4EBF4));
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

String transportRecommendationName(
  TransportRecommendationModel recommendation,
) {
  if (recommendation.mode == TransportRecommendationMode.walking) {
    return 'Walking';
  }

  final List<String> services = [];

  bool hasWalk = false;

  for (final TransportJourneySegmentModel segment in recommendation.segments) {
    if (segment.type == TransportJourneySegmentType.walking ||
        segment.type == TransportJourneySegmentType.transfer) {
      hasWalk = true;
      continue;
    }

    if (segment.type == TransportJourneySegmentType.cycling) {
      if (!services.contains('LinkBike')) {
        services.add('LinkBike');
      }

      continue;
    }

    if (segment.type == TransportJourneySegmentType.publicTransport) {
      final String service = segment.serviceNumber?.trim() ?? '';

      if (service.toLowerCase() == 'ferry' ||
          segment.title.toLowerCase().contains('ferry')) {
        if (!services.contains('Ferry')) {
          services.add('Ferry');
        }
      } else if (service.isNotEmpty) {
        services.add('Bus $service');
      } else {
        services.add(segment.title);
      }
    }
  }

  if (services.isEmpty) {
    return recommendation.title;
  }

  String value = services.join(' → ');

  if (hasWalk && recommendation.mode == TransportRecommendationMode.cycling) {
    value += ' + Walk';
  }

  return value;
}

String recommendationCost(TransportRecommendationModel recommendation) {
  final double? cost = recommendation.estimatedCost;

  if (cost == null) {
    return 'RM --';
  }

  if (cost <= 0) {
    return 'Free';
  }

  return 'RM ${cost.toStringAsFixed(2)}';
}

Color recommendationModeColour(TransportRecommendationModel recommendation) {
  switch (recommendation.mode) {
    case TransportRecommendationMode.publicTransport:
      final bool ferry = recommendation.segments.any((
        TransportJourneySegmentModel segment,
      ) {
        return segment.serviceNumber?.trim().toLowerCase() == 'ferry' ||
            segment.title.toLowerCase().contains('ferry');
      });

      if (ferry) {
        return const Color(0xFF00A8C6);
      }

      return const Color(0xFF1677FF);

    case TransportRecommendationMode.walking:
      return const Color(0xFFFF9800);

    case TransportRecommendationMode.cycling:
      return const Color(0xFF27AE60);
  }
}

IconData recommendationModeIcon(TransportRecommendationModel recommendation) {
  switch (recommendation.mode) {
    case TransportRecommendationMode.publicTransport:
      final bool ferry = recommendation.segments.any((
        TransportJourneySegmentModel segment,
      ) {
        return segment.serviceNumber?.trim().toLowerCase() == 'ferry' ||
            segment.title.toLowerCase().contains('ferry');
      });

      return ferry
          ? Icons.directions_boat_rounded
          : Icons.directions_bus_rounded;

    case TransportRecommendationMode.walking:
      return Icons.directions_walk_rounded;

    case TransportRecommendationMode.cycling:
      return Icons.directions_bike_rounded;
  }
}

String _shortPlaceName(String value) {
  String name = value.trim();

  if (name.contains(',')) {
    name = name.split(',').first.trim();
  }

  return name;
}
