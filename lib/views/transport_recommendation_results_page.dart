import 'package:flutter/material.dart';

import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_recommendation_card.dart';
import 'transportation_details_page.dart';

class TransportRecommendationResultsPage extends StatefulWidget {
  final String originName;
  final String destinationName;

  final double originLatitude;
  final double originLongitude;
  final double destinationLatitude;
  final double destinationLongitude;

  final List<TransportRecommendationModel> recommendations;

  final Future<void> Function(TransportRecommendationModel) onSave;

  const TransportRecommendationResultsPage({
    super.key,
    required this.originName,
    required this.destinationName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationLatitude,
    required this.destinationLongitude,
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
    List<TransportRecommendationModel>.from(widget.recommendations);

    switch (sortBy) {
      case 'Fastest':
        result.sort(
              (a, b) => a.totalDurationMinutes.compareTo(b.totalDurationMinutes),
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
        result.sort((a, b) => a.totalDistanceKm.compareTo(b.totalDistanceKm));
        break;

      case 'Least Transfer':
        result.sort((a, b) => a.transferCount.compareTo(b.transferCount));
        break;

      default:
        result.sort((a, b) => a.rankingScore.compareTo(b.rankingScore));
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final List<TransportRecommendationModel> results = sortedResults;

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
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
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
            ...List.generate(results.length, (index) {
              final TransportRecommendationModel route = results[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TransportRecommendationCard(
                  recommendation: route,
                  isBest: index == 0 && sortBy == 'Recommended',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TransportationDetailsPage(
                          route: route,
                          originName: widget.originName,
                          destinationName: widget.destinationName,
                          originLatitude: widget.originLatitude,
                          originLongitude: widget.originLongitude,
                          destinationLatitude: widget.destinationLatitude,
                          destinationLongitude: widget.destinationLongitude,
                          onSave: widget.onSave,
                          saveFeedbackHandledExternally: true,
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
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
      padding: const EdgeInsets.fromLTRB(14, 13, 11, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE4EBF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B000000),
            blurRadius: 12,
            offset: Offset(0, 4),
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
              borderRadius: BorderRadius.circular(10),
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
              crossAxisAlignment: CrossAxisAlignment.start,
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
              borderRadius: BorderRadius.circular(16),
            ),
            child: TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text(
                'Change',
                style: TextStyle(
                  color: TransportModuleColors.primaryBlue,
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

  const _SortCard({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE3EAF4)),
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
              child: Text('Sort by: Recommended'),
            ),
            DropdownMenuItem(value: 'Fastest', child: Text('Sort by: Fastest')),
            DropdownMenuItem(
              value: 'Lowest Cost',
              child: Text('Sort by: Lowest Cost'),
            ),
            DropdownMenuItem(
              value: 'Shortest Distance',
              child: Text('Sort by: Shortest Distance'),
            ),
            DropdownMenuItem(
              value: 'Least Transfer',
              child: Text('Sort by: Least Transfer'),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Column(
        children: [
          Icon(Icons.route_outlined, color: Color(0xFF8A99AD), size: 38),
          SizedBox(height: 9),
          Text(
            'No recommendation results found.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF718096), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
