import 'package:flutter/material.dart';

import '../controllers/transport_multi_destination_controller.dart';
import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import 'transport_multi_destination_map_widget.dart';

class TransportMultiDestinationWidget extends StatelessWidget {
  final TransportMultiDestinationController controller;

  final VoidCallback onOptimise;

  final VoidCallback onEditPlan;

  final Future<void> Function(
    int legIndex,
    TransportRecommendationModel recommendation,
  )
  onSelectRecommendation;

  const TransportMultiDestinationWidget({
    super.key,
    required this.controller,
    required this.onOptimise,
    required this.onEditPlan,
    required this.onSelectRecommendation,
  });

  @override
  Widget build(BuildContext context) {
    final TransportMultiDestinationPlan? plan = controller.plan;

    if (plan == null) {
      return _buildPlanner(context);
    }

    return _buildOverview(context, plan);
  }

  Widget _buildPlanner(BuildContext context) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        const Text(
          'Smart Multi-Destination',
          style: TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Select multiple attractions and the system will arrange them into an efficient travel sequence.',
          style: TextStyle(
            color: TransportModuleColors.greyText,
            fontSize: 12,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),

        _LocationSearchField(
          label: 'Starting Point',
          hintText: 'Enter starting point',
          icon: Icons.trip_origin_rounded,
          iconColor: const Color(0xFF22A85A),
          controller: controller.originTextController,
          focusNode: controller.originFocusNode,
          suggestions: controller.originSuggestions,
          onChanged: (value) {
            controller.searchOrigin(value);
          },
          onSelected: (location) {
            controller.setOrigin(location);
          },
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            const Expanded(
              child: Text(
                'Destinations',
                style: TextStyle(
                  color: TransportModuleColors.darkText,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${controller.destinations.length}/5',
              style: const TextStyle(
                color: TransportModuleColors.greyText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        ...List<Widget>.generate(controller.destinations.length, (int index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _DestinationSearchField(
              index: index,
              controller: controller.destinationTextControllers[index],
              focusNode: controller.destinationFocusNodes[index],
              suggestions: controller.destinationSuggestions[index] ?? const [],
              canRemove: controller.canRemoveDestination,
              onChanged: (value) {
                controller.searchDestination(index, value);
              },
              onSelected: (location) {
                controller.setDestination(index, location);
              },
              onRemove: () {
                controller.removeDestination(index);
              },
            ),
          );
        }),

        if (controller.canAddDestination)
          OutlinedButton.icon(
            onPressed: controller.addDestination,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Destination'),
            style: OutlinedButton.styleFrom(
              foregroundColor: TransportModuleColors.brightBlue,
              side: const BorderSide(color: TransportModuleColors.brightBlue),
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),

        if (controller.errorMessage != null) ...[
          const SizedBox(height: 14),
          _ErrorBox(message: controller.errorMessage!),
        ],

        const SizedBox(height: 22),

        SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: controller.isPlanning ? null : onOptimise,
            style: ElevatedButton.styleFrom(
              backgroundColor: TransportModuleColors.brightBlue,
              foregroundColor: Colors.white,
              disabledBackgroundColor: TransportModuleColors.brightBlue
                  .withValues(alpha: 0.5),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: controller.isPlanning
                ? const SizedBox(
                    width: 23,
                    height: 23,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 19),
                      SizedBox(width: 8),
                      Text(
                        'Optimise Route',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverview(
    BuildContext context,
    TransportMultiDestinationPlan plan,
  ) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Optimised Route',
                    style: TextStyle(
                      color: TransportModuleColors.darkText,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Best order for your trip',
                    style: TextStyle(
                      color: TransportModuleColors.greyText,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onEditPlan,
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('Edit'),
            ),
          ],
        ),

        const SizedBox(height: 14),

        _OverviewStatistics(plan: plan),

        const SizedBox(height: 14),

        Container(
          height: 300,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: TransportModuleColors.borderGrey),
          ),
          child: TransportMultiDestinationMapWidget(plan: plan),
        ),

        const SizedBox(height: 20),

        Row(
          children: [
            const Expanded(
              child: Text(
                'Route Details',
                style: TextStyle(
                  color: TransportModuleColors.darkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${plan.destinationCount} destinations',
                style: const TextStyle(
                  color: TransportModuleColors.brightBlue,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 5),

        const Text(
          'Travel time excludes time spent at each attraction.',
          style: TextStyle(
            color: TransportModuleColors.greyText,
            fontSize: 10.5,
          ),
        ),

        const SizedBox(height: 15),

        _StartPlace(name: plan.origin.name),

        ...List<Widget>.generate(plan.legs.length, (int index) {
          final TransportMultiDestinationLeg leg = plan.legs[index];

          return Column(
            children: [
              _LegCard(
                leg: leg,
                isUpdating: controller.updatingLegIndex == index,
                onTap: () {
                  _showRecommendationOptions(context, leg);
                },
              ),
              _DestinationPlace(number: index + 1, name: leg.to.name),
            ],
          );
        }),

        if (controller.errorMessage != null) ...[
          const SizedBox(height: 14),
          _ErrorBox(message: controller.errorMessage!),
        ],

        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F9FC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: TransportModuleColors.brightBlue,
                size: 18,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Tap any transport card to compare other available transportation options for that route.',
                  style: TextStyle(
                    color: TransportModuleColors.greyText,
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showRecommendationOptions(
    BuildContext context,
    TransportMultiDestinationLeg leg,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DEE8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transportation Options',
                        style: TextStyle(
                          color: TransportModuleColors.darkText,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${leg.from.name} → ${leg.to.name}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: TransportModuleColors.greyText,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${leg.recommendations.length} options available',
                        style: const TextStyle(
                          color: TransportModuleColors.brightBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1),

                Flexible(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 30),
                    itemCount: leg.recommendations.length,
                    separatorBuilder: (context, index) {
                      return const SizedBox(height: 10);
                    },
                    itemBuilder: (context, index) {
                      final TransportRecommendationModel recommendation =
                          leg.recommendations[index];

                      final bool selected =
                          leg.selectedRecommendation.id == recommendation.id;

                      return _RecommendationOption(
                        recommendation: recommendation,
                        recommended: index == 0,
                        selected: selected,
                        onTap: () async {
                          Navigator.pop(sheetContext);

                          await onSelectRecommendation(
                            leg.index,
                            recommendation,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LocationSearchField extends StatelessWidget {
  final String label;

  final String hintText;

  final IconData icon;

  final Color iconColor;

  final TextEditingController controller;

  final FocusNode focusNode;

  final List<TransportLocationModel> suggestions;

  final ValueChanged<String> onChanged;

  final ValueChanged<TransportLocationModel> onSelected;

  const _LocationSearchField({
    required this.label,
    required this.hintText,
    required this.icon,
    required this.iconColor,
    required this.controller,
    required this.focusNode,
    required this.suggestions,
    required this.onChanged,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 7),

        TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              color: TransportModuleColors.greyText,
              fontSize: 12,
            ),
            prefixIcon: Icon(icon, color: iconColor),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(
                color: TransportModuleColors.borderGrey,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(
                color: TransportModuleColors.brightBlue,
                width: 1.5,
              ),
            ),
          ),
        ),

        if (suggestions.isNotEmpty)
          _SuggestionList(suggestions: suggestions, onSelected: onSelected),
      ],
    );
  }
}

class _DestinationSearchField extends StatelessWidget {
  final int index;

  final TextEditingController controller;

  final FocusNode focusNode;

  final List<TransportLocationModel> suggestions;

  final bool canRemove;

  final ValueChanged<String> onChanged;

  final ValueChanged<TransportLocationModel> onSelected;

  final VoidCallback onRemove;

  const _DestinationSearchField({
    required this.index,
    required this.controller,
    required this.focusNode,
    required this.suggestions,
    required this.canRemove,
    required this.onChanged,
    required this.onSelected,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Destination ${index + 1}',
          style: const TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 7),

        TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Search attraction',
            hintStyle: const TextStyle(
              color: TransportModuleColors.greyText,
              fontSize: 12,
            ),
            prefixIcon: Container(
              width: 48,
              alignment: Alignment.center,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: TransportModuleColors.brightBlue,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            suffixIcon: canRemove
                ? IconButton(
                    onPressed: onRemove,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: TransportModuleColors.greyText,
                      size: 20,
                    ),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(
                color: TransportModuleColors.borderGrey,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(
                color: TransportModuleColors.brightBlue,
                width: 1.5,
              ),
            ),
          ),
        ),

        if (suggestions.isNotEmpty)
          _SuggestionList(suggestions: suggestions, onSelected: onSelected),
      ],
    );
  }
}

class _SuggestionList extends StatelessWidget {
  final List<TransportLocationModel> suggestions;

  final ValueChanged<TransportLocationModel> onSelected;

  const _SuggestionList({required this.suggestions, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: TransportModuleColors.borderGrey),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: suggestions.take(6).map((TransportLocationModel location) {
          return ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: const Icon(
              Icons.location_on_outlined,
              color: TransportModuleColors.brightBlue,
              size: 20,
            ),
            title: Text(
              location.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TransportModuleColors.darkText,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () {
              FocusScope.of(context).unfocus();

              onSelected(location);
            },
          );
        }).toList(),
      ),
    );
  }
}

class _OverviewStatistics extends StatelessWidget {
  final TransportMultiDestinationPlan plan;

  const _OverviewStatistics({required this.plan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TransportModuleColors.borderGrey),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatisticItem(
              value: '${plan.destinationCount}',
              label: 'Destinations',
            ),
          ),

          _VerticalDivider(),

          Expanded(
            child: _StatisticItem(
              value: _formatDistance(plan.totalDistanceKm),
              label: 'Total Distance',
            ),
          ),

          _VerticalDivider(),

          Expanded(
            child: _StatisticItem(
              value: formatTransportDuration(plan.totalTravelMinutes),
              label: 'Travel Time',
            ),
          ),

          _VerticalDivider(),

          Expanded(
            child: _StatisticItem(
              value: _formatTotalCost(plan.totalEstimatedCost),
              label: 'Total Cost',
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 33,
      color: TransportModuleColors.borderGrey,
    );
  }
}

class _StatisticItem extends StatelessWidget {
  final String value;

  final String label;

  const _StatisticItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TransportModuleColors.brightBlue,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TransportModuleColors.greyText,
              fontSize: 8.2,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _StartPlace extends StatelessWidget {
  final String name;

  const _StartPlace({required this.name});

  @override
  Widget build(BuildContext context) {
    return _PlaceRow(
      badge: const Icon(Icons.trip_origin, size: 14, color: Colors.white),
      badgeColor: const Color(0xFF22A85A),
      label: 'START',
      name: name,
    );
  }
}

class _DestinationPlace extends StatelessWidget {
  final int number;

  final String name;

  const _DestinationPlace({required this.number, required this.name});

  @override
  Widget build(BuildContext context) {
    return _PlaceRow(
      badge: Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
      badgeColor: TransportModuleColors.brightBlue,
      label: 'DESTINATION $number',
      name: name,
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final Widget badge;

  final Color badgeColor;

  final String label;

  final String name;

  const _PlaceRow({
    required this.badge,
    required this.badgeColor,
    required this.label,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
            child: badge,
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: TransportModuleColors.greyText,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: TransportModuleColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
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

class _LegCard extends StatelessWidget {
  final TransportMultiDestinationLeg leg;

  final bool isUpdating;

  final VoidCallback onTap;

  const _LegCard({
    required this.leg,
    required this.isUpdating,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final TransportRecommendationModel recommendation =
        leg.selectedRecommendation;

    return Container(
      margin: const EdgeInsets.only(left: 15),
      padding: const EdgeInsets.only(left: 30),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xFFDCE4F0), width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 7, 0, 7),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: isUpdating ? null : onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: leg.isUsingBest
                      ? TransportModuleColors.brightBlue
                      : TransportModuleColors.borderGrey,
                  width: leg.isUsingBest ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _modeBackground(recommendation),
                      shape: BoxShape.circle,
                    ),
                    child: isUpdating
                        ? SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _modeColor(recommendation),
                            ),
                          )
                        : Icon(
                            _modeIcon(recommendation),
                            color: _modeColor(recommendation),
                            size: 22,
                          ),
                  ),

                  const SizedBox(width: 11),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _transportName(recommendation),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: TransportModuleColors.darkText,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),

                            if (leg.isUsingBest)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF3FF),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'BEST',
                                  style: TextStyle(
                                    color: TransportModuleColors.brightBlue,
                                    fontSize: 7.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 5),

                        Text(
                          '${recommendation.formattedDuration} · '
                          '${_recommendationCost(recommendation)} · '
                          '${recommendation.formattedDistance}',
                          style: const TextStyle(
                            color: TransportModuleColors.darkText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          recommendation.routeSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: TransportModuleColors.greyText,
                            fontSize: 9.5,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Row(
                          children: [
                            const Icon(
                              Icons.compare_arrows_rounded,
                              size: 13,
                              color: TransportModuleColors.brightBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${leg.recommendations.length} options available',
                              style: const TextStyle(
                                color: TransportModuleColors.brightBlue,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 5),

                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: TransportModuleColors.brightBlue,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecommendationOption extends StatelessWidget {
  final TransportRecommendationModel recommendation;

  final bool recommended;

  final bool selected;

  final VoidCallback onTap;

  const _RecommendationOption({
    required this.recommendation,
    required this.recommended,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF1F7FF) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? TransportModuleColors.brightBlue
                  : TransportModuleColors.borderGrey,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 43,
                height: 43,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _modeBackground(recommendation),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _modeIcon(recommendation),
                  color: _modeColor(recommendation),
                  size: 22,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _transportName(recommendation),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: TransportModuleColors.darkText,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),

                        if (recommended)
                          Container(
                            margin: const EdgeInsets.only(left: 5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'RECOMMENDED',
                              style: TextStyle(
                                color: TransportModuleColors.brightBlue,
                                fontSize: 7,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Wrap(
                      spacing: 7,
                      runSpacing: 5,
                      children: [
                        _InfoChip(
                          icon: Icons.schedule_rounded,
                          text: recommendation.formattedDuration,
                        ),
                        _InfoChip(
                          icon: Icons.payments_outlined,
                          text: _recommendationCost(recommendation),
                        ),
                        _InfoChip(
                          icon: Icons.straighten_rounded,
                          text: recommendation.formattedDistance,
                        ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    Text(
                      recommendation.routeSummary,
                      style: const TextStyle(
                        color: TransportModuleColors.greyText,
                        fontSize: 9.5,
                        height: 1.35,
                      ),
                    ),

                    if (recommendation.transferCount > 0) ...[
                      const SizedBox(height: 5),
                      Text(
                        recommendation.transferCount == 1
                            ? '1 transfer'
                            : '${recommendation.transferCount} transfers',
                        style: const TextStyle(
                          color: TransportModuleColors.greyText,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (selected)
                const Padding(
                  padding: EdgeInsets.only(left: 6, top: 9),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: TransportModuleColors.brightBlue,
                    size: 21,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;

  final String text;

  const _InfoChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: TransportModuleColors.greyText),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: TransportModuleColors.darkText,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;

  const _ErrorBox({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.redAccent, fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}

String _transportName(TransportRecommendationModel recommendation) {
  if (recommendation.mode == TransportRecommendationMode.walking) {
    return 'Walking';
  }

  if (recommendation.mode == TransportRecommendationMode.cycling) {
    return 'LinkBike';
  }

  final List<String> services = [];

  for (final TransportJourneySegmentModel segment in recommendation.segments) {
    if (segment.type == TransportJourneySegmentType.cycling) {
      if (services.isEmpty || services.last != 'LinkBike') {
        services.add('LinkBike');
      }

      continue;
    }

    if (segment.type != TransportJourneySegmentType.publicTransport) {
      continue;
    }

    final String service = segment.serviceNumber?.trim() ?? '';

    final String label;

    if (service.toLowerCase() == 'ferry' ||
        segment.title.toLowerCase().contains('ferry')) {
      label = 'Ferry';
    } else if (service.isNotEmpty) {
      label = 'Bus $service';
    } else {
      label = segment.title;
    }

    if (services.isEmpty || services.last != label) {
      services.add(label);
    }
  }

  if (services.isEmpty) {
    return recommendation.title;
  }

  return services.join(' → ');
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

String _formatTotalCost(double? cost) {
  if (cost == null) {
    return 'RM --';
  }

  if (cost <= 0) {
    return 'Free';
  }

  return 'RM ${cost.toStringAsFixed(2)}';
}

String _formatDistance(double distanceKm) {
  if (distanceKm < 1) {
    return '${(distanceKm * 1000).round()} m';
  }

  return '${distanceKm.toStringAsFixed(1)} km';
}

IconData _modeIcon(TransportRecommendationModel recommendation) {
  if (recommendation.mode == TransportRecommendationMode.walking) {
    return Icons.directions_walk_rounded;
  }

  if (recommendation.mode == TransportRecommendationMode.cycling) {
    return Icons.directions_bike_rounded;
  }

  final bool hasFerry = recommendation.segments.any((
    TransportJourneySegmentModel segment,
  ) {
    final String service = segment.serviceNumber?.toLowerCase() ?? '';

    return service == 'ferry' || segment.title.toLowerCase().contains('ferry');
  });

  if (hasFerry) {
    return Icons.directions_boat_rounded;
  }

  return Icons.directions_bus_rounded;
}

Color _modeColor(TransportRecommendationModel recommendation) {
  if (recommendation.mode == TransportRecommendationMode.walking) {
    return const Color(0xFFFF9800);
  }

  if (recommendation.mode == TransportRecommendationMode.cycling) {
    return const Color(0xFF22A85A);
  }

  final bool hasFerry = recommendation.segments.any((
    TransportJourneySegmentModel segment,
  ) {
    return segment.serviceNumber?.toLowerCase() == 'ferry' ||
        segment.title.toLowerCase().contains('ferry');
  });

  if (hasFerry) {
    return const Color(0xFF00A8C6);
  }

  return const Color(0xFF1677FF);
}

Color _modeBackground(TransportRecommendationModel recommendation) {
  if (recommendation.mode == TransportRecommendationMode.walking) {
    return const Color(0xFFFFF3E0);
  }

  if (recommendation.mode == TransportRecommendationMode.cycling) {
    return const Color(0xFFE8F7EE);
  }

  final bool hasFerry = recommendation.segments.any((
    TransportJourneySegmentModel segment,
  ) {
    return segment.serviceNumber?.toLowerCase() == 'ferry' ||
        segment.title.toLowerCase().contains('ferry');
  });

  if (hasFerry) {
    return const Color(0xFFE5F8FA);
  }

  return const Color(0xFFEAF3FF);
}
