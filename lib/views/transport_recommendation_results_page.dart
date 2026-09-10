import 'package:flutter/material.dart';

import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transportation_details_page.dart';

class TransportRecommendationResultsPage extends StatefulWidget {
  final String originName;
  final String destinationName;

  final List<TransportRecommendationModel> recommendations;

  final Future<void> Function(
      TransportRecommendationModel,
      ) onSave;

  const TransportRecommendationResultsPage({
    super.key,
    required this.originName,
    required this.destinationName,
    required this.recommendations,
    required this.onSave,
  });

  @override
  State<TransportRecommendationResultsPage> createState() =>
      _TransportRecommendationResultsPageState();
}

class _TransportRecommendationResultsPageState
    extends State<TransportRecommendationResultsPage> {
  String sortBy = 'Recommended';

  List<TransportRecommendationModel> get sortedResults {
    final List<TransportRecommendationModel> result =
    List<TransportRecommendationModel>.from(
      widget.recommendations,
    );

    switch (sortBy) {
      case 'Fastest':
        result.sort(
              (a, b) => a.totalDurationMinutes.compareTo(
            b.totalDurationMinutes,
          ),
        );
        break;

      case 'Lowest Cost':
        result.sort(
              (a, b) => (a.estimatedCost ?? double.infinity).compareTo(
            b.estimatedCost ?? double.infinity,
          ),
        );
        break;

      case 'Shortest Distance':
        result.sort(
              (a, b) => a.totalDistanceKm.compareTo(
            b.totalDistanceKm,
          ),
        );
        break;

      case 'Least Transfer':
        result.sort(
              (a, b) => a.transferCount.compareTo(
            b.transferCount,
          ),
        );
        break;

      default:
        result.sort(
              (a, b) => a.rankingScore.compareTo(
            b.rankingScore,
          ),
        );
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final List<TransportRecommendationModel> results =
        sortedResults;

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
          'Recommendation Results',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.favorite_rounded,
              color: Color(0xFFFF4F63),
              size: 24,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          14,
          12,
          14,
          28,
        ),
        children: [
          _DestinationCard(
            originName: widget.originName,
            destinationName: widget.destinationName,
          ),
          const SizedBox(height: 12),
          _SortCard(
            value: sortBy,
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                sortBy = value;
              });
            },
          ),
          const SizedBox(height: 14),
          if (results.isEmpty)
            const _EmptyCard()
          else
            ...List.generate(
              results.length,
                  (index) {
                final TransportRecommendationModel route =
                results[index];

                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child: _ResultCard(
                    route: route,
                    isBest:
                    index == 0 && sortBy == 'Recommended',
                    onDetails: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              TransportationDetailsPage(
                                route: route,
                                originName: widget.originName,
                                destinationName:
                                widget.destinationName,
                                onSave: widget.onSave,
                              ),
                        ),
                      );
                    },
                    onSave: () async {
                      await widget.onSave(route);

                      if (!mounted) {
                        return;
                      }

                      ScaffoldMessenger.of(context)
                          .hideCurrentSnackBar();

                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Route saved successfully.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DestinationCard extends StatelessWidget {
  final String originName;
  final String destinationName;

  const _DestinationCard({
    required this.originName,
    required this.destinationName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        14,
        13,
        11,
        13,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          15,
        ),
        border: Border.all(
          color: const Color(0xFFE4EBF4),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B000000),
            blurRadius: 12,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F6FF),
              borderRadius: BorderRadius.circular(
                10,
              ),
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: TransportModuleColors.primaryBlue,
              size: 22,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  destinationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF172B4D),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'from $originName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6C7C93),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 32,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F6FD),
              borderRadius: BorderRadius.circular(
                16,
              ),
            ),
            child: TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                ),
              ),
              child: const Text(
                'Change',
                style: TextStyle(
                  color:
                  TransportModuleColors.primaryBlue,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortCard extends StatelessWidget {
  final String value;
  final ValueChanged<String?> onChanged;

  const _SortCard({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          11,
        ),
        border: Border.all(
          color: const Color(0xFFE3EAF4),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: TransportModuleColors.primaryBlue,
            size: 22,
          ),
          style: const TextStyle(
            color: Color(0xFF44546A),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          items: const [
            DropdownMenuItem(
              value: 'Recommended',
              child: Text(
                'Sort by: Recommended',
              ),
            ),
            DropdownMenuItem(
              value: 'Fastest',
              child: Text(
                'Sort by: Fastest',
              ),
            ),
            DropdownMenuItem(
              value: 'Lowest Cost',
              child: Text(
                'Sort by: Lowest Cost',
              ),
            ),
            DropdownMenuItem(
              value: 'Shortest Distance',
              child: Text(
                'Sort by: Shortest Distance',
              ),
            ),
            DropdownMenuItem(
              value: 'Least Transfer',
              child: Text(
                'Sort by: Least Transfer',
              ),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final TransportRecommendationModel route;
  final bool isBest;
  final VoidCallback onDetails;
  final Future<void> Function() onSave;

  const _ResultCard({
    required this.route,
    required this.isBest,
    required this.onDetails,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        13,
        13,
        10,
        11,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          15,
        ),
        border: Border.all(
          color: isBest
              ? const Color(0xFF9FC8FF)
              : const Color(0xFFE3EAF3),
          width: isBest ? 1.3 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B000000),
            blurRadius: 11,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _modeColor,
              borderRadius: BorderRadius.circular(
                11,
              ),
            ),
            child: Icon(
              _modeIcon,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _routeTitle,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),
                    if (isBest) ...[
                      const SizedBox(width: 6),
                      const Text(
                        '(Best for you)',
                        style: TextStyle(
                          color: Color(0xFF24A55A),
                          fontSize: 10,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MetricValue(
                        value:
                        route.formattedDuration,
                      ),
                    ),
                    Expanded(
                      child: _MetricValue(
                        value: route.formattedCost,
                      ),
                    ),
                    Expanded(
                      child: _MetricValue(
                        value:
                        route.formattedDistance,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _transferText,
                  style: const TextStyle(
                    color:
                    TransportModuleColors
                        .primaryBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  route.routeSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF5F6F84),
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment:
                  Alignment.centerRight,
                  child: SizedBox(
                    height: 34,
                    child: OutlinedButton(
                      onPressed: onDetails,
                      style:
                      OutlinedButton.styleFrom(
                        foregroundColor:
                        TransportModuleColors
                            .primaryBlue,
                        side: const BorderSide(
                          color: Color(0xFF7FB4FF),
                        ),
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            11,
                          ),
                        ),
                      ),
                      child: const Text(
                        'View Details',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          if (isBest)
            Container(
              width: 31,
              height: 39,
              decoration: const BoxDecoration(
                color: Color(0xFFFFA400),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(
                    8,
                  ),
                  bottomRight: Radius.circular(
                    8,
                  ),
                ),
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Colors.white,
                size: 21,
              ),
            )
          else
            IconButton(
              onPressed: onDetails,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              icon: const Icon(
                Icons.chevron_right_rounded,
                color:
                TransportModuleColors.primaryBlue,
                size: 23,
              ),
            ),
        ],
      ),
    );
  }

  String get _routeTitle {
    if (route.mode ==
        TransportRecommendationMode.walking) {
      return 'Walking';
    }

    if (route.mode ==
        TransportRecommendationMode.cycling) {
      return 'Cycling';
    }

    final List<String> buses = route.segments
        .where(
          (segment) =>
      segment.type ==
          TransportJourneySegmentType
              .publicTransport,
    )
        .map(
          (segment) => segment.serviceNumber,
    )
        .whereType<String>()
        .where(
          (number) => number.trim().isNotEmpty,
    )
        .toList();

    if (buses.isEmpty) {
      return 'Bus';
    }

    if (buses.length == 1) {
      return 'Bus ${buses.first}';
    }

    return 'Bus ${buses.join(' → ')}';
  }

  String get _transferText {
    if (route.mode !=
        TransportRecommendationMode
            .publicTransport) {
      return 'No Transfer';
    }

    if (route.transferCount == 0) {
      return 'No Transfer';
    }

    if (route.transferCount == 1) {
      return '1 Transfer';
    }

    return '${route.transferCount} Transfers';
  }

  Color get _modeColor {
    switch (route.mode) {
      case TransportRecommendationMode
          .publicTransport:
        return const Color(0xFF1269E8);

      case TransportRecommendationMode.walking:
        return const Color(0xFFFFA31A);

      case TransportRecommendationMode.cycling:
        return const Color(0xFF2AAA59);
    }
  }

  IconData get _modeIcon {
    switch (route.mode) {
      case TransportRecommendationMode
          .publicTransport:
        return Icons.directions_bus_rounded;

      case TransportRecommendationMode.walking:
        return Icons.directions_walk_rounded;

      case TransportRecommendationMode.cycling:
        return Icons.directions_bike_rounded;
    }
  }
}

class _MetricValue extends StatelessWidget {
  final String value;

  const _MetricValue({
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Color(0xFF213B70),
        fontSize: 12,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(
        26,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          15,
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.route_outlined,
            color: Color(0xFF8A99AD),
            size: 38,
          ),
          SizedBox(height: 9),
          Text(
            'No recommendation results found.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF718096),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}