import 'package:flutter/material.dart';

import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_route_map_page.dart';

class TransportationDetailsPage extends StatelessWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  final double originLatitude;
  final double originLongitude;
  final double destinationLatitude;
  final double destinationLongitude;

  final Future<void> Function(TransportRecommendationModel) onSave;

  const TransportationDetailsPage({
    super.key,
    required this.route,
    required this.originName,
    required this.destinationName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: TransportModuleColors.primaryBlue,
            size: 20,
          ),
        ),
        title: const Text(
          'Transportation Details',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              children: [
                _MainRouteCard(route: route),
                const SizedBox(height: 11),
                _RouteOverviewCard(
                  route: route,
                  originName: originName,
                  destinationName: destinationName,
                ),
                const SizedBox(height: 11),
                _ServiceInformationCard(route: route),
              ],
            ),
          ),
          _BottomActions(
            onSave: () async {
              await onSave(route);

              if (!context.mounted) {
                return;
              }

              ScaffoldMessenger.of(context).hideCurrentSnackBar();

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Route saved successfully.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            onStart: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TransportRouteMapPage(
                    recommendation: route,
                    originName: originName,
                    originLatitude: originLatitude,
                    originLongitude: originLongitude,
                    destinationName: destinationName,
                    destinationLatitude: destinationLatitude,
                    destinationLongitude: destinationLongitude,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MainRouteCard extends StatelessWidget {
  final TransportRecommendationModel route;

  const _MainRouteCard({required this.route});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _icon,
                  color: TransportModuleColors.primaryBlue,
                  size: 25,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF172B4D),
                    fontSize: 14,
                    height: 1.3,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFFEAF4FF),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/transport/transport_header_bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) {
                    return Container(color: const Color(0xFFEAF4FF));
                  },
                ),
                Center(
                  child: Icon(
                    _icon,
                    size: 76,
                    color: TransportModuleColors.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.schedule_rounded,
                  label: 'Total Time',
                  value: route.formattedDuration,
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Total Cost',
                  value: route.formattedCost,
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  icon: Icons.location_on_rounded,
                  label: 'Distance',
                  value: route.formattedDistance,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String get _title {
    if (route.mode == TransportRecommendationMode.walking) {
      return 'Walking';
    }

    if (route.mode == TransportRecommendationMode.cycling) {
      return 'Cycling';
    }

    final List<String> buses = route.segments
        .where(
          (segment) =>
              segment.type == TransportJourneySegmentType.publicTransport &&
              segment.serviceNumber != 'Ferry',
        )
        .map((segment) => segment.serviceNumber)
        .whereType<String>()
        .where((number) => number.trim().isNotEmpty)
        .toList();

    final bool hasFerry = route.segments.any(
      (segment) =>
          segment.type == TransportJourneySegmentType.publicTransport &&
          segment.serviceNumber == 'Ferry',
    );

    if (buses.isEmpty && hasFerry) {
      return 'Penang Ferry';
    }

    if (buses.isEmpty) {
      return 'Public Transport';
    }

    if (buses.length == 1 && !hasFerry) {
      return 'Bus ${buses.first}';
    }

    final List<String> services = [
      ...buses.map((bus) => 'Bus $bus'),
      if (hasFerry) 'Ferry',
    ];

    return services.join(' → ');
  }

  IconData get _icon {
    switch (route.mode) {
      case TransportRecommendationMode.publicTransport:
        return Icons.directions_bus_rounded;

      case TransportRecommendationMode.walking:
        return Icons.directions_walk_rounded;

      case TransportRecommendationMode.cycling:
        return Icons.directions_bike_rounded;
    }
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
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: Color(0xFFEAF3FF),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: TransportModuleColors.primaryBlue),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF7B899B),
                  fontSize: 10,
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
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RouteOverviewCard extends StatelessWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  const _RouteOverviewCard({
    required this.route,
    required this.originName,
    required this.destinationName,
  });

  @override
  Widget build(BuildContext context) {
    final List<_TimelineData> timeline = [
      _TimelineData(
        type: _TimelineType.start,
        title: 'Start: $originName',
        subtitle: _startSubtitle,
      ),
      ...route.segments.map((segment) {
        return _TimelineData(
          type: _typeForSegment(segment),
          title: segment.title,
          subtitle: _segmentSubtitle(segment),
        );
      }),
      _TimelineData(
        type: _TimelineType.end,
        title: 'End: $destinationName',
        subtitle: 'Arrive ${_formatTime(route.estimatedArrival)}',
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2EAF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.route_rounded,
                color: TransportModuleColors.primaryBlue,
                size: 18,
              ),
              SizedBox(width: 7),
              Text(
                'Route Overview',
                style: TextStyle(
                  color: TransportModuleColors.primaryBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Divider(height: 1, color: Color(0xFFE6ECF4)),
          const SizedBox(height: 11),
          ...List.generate(timeline.length, (index) {
            return _TimelineRow(
              data: timeline[index],
              isLast: index == timeline.length - 1,
            );
          }),
        ],
      ),
    );
  }

  String get _startSubtitle {
    if (route.segments.isEmpty) {
      return '';
    }

    final DateTime? start =
        route.segments.first.startTime ?? route.segments.first.departureTime;

    if (start == null) {
      return '';
    }

    return 'Depart ${_formatTime(start)}';
  }

  static _TimelineType _typeForSegment(TransportJourneySegmentModel segment) {
    switch (segment.type) {
      case TransportJourneySegmentType.walking:
        return _TimelineType.walk;

      case TransportJourneySegmentType.publicTransport:
        if (segment.serviceNumber == 'Ferry') {
          return _TimelineType.ferry;
        }

        return _TimelineType.bus;

      case TransportJourneySegmentType.transfer:
        return _TimelineType.transfer;

      case TransportJourneySegmentType.cycling:
        return _TimelineType.cycle;
    }
  }

  static String _segmentSubtitle(TransportJourneySegmentModel segment) {
    if (_isBusSegment(segment)) {
      return _busSubtitle(segment);
    }

    if (segment.serviceNumber == 'Ferry') {
      return _ferrySubtitle(segment);
    }

    if (segment.type == TransportJourneySegmentType.cycling) {
      return _cyclingSubtitle(segment);
    }

    return _walkingSubtitle(segment);
  }

  static String _busSubtitle(TransportJourneySegmentModel segment) {
    final List<String> lines = [];

    final String boarding = segment.boardingStopName?.trim() ?? '';

    final String alighting = segment.alightingStopName?.trim() ?? '';

    if (boarding.isNotEmpty && alighting.isNotEmpty) {
      lines.add('$boarding → $alighting');
    } else if (segment.subtitle.trim().isNotEmpty) {
      lines.add(segment.subtitle);
    }

    if (segment.startTime != null) {
      lines.add(
        'Arrive at stop: '
        '${_formatTime(segment.startTime)}',
      );
    }

    if (segment.departureTime != null) {
      lines.add(
        'Next bus: '
        '${_formatTime(segment.departureTime)}',
      );
    }

    final List<String> schedule = [];

    if (segment.departureTime != null) {
      schedule.add('Depart ${_formatTime(segment.departureTime)}');
    }

    if (segment.arrivalTime != null) {
      schedule.add('Arrive ${_formatTime(segment.arrivalTime)}');
    }

    if (schedule.isNotEmpty) {
      lines.add(schedule.join(' → '));
    }

    final List<String> details = [];

    details.add('${segment.waitMinutes.round()} min wait');

    details.add('${segment.travelMinutes.round()} min ride');

    if (segment.distanceKm > 0) {
      details.add(segment.formattedDistance);
    }

    details.add(segment.formattedCost);

    lines.add(details.join(' · '));

    return lines.join('\n');
  }

  static String _walkingSubtitle(TransportJourneySegmentModel segment) {
    final List<String> lines = [];

    if (segment.subtitle.trim().isNotEmpty) {
      lines.add(segment.subtitle);
    }

    if (segment.startTime != null || segment.arrivalTime != null) {
      lines.add(
        '${_formatTime(segment.startTime)} → '
        '${_formatTime(segment.arrivalTime)}',
      );
    }

    final List<String> details = [segment.formattedTravelTime];

    if (segment.distanceKm > 0) {
      details.add(segment.formattedDistance);
    }

    lines.add(details.join(' · '));

    return lines.join('\n');
  }

  static String _cyclingSubtitle(TransportJourneySegmentModel segment) {
    final List<String> lines = [];

    if (segment.subtitle.trim().isNotEmpty) {
      lines.add(segment.subtitle);
    }

    if (segment.startTime != null || segment.arrivalTime != null) {
      lines.add(
        '${_formatTime(segment.startTime)} → '
        '${_formatTime(segment.arrivalTime)}',
      );
    }

    lines.add(
      '${segment.formattedTravelTime} · '
      '${segment.formattedDistance} · '
      '${segment.formattedCost}',
    );

    return lines.join('\n');
  }

  static String _ferrySubtitle(TransportJourneySegmentModel segment) {
    final List<String> lines = [];

    if (segment.subtitle.trim().isNotEmpty) {
      lines.add(segment.subtitle);
    }

    if (segment.startTime != null) {
      lines.add(
        'Arrive at terminal: '
        '${_formatTime(segment.startTime)}',
      );
    }

    final List<String> schedule = [];

    if (segment.departureTime != null) {
      schedule.add('Depart ${_formatTime(segment.departureTime)}');
    }

    if (segment.arrivalTime != null) {
      schedule.add('Arrive ${_formatTime(segment.arrivalTime)}');
    }

    if (schedule.isNotEmpty) {
      lines.add(schedule.join(' → '));
    }

    lines.add(
      '${segment.waitMinutes.round()} min wait · '
      '${segment.travelMinutes.round()} min ride · '
      '${segment.formattedCost}',
    );

    return lines.join('\n');
  }
}

