import 'package:flutter/material.dart';

import '../controllers/transport_recommendation_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_recommendation_card.dart';

class TransportRecommendationWidget extends StatelessWidget {
  final TransportRecommendationController controller;

  final String originName;
  final String destinationName;

  final VoidCallback onRetry;
  final VoidCallback onSwap;
  final VoidCallback onViewAll;

  final ValueChanged<TransportRecommendationModel> onOpenDetails;

  final Future<void> Function(
      TransportRecommendationModel,
      ) onSave;

  const TransportRecommendationWidget({
    super.key,
    required this.controller,
    required this.originName,
    required this.destinationName,
    required this.onRetry,
    required this.onSwap,
    required this.onViewAll,
    required this.onOpenDetails,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final List<TransportRecommendationModel> featured =
        controller.featuredResults;

    final List<TransportRecommendationModel> all =
        controller.filteredResults;

    final TransportRecommendationModel? selectedRecommendation =
        controller.bestForSelectedFilter;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        14,
        0,
        14,
        30,
      ),
      children: [
        const _Hero(),
        Transform.translate(
          offset: const Offset(
            0,
            -24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LocationCard(
                originName: originName,
                destinationName: destinationName,
                onSwap: onSwap,
              ),
              const SizedBox(
                height: 18,
              ),
              _FilterSelector(
                controller: controller,
              ),
              const SizedBox(
                height: 18,
              ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recommended',
                      style: TextStyle(
                        color: TransportModuleColors.darkText,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (!controller.isLoading &&
                      all.length > featured.length)
                    TextButton(
                      onPressed: onViewAll,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'View All (${all.length})',
                        style: const TextStyle(
                          color:
                          TransportModuleColors.brightBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(
                height: 8,
              ),
              if (controller.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 55,
                  ),
                  child: Center(
                    child: CircularProgressIndicator(
                      color:
                      TransportModuleColors.brightBlue,
                    ),
                  ),
                )
              else if (controller.errorMessage != null)
                _MessageCard(
                  message: controller.errorMessage!,
                  buttonText: 'Try Again',
                  onPressed: onRetry,
                )
              else if (featured.isEmpty)
                  const _MessageCard(
                    message:
                    'No route is available for this travel mode.',
                  )
                else ...[
                    ...featured.map(
                          (route) => Padding(
                        padding: const EdgeInsets.only(
                          bottom: 10,
                        ),
                        child: TransportRecommendationCard(
                          recommendation: route,
                          isBest:
                          controller.bestOverall?.id ==
                              route.id,
                          onTap: () {
                            onOpenDetails(
                              route,
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed:
                        selectedRecommendation == null
                            ? null
                            : () async {
                          await onSave(
                            selectedRecommendation,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor:
                          TransportModuleColors
                              .brightBlue,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                          TransportModuleColors
                              .borderGrey,
                          disabledForegroundColor:
                          TransportModuleColors
                              .greyText,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              24,
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Save Recommendation',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 165,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(
            22,
          ),
        ),
        child: Container(
          color: const Color(
            0xFFEAF4FF,
          ),
          child: Image.asset(
            'assets/images/transport/transport_recommend_banner.png',
            width: double.infinity,
            height: 165,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            errorBuilder: (
                _,
                __,
                ___,
                ) {
              return Container(
                color: const Color(
                  0xFFEAF4FF,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  final String originName;
  final String destinationName;
  final VoidCallback onSwap;

  const _LocationCard({
    required this.originName,
    required this.destinationName,
    required this.onSwap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        13,
        8,
        10,
        8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          26,
        ),
        border: Border.all(
          color: TransportModuleColors.borderGrey,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(
              0x0A000000,
            ),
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
          Expanded(
            child: Column(
              children: [
                _LocationRow(
                  label: 'From',
                  value: originName,
                  color:
                  TransportModuleColors.brightBlue,
                ),
                const Divider(
                  height: 1,
                  indent: 43,
                  color:
                  TransportModuleColors.borderGrey,
                ),
                _LocationRow(
                  label: 'To',
                  value: destinationName,
                  color:
                  TransportModuleColors.busColor,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onSwap,
            icon: const Icon(
              Icons.swap_vert_rounded,
              color:
              TransportModuleColors.brightBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _LocationRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 57,
      child: Row(
        children: [
          Icon(
            Icons.location_on_rounded,
            color: color,
            size: 22,
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Column(
              mainAxisAlignment:
              MainAxisAlignment.center,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color:
                    TransportModuleColors
                        .greyText,
                    fontSize: 8.5,
                  ),
                ),
                const SizedBox(
                  height: 2,
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    color:
                    TransportModuleColors
                        .darkText,
                    fontSize: 11.5,
                    fontWeight:
                    FontWeight.w800,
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

class _FilterSelector extends StatelessWidget {
  final TransportRecommendationController controller;

  const _FilterSelector({
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    const options = [
      (
      TransportRecommendationFilter.all,
      'All Modes',
      Icons.grid_view_rounded,
      ),
      (
      TransportRecommendationFilter
          .publicTransport,
      'Public Transport',
      Icons.directions_bus_rounded,
      ),
      (
      TransportRecommendationFilter.walking,
      'Walking',
      Icons.directions_walk_rounded,
      ),
      (
      TransportRecommendationFilter.cycling,
      'Cycling',
      Icons.directions_bike_rounded,
      ),
    ];

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Text(
          'Travel Mode Preference',
          style: TextStyle(
            color:
            TransportModuleColors.darkText,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(
          height: 8,
        ),
        SingleChildScrollView(
          scrollDirection:
          Axis.horizontal,
          child: Row(
            children: options.map(
                  (option) {
                final bool selected =
                    controller.selectedFilter ==
                        option.$1;

                return Padding(
                  padding:
                  const EdgeInsets.only(
                    right: 7,
                  ),
                  child: ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) {
                      controller.setFilter(
                        option.$1,
                      );
                    },
                    avatar: Icon(
                      option.$3,
                      size: 14,
                      color: selected
                          ? Colors.white
                          : TransportModuleColors
                          .brightBlue,
                    ),
                    label: Text(
                      option.$2,
                    ),
                    labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : TransportModuleColors
                          .brightBlue,
                      fontSize: 9,
                      fontWeight:
                      FontWeight.w700,
                    ),
                    selectedColor:
                    TransportModuleColors
                        .brightBlue,
                    backgroundColor:
                    Colors.white,
                    side: BorderSide(
                      color: selected
                          ? TransportModuleColors
                          .brightBlue
                          : TransportModuleColors
                          .borderGrey,
                    ),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        18,
                      ),
                    ),
                  ),
                );
              },
            ).toList(),
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  final String message;
  final String? buttonText;
  final VoidCallback? onPressed;

  const _MessageCard({
    required this.message,
    this.buttonText,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(
        22,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        border: Border.all(
          color:
          TransportModuleColors.borderGrey,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.route_outlined,
            color:
            TransportModuleColors.greyText,
            size: 34,
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color:
              TransportModuleColors.greyText,
              fontSize: 10,
            ),
          ),
          if (buttonText != null &&
              onPressed != null) ...[
            const SizedBox(
              height: 8,
            ),
            TextButton(
              onPressed: onPressed,
              child: Text(
                buttonText!,
              ),
            ),
          ],
        ],
      ),
    );
  }
}