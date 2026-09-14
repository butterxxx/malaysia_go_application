import 'package:flutter/material.dart';

import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_multi_destination_map_widget.dart';

class TransportMultiDestinationWidget extends StatelessWidget {
  final TransportMultiDestinationPlan plan;

  final double mapHeight;
  final double detailsHeight;

  final int? updatingLegIndex;

  final bool saving;

  final ValueChanged<int> onChangeTransport;
  final ValueChanged<int> onViewDetail;

  final Future<void> Function() onSave;

  final ValueChanged<double> onDragUpdate;

  const TransportMultiDestinationWidget({
    super.key,
    required this.plan,
    required this.mapHeight,
    required this.detailsHeight,
    required this.updatingLegIndex,
    required this.saving,
    required this.onChangeTransport,
    required this.onViewDetail,
    required this.onSave,
    required this.onDragUpdate,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: mapHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: _OverviewMapCard(plan: plan),
          ),
        ),
        SizedBox(
          height: detailsHeight,
          child: _RouteDetailsPanel(
            plan: plan,
            updatingLegIndex: updatingLegIndex,
            saving: saving,
            onChangeTransport: onChangeTransport,
            onViewDetail: onViewDetail,
            onSave: onSave,
            onDragUpdate: onDragUpdate,
          ),
        ),
      ],
    );
  }
}

class _OverviewMapCard extends StatelessWidget {
  final TransportMultiDestinationPlan plan;

