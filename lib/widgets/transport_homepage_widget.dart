import 'package:flutter/material.dart';


import '../controllers/transport_home_controller.dart';
import '../models/transport_location_model.dart';
import '../utils/transport_module_colors.dart';

class TransportHeader extends StatelessWidget {
  final VoidCallback onBackTap;
  final VoidCallback onNotificationTap;

  const TransportHeader({
    super.key,
    required this.onBackTap,
    required this.onNotificationTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 275,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SizedBox(
              height: 165,
              child: Image.asset(
                'assets/images/transport/transport_header_bg.png',
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 18,
            child: SizedBox(
              width: 162,
              height: 198,
              child: Image.asset(
                'assets/images/transport/transporttiger.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomRight,
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 12,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 2,
              shadowColor: const Color(0x22000000),
              child: InkWell(
                onTap: onBackTap,
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: TransportModuleColors.primaryBlue,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 29,
            top: 67,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good morning,',
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 22,
                    height: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 7),
                Row(
                  children: [
                    Text(
                      'Traveler!',
                      style: TextStyle(
                        color: TransportModuleColors.primaryBlue,
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text('👋', style: TextStyle(fontSize: 24)),
                  ],
                ),
                SizedBox(height: 12),
                Text(
                  'Plan smart, travel better',
                  style: TextStyle(
                    color: Color(0xFF40577F),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 12,
            right: 15,
            child: InkWell(
              onTap: onNotificationTap,
              customBorder: const CircleBorder(),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: TransportModuleColors.primaryBlue,
                      size: 25,
                    ),
                    Positioned(
                      top: 7,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: TransportModuleColors.notificationRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TransportSearchLocationCard extends StatelessWidget {
  final TextEditingController controller;

  final FocusNode focusNode;

  final String location;

  final bool isDetectingLocation;

  final bool isSearchingSuggestions;

  final bool isResolvingDestination;

  final List<TransportLocationModel> suggestions;

  final ValueChanged<String> onDestinationChanged;

  final ValueChanged<TransportLocationModel> onSuggestionTap;

  final VoidCallback onSearch;

  final VoidCallback onClearSearch;

  final VoidCallback onLocationTap;

  const TransportSearchLocationCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.location,
    required this.isDetectingLocation,
    required this.isSearchingSuggestions,
    required this.isResolvingDestination,
    required this.suggestions,
    required this.onDestinationChanged,
    required this.onSuggestionTap,
    required this.onSearch,
    required this.onClearSearch,
    required this.onLocationTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.09),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    color: TransportModuleColors.primaryBlue,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      textInputAction: TextInputAction.search,
                      onChanged: onDestinationChanged,
                      onSubmitted: (_) {
                        onSearch();
                      },
                      style: const TextStyle(
                        color: TransportModuleColors.primaryBlue,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Where would you like to go?',
                        hintStyle: TextStyle(
                          color: TransportModuleColors.primaryBlue,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  if (isResolvingDestination)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: TransportModuleColors.brightBlue,
                      ),
                    )
                  else
                    InkWell(
                      onTap: () {
                        if (controller.text.isNotEmpty) {
                          onClearSearch();
                        } else {
                          focusNode.requestFocus();
                        }
                      },
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF2F5FA),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          controller.text.isNotEmpty
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          color: TransportModuleColors.primaryBlue,
                          size: 18,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (isSearchingSuggestions)
            const Padding(
              padding: EdgeInsets.fromLTRB(17, 0, 17, 10),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: TransportModuleColors.brightBlue,
                backgroundColor: Color(0xFFE8EDF6),
              ),
            ),

          if (suggestions.isNotEmpty)
            _SuggestionList(suggestions: suggestions, onTap: onSuggestionTap),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: Divider(
              height: 1,
              thickness: 1,
              color: Colors.grey.shade200,
            ),
          ),

          InkWell(
            onTap: onLocationTap,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(22),
            ),
            child: SizedBox(
              height: 67,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Row(
                  children: [
                    Container(
                      width: 37,
                      height: 37,
                      decoration: const BoxDecoration(
                        color: TransportModuleColors.lightBlueBackground,
                        shape: BoxShape.circle,
                      ),
                      child: isDetectingLocation
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: TransportModuleColors.brightBlue,
                              ),
                            )
                          : const Icon(
                              Icons.my_location_rounded,
                              color: TransportModuleColors.primaryBlue,
                              size: 19,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current Location',
                            style: TextStyle(
                              color: TransportModuleColors.greyText,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: TransportModuleColors.primaryBlue,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF2F5FA),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        color: TransportModuleColors.primaryBlue,
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  final List<TransportLocationModel> suggestions;

  final ValueChanged<TransportLocationModel> onTap;

  const _SuggestionList({required this.suggestions, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 1, color: Color(0xFFEDF0F5)),
        ...suggestions.map((TransportLocationModel location) {
          return InkWell(
            onTap: () {
              onTap(location);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 11, 17, 11),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: TransportModuleColors.lightBlueBackground,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      color: TransportModuleColors.brightBlue,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      location.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportModuleColors.darkText,
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class TransportJourneyDestinationCard extends StatelessWidget {
  final List<TransportLocationModel> destinations;

  final int maximumDestinations;

  final VoidCallback onAddDestination;

  final ValueChanged<int> onRemoveDestination;

  final VoidCallback onContinue;

  const TransportJourneyDestinationCard({
    super.key,
    required this.destinations,
    required this.maximumDestinations,
    required this.onAddDestination,
    required this.onRemoveDestination,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final bool canAdd = destinations.length < maximumDestinations;

    final bool isMultiDestination = destinations.length >= 2;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Your Destinations',
                  style: TextStyle(
                    color: TransportModuleColors.darkText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${destinations.length}/$maximumDestinations',
                style: const TextStyle(
                  color: TransportModuleColors.greyText,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          ...List<Widget>.generate(destinations.length, (int index) {
            return Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : 7),
              child: _DestinationItem(
                number: index + 1,
                location: destinations[index],
                onRemove: () {
                  onRemoveDestination(index);
                },
              ),
            );
          }),

          const SizedBox(height: 10),

          Row(
            children: [
              if (canAdd) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onAddDestination,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Add Destination'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TransportModuleColors.brightBlue,
                      minimumSize: const Size(0, 43),
                      side: const BorderSide(
                        color: TransportModuleColors.brightBlue,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],

              Expanded(
                child: ElevatedButton(
                  onPressed: onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TransportModuleColors.brightBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 43),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    isMultiDestination
                        ? 'Optimise Route'
                        : 'Find Transportation',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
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

class _DestinationItem extends StatelessWidget {
  final int number;

  final TransportLocationModel location;

  final VoidCallback onRemove;

  const _DestinationItem({
    required this.number,
    required this.location,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 5, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFE),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 27,
            height: 27,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: TransportModuleColors.brightBlue,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              location.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TransportModuleColors.darkText,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.close_rounded,
              size: 17,
              color: TransportModuleColors.greyText,
            ),
          ),
        ],
      ),
    );
  }
}

class TransportAddDestinationSheet extends StatelessWidget {
  final TransportHomeController controller;

  final int destinationNumber;

  final ValueChanged<TransportLocationModel> onSuggestionSelected;

  final Future<void> Function() onSearch;

  const TransportAddDestinationSheet({
    super.key,
    required this.controller,
    required this.destinationNumber,
    required this.onSuggestionSelected,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.72,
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
                  const SizedBox(height: 10),

                  Container(
                    width: 43,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9DEE8),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 17, 18, 13),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: TransportModuleColors.brightBlue,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$destinationNumber',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text(
                            'Add Another Destination',
                            style: TextStyle(
                              color: TransportModuleColors.darkText,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: TextField(
                      controller: controller.additionalDestinationController,
                      focusNode: controller.additionalDestinationFocusNode,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: controller.onAdditionalDestinationChanged,
                      onSubmitted: (_) {
                        onSearch();
                      },
                      decoration: InputDecoration(
                        hintText: 'Search another destination',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: TransportModuleColors.primaryBlue,
                        ),
                        suffixIcon: controller.isResolvingAdditionalDestination
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: TransportModuleColors.brightBlue,
                                ),
                              )
                            : IconButton(
                                onPressed: () {
                                  if (controller
                                      .additionalDestinationController
                                      .text
                                      .isNotEmpty) {
                                    controller
                                        .prepareAdditionalDestinationSearch();

                                    controller.additionalDestinationFocusNode
                                        .requestFocus();
                                  }
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: TransportModuleColors.greyText,
                                  size: 18,
                                ),
                              ),
                        filled: true,
                        fillColor: TransportModuleColors.inputBackground,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: TransportModuleColors.borderGrey,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: TransportModuleColors.brightBlue,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (controller.isSearchingAdditionalDestination)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(18, 8, 18, 0),
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: TransportModuleColors.brightBlue,
                        backgroundColor: Color(0xFFE8EDF6),
                      ),
                    ),

                  if (controller.additionalDestinationSuggestions.isNotEmpty)
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                        itemCount:
                            controller.additionalDestinationSuggestions.length,
                        separatorBuilder: (context, index) {
                          return const Divider(height: 1);
                        },
                        itemBuilder: (context, index) {
                          final TransportLocationModel location = controller
                              .additionalDestinationSuggestions[index];

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            leading: const Icon(
                              Icons.location_on_outlined,
                              color: TransportModuleColors.brightBlue,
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
                              onSuggestionSelected(location);
                            },
                          );
                        },
                      ),
                    ),

                  if (controller.additionalDestinationSuggestions.isEmpty)
                    const SizedBox(height: 22),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TransportTravelTools extends StatelessWidget {
  final VoidCallback onNearbyTap;

  final VoidCallback onSavedTap;

  const TransportTravelTools({
    super.key,
    required this.onNearbyTap,
    required this.onSavedTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 10),
          child: Text(
            'Travel Tools',
            style: TextStyle(
              color: TransportModuleColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        _NearbyTransportationCard(onTap: onNearbyTap),

        const SizedBox(height: 10),

        _TransportSmallToolCard(
          image: 'assets/images/transport/saved_routes_icon.png',
          title: 'Saved Routes',
          subtitle: 'View saved routes & history',
          onTap: onSavedTap,
        ),
      ],
    );
  }
}

class _NearbyTransportationCard extends StatelessWidget {
  final VoidCallback onTap;

  const _NearbyTransportationCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.045),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              SizedBox(
                width: 57,
                height: 57,
                child: Image.asset(
                  'assets/images/transport/nearby_transport_icon.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nearby Transportation',
                      style: TextStyle(
                        color: TransportModuleColors.darkText,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Find stops & facilities near you',
                      style: TextStyle(
                        color: TransportModuleColors.greyText,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  color: TransportModuleColors.lightBlueBackground,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: TransportModuleColors.primaryBlue,
                  size: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransportSmallToolCard extends StatelessWidget {
  final String image;

  final String title;

  final String subtitle;

  final VoidCallback onTap;

  const _TransportSmallToolCard({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 84,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.045),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Image.asset(image, fit: BoxFit.contain),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportModuleColors.darkText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportModuleColors.greyText,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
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

class TransportEditCurrentLocationSheet extends StatelessWidget {
  final TransportHomeController controller;

  final Future<void> Function() onUseDetectedLocation;

  final ValueChanged<TransportLocationModel> onSuggestionSelected;

  final Future<void> Function() onSaveManual;

  const TransportEditCurrentLocationSheet({
    super.key,
    required this.controller,
    required this.onUseDetectedLocation,
    required this.onSuggestionSelected,
    required this.onSaveManual,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.80,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),

                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DDE7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),

                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Edit Current Location',
                            style: TextStyle(
                              color: TransportModuleColors.darkText,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 6),

                          const Text(
                            'Detect your location automatically or enter another location.',
                            style: TextStyle(
                              color: TransportModuleColors.greyText,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: controller.isDetectingLocation
                                  ? null
                                  : () {
                                      onUseDetectedLocation();
                                    },
                              icon: controller.isDetectingLocation
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: TransportModuleColors.brightBlue,
                                      ),
                                    )
                                  : const Icon(Icons.my_location_rounded),
                              label: const Text('Use My Current Location'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    TransportModuleColors.primaryBlue,
                                side: const BorderSide(
                                  color: TransportModuleColors.borderGrey,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          TextField(
                            controller: controller.manualLocationController,
                            autofocus: false,
                            textInputAction: TextInputAction.search,
                            onChanged: controller.onManualLocationChanged,
                            onSubmitted: (_) {
                              onSaveManual();
                            },
                            style: const TextStyle(
                              color: TransportModuleColors.darkText,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Enter current location',
                              prefixIcon: const Icon(
                                Icons.location_on_outlined,
                                color: TransportModuleColors.primaryBlue,
                              ),
                              suffixIcon: controller.isSearchingManualLocation
                                  ? const Padding(
                                      padding: EdgeInsets.all(14),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: TransportModuleColors.brightBlue,
                                      ),
                                    )
                                  : null,
                              filled: true,
                              fillColor: TransportModuleColors.inputBackground,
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

                          if (controller
                              .manualLocationSuggestions
                              .isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                  color: TransportModuleColors.borderGrey,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: controller.manualLocationSuggestions
                                    .map((TransportLocationModel location) {
                                      return InkWell(
                                        onTap: () {
                                          onSuggestionSelected(location);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.location_on_outlined,
                                                color: TransportModuleColors
                                                    .brightBlue,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  location.name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: TransportModuleColors
                                                        .darkText,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    })
                                    .toList(),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          SizedBox(
                            width: double.infinity,
                            height: 49,
                            child: ElevatedButton(
                              onPressed: () {
                                onSaveManual();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    TransportModuleColors.brightBlue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Text(
                                'Save Location',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TransportNotificationSheet extends StatelessWidget {
  const TransportNotificationSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 30),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: const SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              color: TransportModuleColors.brightBlue,
              size: 42,
            ),
            SizedBox(height: 12),
            Text(
              'No new notifications',
              style: TextStyle(
                color: TransportModuleColors.darkText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 7),
            Text(
              'Transportation updates and travel alerts will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TransportModuleColors.greyText,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransportExploreBanner extends StatelessWidget {
  final VoidCallback onTap;

  const TransportExploreBanner({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 122,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/transport/transport_explore_bg.png',
                  fit: BoxFit.cover,
                ),
              ),

              Positioned(
                left: 4,
                bottom: -2,
                child: Image.asset(
                  'assets/images/transport/transport_explore_tiger.png',
                  width: 76,
                  height: 100,
                  fit: BoxFit.contain,
                ),
              ),

              const Positioned(
                left: 92,
                top: 14,
                child: Text(
                  'Explore Malaysia\nwith Smart Travel!',
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 13.5,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              const Positioned(
                left: 92,
                top: 57,
                child: Text(
                  'Discover amazing places\nand travel like a local.',
                  style: TextStyle(
                    color: Color(0xFF263653),
                    fontSize: 9,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              Positioned(
                right: 10,
                bottom: 10,
                child: SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    onPressed: onTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TransportModuleColors.exploreButtonBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(19),
                      ),
                    ),
                    child: const Text(
                      'Explore Now',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
