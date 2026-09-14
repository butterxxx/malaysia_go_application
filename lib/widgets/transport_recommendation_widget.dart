import 'package:flutter/material.dart';

import '../controllers/transport_recommendation_controller.dart';
import '../models/transport_location_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_recommendation_card.dart';

class TransportRecommendationWidget extends StatelessWidget {
  final TransportRecommendationController controller;

  final String originName;
  final String destinationName;

  final VoidCallback onRetry;
  final VoidCallback onSwap;
  final ValueChanged<TransportLocationModel> onOriginSelected;
  final ValueChanged<TransportLocationModel> onDestinationSelected;
  final Future<void> Function() onOriginSubmitted;
  final Future<void> Function() onDestinationSubmitted;
  final VoidCallback onViewAll;

  final ValueChanged<TransportRecommendationModel> onOpenDetails;

  final Future<void> Function(TransportRecommendationModel) onSave;

  const TransportRecommendationWidget({
    super.key,
    required this.controller,
    required this.originName,
    required this.destinationName,
    required this.onRetry,
    required this.onSwap,
    required this.onOriginSelected,
    required this.onDestinationSelected,
    required this.onOriginSubmitted,
    required this.onDestinationSubmitted,
    required this.onViewAll,
    required this.onOpenDetails,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final List<TransportRecommendationModel> featured =
        controller.featuredResults;

    final List<TransportRecommendationModel> all = controller.filteredResults;

    final TransportRecommendationModel? selectedRecommendation =
        controller.bestForSelectedFilter;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 30),
      children: [
        const _Hero(),
        Transform.translate(
          offset: const Offset(0, -24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LocationCard(
                controller: controller,
                originName: originName,
                destinationName: destinationName,
                onSwap: onSwap,
                onOriginSelected: onOriginSelected,
                onDestinationSelected: onDestinationSelected,
                onOriginSubmitted: onOriginSubmitted,
                onDestinationSubmitted: onDestinationSubmitted,
              ),
              const SizedBox(height: 18),
              _FilterSelector(controller: controller),
              const SizedBox(height: 18),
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
                  if (!controller.isLoading && all.length > featured.length)
                    TextButton(
                      onPressed: onViewAll,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'View All (${all.length})',
                        style: const TextStyle(
                          color: TransportModuleColors.brightBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (controller.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 55),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: TransportModuleColors.brightBlue,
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
                  message: 'No route is available for this travel mode.',
                )
              else ...[
                ...featured.map(
                  (route) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TransportRecommendationCard(
                      recommendation: route,
                      isBest: controller.bestOverall?.id == route.id,
                      onTap: () {
                        onOpenDetails(route);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: selectedRecommendation == null
                        ? null
                        : () async {
                            await onSave(selectedRecommendation);
                          },
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: TransportModuleColors.brightBlue,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: TransportModuleColors.borderGrey,
                      disabledForegroundColor: TransportModuleColors.greyText,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    icon: const Icon(Icons.bookmark_border_rounded, size: 18),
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
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        child: Container(
          color: const Color(0xFFEAF4FF),
          child: Image.asset(
            'assets/images/transport/transport_recommend_banner.png',
            width: double.infinity,
            height: 165,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            errorBuilder: (_, __, ___) {
              return Container(color: const Color(0xFFEAF4FF));
            },
          ),
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  final TransportRecommendationController controller;
  final String originName;
  final String destinationName;
  final VoidCallback onSwap;

  final ValueChanged<TransportLocationModel> onOriginSelected;
  final ValueChanged<TransportLocationModel> onDestinationSelected;

  final Future<void> Function() onOriginSubmitted;
  final Future<void> Function() onDestinationSubmitted;

  const _LocationCard({
    required this.controller,
    required this.originName,
    required this.destinationName,
    required this.onSwap,
    required this.onOriginSelected,
    required this.onDestinationSelected,
    required this.onOriginSubmitted,
    required this.onDestinationSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 8, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: TransportModuleColors.borderGrey),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _EditableLocationRow(
                      label: 'From',
                      controller: controller.originSearchController,
                      focusNode: controller.originFocusNode,
                      color: TransportModuleColors.brightBlue,
                      isSearching: controller.isSearchingOrigin,
                      isResolving: controller.isResolvingOrigin,
                      onChanged: controller.onOriginChanged,
                      onSubmitted: onOriginSubmitted,
                    ),
                    if (controller.originSuggestions.isNotEmpty)
                      _LocationSuggestionList(
                        suggestions: controller.originSuggestions,
                        onSelected: onOriginSelected,
                      ),
                    const Divider(
                      height: 1,
                      indent: 43,
                      color: TransportModuleColors.borderGrey,
                    ),
                    _EditableLocationRow(
                      label: 'To',
                      controller: controller.destinationSearchController,
                      focusNode: controller.destinationFocusNode,
                      color: TransportModuleColors.busColor,
                      isSearching: controller.isSearchingDestination,
                      isResolving: controller.isResolvingDestination,
                      onChanged: controller.onDestinationChanged,
                      onSubmitted: onDestinationSubmitted,
                    ),
                    if (controller.destinationSuggestions.isNotEmpty)
                      _LocationSuggestionList(
                        suggestions: controller.destinationSuggestions,
                        onSelected: onDestinationSelected,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 33),
                child: IconButton(
                  onPressed: controller.isLoading ? null : onSwap,
                  icon: const Icon(
                    Icons.swap_vert_rounded,
                    color: TransportModuleColors.brightBlue,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditableLocationRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final Color color;
  final bool isSearching;
  final bool isResolving;
  final ValueChanged<String> onChanged;
  final Future<void> Function() onSubmitted;

  const _EditableLocationRow({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.color,
    required this.isSearching,
    required this.isResolving,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 57,
      ),
      child: Row(
        children: [
          Icon(Icons.location_on_rounded, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: TransportModuleColors.greyText,
                      fontSize: 8.5,
                    ),
                  ),
                  const SizedBox(height: 1),
                  TextField(
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.search,
                    onChanged: onChanged,
                    onSubmitted: (_) {
                      onSubmitted();
                    },
                    style: const TextStyle(
                      color: TransportModuleColors.darkText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      suffixIconConstraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      suffixIcon: isSearching || isResolving
                          ? const Padding(
                              padding: EdgeInsets.all(6),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: TransportModuleColors.brightBlue,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.edit_rounded,
                              size: 15,
                              color: TransportModuleColors.greyText,
                            ),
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

class _LocationSuggestionList extends StatelessWidget {
  final List<TransportLocationModel> suggestions;
  final ValueChanged<TransportLocationModel> onSelected;

  const _LocationSuggestionList({
    required this.suggestions,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(32, 2, 4, 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TransportModuleColors.borderGrey),
      ),
      child: Column(
        children: suggestions.map((TransportLocationModel location) {
          return InkWell(
            onTap: () {
              onSelected(location);
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 17,
                    color: TransportModuleColors.brightBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      location.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportModuleColors.darkText,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _FilterSelector extends StatelessWidget {
  final TransportRecommendationController controller;

  const _FilterSelector({required this.controller});

  @override
  Widget build(BuildContext context) {
    const options = [
      (TransportRecommendationFilter.all, 'All Modes', Icons.grid_view_rounded),
      (
        TransportRecommendationFilter.publicTransport,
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Travel Mode Preference',
          style: TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: options.map((option) {
              final bool selected = controller.selectedFilter == option.$1;

              return Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) {
                    controller.setFilter(option.$1);
                  },
                  avatar: Icon(
                    option.$3,
                    size: 14,
                    color: selected
                        ? Colors.white
                        : TransportModuleColors.brightBlue,
                  ),
                  label: Text(option.$2),
                  labelStyle: TextStyle(
                    color: selected
                        ? Colors.white
                        : TransportModuleColors.brightBlue,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedColor: TransportModuleColors.brightBlue,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected
                        ? TransportModuleColors.brightBlue
                        : TransportModuleColors.borderGrey,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              );
            }).toList(),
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

  const _MessageCard({required this.message, this.buttonText, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TransportModuleColors.borderGrey),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.route_outlined,
            color: TransportModuleColors.greyText,
            size: 34,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TransportModuleColors.greyText,
              fontSize: 10,
            ),
          ),
          if (buttonText != null && onPressed != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onPressed, child: Text(buttonText!)),
          ],
        ],
      ),
    );
  }
}