  const _OverviewMapCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 58,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 68,
                top: 3,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FBFE),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2EAF4)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0C000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: _SummaryBar(plan: plan),
                ),
              ),

              Positioned(
                right: 2,
                bottom: -10,
                child: IgnorePointer(
                  child: SizedBox(
                    width: 66,
                    height: 66,
                    child: Image.asset(
                      'assets/images/transport/transporttiger.png',
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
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

        Expanded(
          child: Container(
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
              child: TransportMultiDestinationMapWidget(plan: plan),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final TransportMultiDestinationPlan plan;

  const _SummaryBar({required this.plan});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: _SummaryValue(
              value: '${plan.destinationCount}',
              label: 'Destinations',
            ),
          ),

          const _SummaryDivider(),

          Expanded(
            child: _SummaryValue(
              value: _distanceText(plan.totalDistanceKm),
              label: 'Total Distance',
            ),
          ),

          const _SummaryDivider(),

          Expanded(
            child: _SummaryValue(
              value: formatTransportDuration(plan.totalTravelMinutes),
              label: 'Travel Time',
            ),
          ),

          const _SummaryDivider(),

          Expanded(
            child: _SummaryValue(
              value: _totalCost(plan.totalEstimatedCost),
              label: 'Total Cost',
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  final String value;
  final String label;

  const _SummaryValue({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF154DAD),
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF8290A3),
            fontSize: 6.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: const Color(0xFFE4EAF2));
  }
}

class _RouteDetailsPanel extends StatelessWidget {
  final TransportMultiDestinationPlan plan;

  final int? updatingLegIndex;

  final bool saving;

  final ValueChanged<int> onChangeTransport;
  final ValueChanged<int> onViewDetail;

  final Future<void> Function() onSave;

  final ValueChanged<double> onDragUpdate;

  const _RouteDetailsPanel({
    required this.plan,
    required this.updatingLegIndex,
    required this.saving,
    required this.onChangeTransport,
    required this.onViewDetail,
    required this.onSave,
    required this.onDragUpdate,
  });

  static const List<Color> _stopColours = [
    Color(0xFFFF5252),
    Color(0xFF27AE60),
    Color(0xFF8E44DD),
    Color(0xFFFF9F1C),
    Color(0xFF00A8C6),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 16,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (DragUpdateDetails details) {
              onDragUpdate(details.delta.dy);
            },
            child: SizedBox(
              width: double.infinity,
              height: 25,
              child: Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC7D1DE),
                    borderRadius: BorderRadius.circular(99),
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
                  Icons.route_rounded,
                  color: TransportModuleColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Route Overview',
                    style: TextStyle(
                      color: TransportModuleColors.primaryBlue,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '${plan.destinationCount} Stops',
                  style: const TextStyle(
                    color: Color(0xFF26384D),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE6ECF4)),

          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _StartRow(
                  name: plan.origin.name,
                  time: formatTransportClockTime(plan.planningStartTime),
                ),

                ...List<Widget>.generate(plan.legs.length, (int index) {
                  final TransportMultiDestinationLeg leg = plan.legs[index];

                  return _DestinationLegRow(
                    number: index + 1,
                    colour: _stopColours[index % _stopColours.length],
                    leg: leg,
                    arrival: formatTransportClockTime(
                      plan.travelOnlyArrivalForLeg(index),
                    ),
                    loading: updatingLegIndex == index,
                    isLast: index == plan.legs.length - 1,
                    onChangeTransport: () {
                      onChangeTransport(index);
                    },
                    onViewDetail: () {
                      onViewDetail(index);
                    },
                  );
                }),

                const SizedBox(height: 6),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F8FC),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: TransportModuleColors.brightBlue,
                          size: 16,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Arrival times are travel-only estimates and exclude time spent at each destination.',
                            style: TextStyle(
                              color: Color(0xFF718096),
                              fontSize: 9,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: saving
                          ? null
                          : () {
                              onSave();
                            },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: TransportModuleColors.primaryBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: TransportModuleColors
                            .primaryBlue
                            .withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: saving
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.bookmark_border_rounded, size: 19),
                      label: Text(
                        saving ? 'Saving...' : 'Save Route',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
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

class _StartRow extends StatelessWidget {
  final String name;
  final String time;

  const _StartRow({required this.name, required this.time});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 12),

          SizedBox(
            width: 32,
            height: 58,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: 34,
                  bottom: 0,
                  child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                ),

                Positioned(
                  top: 13,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Color(0xFF34B667),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Starting Point',
                          style: TextStyle(
                            color: Color(0xFF718096),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        time,
                        style: const TextStyle(
                          color: Color(0xFF718096),
                          fontSize: 8.5,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 2),

                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF26384D),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DestinationLegRow extends StatelessWidget {
  final int number;
  final Color colour;
  final TransportMultiDestinationLeg leg;
  final String arrival;

  final bool loading;
  final bool isLast;

  final VoidCallback onChangeTransport;
  final VoidCallback onViewDetail;

  const _DestinationLegRow({
    required this.number,
    required this.colour,
    required this.leg,
    required this.arrival,
    required this.loading,
    required this.isLast,
    required this.onChangeTransport,
    required this.onViewDetail,
  });

  @override
  Widget build(BuildContext context) {
    final TransportRecommendationModel recommendation =
        leg.selectedRecommendation;

    final Color modeColour = _recommendationModeColour(recommendation);

    return SizedBox(
      height: 112,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 12),

          SizedBox(
            width: 32,
            height: 112,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: 0,
                  height: 14,
                  child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                ),

                if (!isLast)
                  Positioned(
                    top: 38,
                    bottom: 0,
                    child: Container(width: 2, color: const Color(0xFFB8C3D1)),
                  ),

                Positioned(
                  top: 13,
                  child: Container(
                    width: 25,
                    height: 25,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$number',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Container(
              height: 112,
              padding: const EdgeInsets.fromLTRB(0, 8, 12, 7),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF0F3F7))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          leg.to.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF26384D),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      Text(
                        'Est. $arrival',
                        style: const TextStyle(
                          color: Color(0xFF718096),
                          fontSize: 8.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 7),

                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: loading ? null : onChangeTransport,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 37,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: modeColour.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: modeColour.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                color: modeColour.withValues(alpha: 0.13),
                                shape: BoxShape.circle,
                              ),
                              child: loading
                                  ? Padding(
                                      padding: const EdgeInsets.all(6),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: modeColour,
                                      ),
                                    )
                                  : Icon(
                                      _recommendationModeIcon(recommendation),
                                      color: modeColour,
                                      size: 14,
                                    ),
                            ),

                            const SizedBox(width: 7),

                            Expanded(
                              child: Text(
                                _transportRecommendationName(recommendation),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF26384D),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),

                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: modeColour,
                              size: 17,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${recommendation.formattedDuration} · '
                          '${recommendation.formattedDistance} · '
                          '${_recommendationCost(recommendation)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF98A5B5),
                            fontSize: 9.2,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      InkWell(
                        onTap: onViewDetail,
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.fromLTRB(6, 3, 0, 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View Detail',
                                style: TextStyle(
                                  color: TransportModuleColors.brightBlue,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 1),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: TransportModuleColors.brightBlue,
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _transportRecommendationName(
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

String _recommendationCost(TransportRecommendationModel recommendation) {
  final double? cost = recommendation.estimatedCost;

  if (cost == null) {
    return 'RM --';
  }

  if (cost <= 0) {
    return 'Free';
  }

  return 'RM ${cost.toStringAsFixed(2)}';
}

Color _recommendationModeColour(TransportRecommendationModel recommendation) {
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

IconData _recommendationModeIcon(TransportRecommendationModel recommendation) {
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

String _distanceText(double km) {
  if (km < 1) {
    return '${(km * 1000).round()} m';
  }

  return '${km.toStringAsFixed(1)} km';
}

String _totalCost(double? cost) {
  if (cost == null) {
    return 'RM --';
  }

  if (cost <= 0) {
    return 'Free';
  }

  return 'RM ${cost.toStringAsFixed(2)}';
}