enum _TimelineType { start, walk, bus, transfer, cycle, ferry, end }

class _TimelineData {
  final _TimelineType type;
  final String title;
  final String subtitle;

  const _TimelineData({
    required this.type,
    required this.title,
    required this.subtitle,
  });
}

class _TimelineRow extends StatelessWidget {
  final _TimelineData data;
  final bool isLast;

  const _TimelineRow({required this.data, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final Color color = _color;
    final IconData icon = _icon;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 31,
            child: Column(
              children: [
                Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    color:
                        data.type == _TimelineType.start ||
                            data.type == _TimelineType.end
                        ? Colors.white
                        : color,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                  child:
                      data.type == _TimelineType.start ||
                          data.type == _TimelineType.end
                      ? null
                      : Icon(icon, color: Colors.white, size: 11),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      constraints: const BoxConstraints(minHeight: 28),
                      color: color.withValues(alpha: 0.65),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.title,
                    style: const TextStyle(
                      color: Color(0xFF26384D),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (data.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      data.subtitle,
                      style: const TextStyle(
                        color: Color(0xFF718096),
                        fontSize: 10.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color get _color {
    switch (data.type) {
      case _TimelineType.start:
        return const Color(0xFF34B667);

      case _TimelineType.walk:
        return const Color(0xFFFFA31A);

      case _TimelineType.bus:
        return const Color(0xFF1269E8);

      case _TimelineType.transfer:
        return const Color(0xFF8854D0);

      case _TimelineType.cycle:
        return const Color(0xFF2AAA59);

      case _TimelineType.ferry:
        return const Color(0xFF00A0A8);

      case _TimelineType.end:
        return const Color(0xFFE23B4D);
    }
  }

  IconData get _icon {
    switch (data.type) {
      case _TimelineType.walk:
        return Icons.directions_walk_rounded;

      case _TimelineType.bus:
        return Icons.directions_bus_rounded;

      case _TimelineType.transfer:
        return Icons.swap_horiz_rounded;

      case _TimelineType.cycle:
        return Icons.directions_bike_rounded;

      case _TimelineType.ferry:
        return Icons.directions_boat_rounded;

      case _TimelineType.start:
      case _TimelineType.end:
        return Icons.circle;
    }
  }
}

class _ServiceInformationCard extends StatelessWidget {
  final TransportRecommendationModel route;

  const _ServiceInformationCard({required this.route});

  @override
  Widget build(BuildContext context) {
    final TransportJourneySegmentModel? nextBus = _firstBusSegment;

    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2EAF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: TransportModuleColors.primaryBlue,
                size: 18,
              ),
              SizedBox(width: 7),
              Text(
                'Service Information',
                style: TextStyle(
                  color: TransportModuleColors.primaryBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _InformationRow(
            icon: Icons.schedule_rounded,
            title: 'Estimated Arrival',
            value: route.formattedArrival,
          ),
          if (nextBus != null) ...[
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.directions_bus_rounded,
              title: 'Next Bus',
              value:
                  'Bus ${nextBus.serviceNumber ?? ''} at '
                  '${_formatTime(nextBus.departureTime)}',
            ),
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.hourglass_bottom_rounded,
              title: 'Waiting Time',
              value: '${nextBus.waitMinutes.round()} min',
            ),
          ],
          if (route.mode == TransportRecommendationMode.publicTransport) ...[
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.swap_horiz_rounded,
              title: 'Transfer',
              value: route.transferCount == 0
                  ? 'No Transfer'
                  : route.transferCount == 1
                  ? '1 Transfer'
                  : '${route.transferCount} Transfers',
            ),
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.directions_bus_rounded,
              title: 'Bus Distance',
              value: '${route.busDistanceKm.toStringAsFixed(1)} km',
            ),
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.directions_walk_rounded,
              title: 'Walking Distance',
              value: '${route.walkingDistanceKm.toStringAsFixed(1)} km',
            ),
          ],
          if (route.mode == TransportRecommendationMode.cycling) ...[
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.directions_bike_rounded,
              title: 'Cycling Distance',
              value: '${route.cyclingDistanceKm.toStringAsFixed(1)} km',
            ),
            const SizedBox(height: 10),
            _InformationRow(
              icon: Icons.directions_walk_rounded,
              title: 'Walking Distance',
              value: '${route.walkingDistanceKm.toStringAsFixed(1)} km',
            ),
          ],
        ],
      ),
    );
  }

  TransportJourneySegmentModel? get _firstBusSegment {
    for (final TransportJourneySegmentModel segment in route.segments) {
      if (_isBusSegment(segment)) {
        return segment;
      }
    }

    return null;
  }
}

class _InformationRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _InformationRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: TransportModuleColors.primaryBlue, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF26384D),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF718096),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BottomActions extends StatelessWidget {
  final Future<void> Function() onSave;
  final VoidCallback onStart;

  const _BottomActions({required this.onSave, required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE3EAF4))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await onSave();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TransportModuleColors.primaryBlue,
                    side: const BorderSide(
                      color: TransportModuleColors.primaryBlue,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.bookmark_border_rounded, size: 18),
                  label: const Text(
                    'Save Route',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: onStart,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: TransportModuleColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.navigation_rounded, size: 17),
                  label: const Text(
                    'Start Navigation',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _isBusSegment(TransportJourneySegmentModel segment) {
  return segment.type == TransportJourneySegmentType.publicTransport &&
      segment.serviceNumber != 'Ferry';
}

String _formatTime(DateTime? time) {
  if (time == null) {
    return '--';
  }

  int hour = time.hour;

  final String period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;

  if (hour == 0) {
    hour = 12;
  }

  final String minute = time.minute.toString().padLeft(2, '0');

  return '$hour:$minute $period';
}
