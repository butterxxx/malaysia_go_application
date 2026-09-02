import 'package:flutter/material.dart';

import '../models/transport_destination_model.dart';
import '../utils/transport_module_colors.dart';

class TransportHeader
    extends StatelessWidget {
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
                alignment:
                Alignment.bottomCenter,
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
                alignment:
                Alignment.bottomRight,
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 12,
            child: Material(
              color: Colors.white,
              shape:
              const CircleBorder(),
              elevation: 2,
              shadowColor:
              const Color(
                0x22000000,
              ),
              child: InkWell(
                onTap: onBackTap,
                customBorder:
                const CircleBorder(),
                child:
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons
                        .arrow_back_ios_new_rounded,
                    color:
                    TransportModuleColors
                        .primaryBlue,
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
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'Good morning,',
                  style: TextStyle(
                    color:
                    TransportModuleColors
                        .primaryBlue,
                    fontSize: 22,
                    height: 1,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
                SizedBox(height: 7),
                Row(
                  children: [
                    Text(
                      'Traveler!',
                      style: TextStyle(
                        color:
                        TransportModuleColors
                            .primaryBlue,
                        fontSize: 30,
                        height: 1,
                        fontWeight:
                        FontWeight.w900,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      '👋',
                      style: TextStyle(
                        fontSize: 24,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Text(
                  'Plan smart, travel better',
                  style: TextStyle(
                    color:
                    Color(
                      0xFF40577F,
                    ),
                    fontSize: 13,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 12,
            right: 15,
            child: InkWell(
              onTap:
              onNotificationTap,
              customBorder:
              const CircleBorder(),
              child: Container(
                width: 42,
                height: 42,
                decoration:
                BoxDecoration(
                  color: Colors.white,
                  shape:
                  BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withOpacity(
                        0.08,
                      ),
                      blurRadius: 12,
                      offset:
                      const Offset(
                        0,
                        4,
                      ),
                    ),
                  ],
                ),
                child: Stack(
                  alignment:
                  Alignment.center,
                  children: [
                    const Icon(
                      Icons
                          .notifications_none_rounded,
                      color:
                      TransportModuleColors
                          .primaryBlue,
                      size: 25,
                    ),
                    Positioned(
                      top: 7,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration:
                        const BoxDecoration(
                          color:
                          TransportModuleColors
                              .notificationRed,
                          shape:
                          BoxShape.circle,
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

class TransportSearchLocationCard
    extends StatelessWidget {
  final TextEditingController
  controller;

  final FocusNode focusNode;

  final String location;

  final bool isDetectingLocation;

  final bool isSearchingDestination;

  final List<TransportDestinationModel>
  suggestions;

  final String? searchError;

  final VoidCallback onSearch;

  final VoidCallback onClearSearch;

  final VoidCallback onLocationTap;

  final ValueChanged<
      TransportDestinationModel>
  onDestinationSelected;

  const TransportSearchLocationCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.location,
    required this.isDetectingLocation,
    required this.isSearchingDestination,
    required this.suggestions,
    required this.searchError,
    required this.onSearch,
    required this.onClearSearch,
    required this.onLocationTap,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final bool showAutocomplete =
        focusNode.hasFocus &&
            (isSearchingDestination ||
                suggestions.isNotEmpty ||
                searchError != null);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withOpacity(0.09),
            blurRadius: 18,
            offset:
            const Offset(
              0,
              7,
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 17,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    color:
                    TransportModuleColors
                        .primaryBlue,
                    size: 26,
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child: TextField(
                      controller:
                      controller,
                      focusNode:
                      focusNode,
                      textInputAction:
                      TextInputAction
                          .search,
                      onSubmitted: (_) {
                        onSearch();
                      },
                      style:
                      const TextStyle(
                        color:
                        TransportModuleColors
                            .primaryBlue,
                        fontSize: 15,
                        fontWeight:
                        FontWeight.w700,
                      ),
                      decoration:
                      const InputDecoration(
                        hintText:
                        'Where would you like to go?',
                        hintStyle:
                        TextStyle(
                          color:
                          TransportModuleColors
                              .primaryBlue,
                          fontSize: 15,
                          fontWeight:
                          FontWeight.w700,
                        ),
                        border:
                        InputBorder.none,
                        enabledBorder:
                        InputBorder.none,
                        focusedBorder:
                        InputBorder.none,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      if (controller
                          .text
                          .isNotEmpty) {
                        onClearSearch();
                      } else {
                        focusNode
                            .requestFocus();
                      }
                    },
                    customBorder:
                    const CircleBorder(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration:
                      const BoxDecoration(
                        color:
                        Color(
                          0xFFF2F5FA,
                        ),
                        shape:
                        BoxShape.circle,
                      ),
                      child: Icon(
                        controller.text
                            .isNotEmpty
                            ? Icons
                            .close_rounded
                            : Icons
                            .search_rounded,
                        color:
                        TransportModuleColors
                            .primaryBlue,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (showAutocomplete)
            Padding(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 17,
              ),
              child: Divider(
                height: 1,
                thickness: 1,
                color:
                Colors.grey.shade200,
              ),
            ),
          if (showAutocomplete)
            _DestinationAutocompleteArea(
              isLoading:
              isSearchingDestination,
              suggestions:
              suggestions,
              searchError:
              searchError,
              onDestinationSelected:
              onDestinationSelected,
            ),
          Padding(
            padding:
            const EdgeInsets
                .symmetric(
              horizontal: 17,
            ),
            child: Divider(
              height: 1,
              thickness: 1,
              color:
              Colors.grey.shade200,
            ),
          ),
          InkWell(
            onTap:
            onLocationTap,
            borderRadius:
            const BorderRadius
                .vertical(
              bottom:
              Radius.circular(
                22,
              ),
            ),
            child: SizedBox(
              height: 67,
              child: Padding(
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 17,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 37,
                      height: 37,
                      decoration:
                      const BoxDecoration(
                        color:
                        TransportModuleColors
                            .lightBlueBackground,
                        shape:
                        BoxShape.circle,
                      ),
                      child:
                      isDetectingLocation
                          ? const Padding(
                        padding:
                        EdgeInsets
                            .all(
                          10,
                        ),
                        child:
                        CircularProgressIndicator(
                          strokeWidth:
                          2,
                          color:
                          TransportModuleColors
                              .brightBlue,
                        ),
                      )
                          : const Icon(
                        Icons
                            .my_location_rounded,
                        color:
                        TransportModuleColors
                            .primaryBlue,
                        size: 19,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment:
                        MainAxisAlignment
                            .center,
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          const Text(
                            'Current Location',
                            style:
                            TextStyle(
                              color:
                              TransportModuleColors
                                  .greyText,
                              fontSize:
                              10.5,
                              fontWeight:
                              FontWeight
                                  .w600,
                            ),
                          ),
                          const SizedBox(
                            height: 4,
                          ),
                          Text(
                            location,
                            maxLines: 1,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              color:
                              TransportModuleColors
                                  .primaryBlue,
                              fontSize:
                              12.5,
                              fontWeight:
                              FontWeight
                                  .w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration:
                      const BoxDecoration(
                        color:
                        Color(
                          0xFFF2F5FA,
                        ),
                        shape:
                        BoxShape.circle,
                      ),
                      child:
                      const Icon(
                        Icons.edit_rounded,
                        color:
                        TransportModuleColors
                            .primaryBlue,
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

class _DestinationAutocompleteArea
    extends StatelessWidget {
  final bool isLoading;

  final List<TransportDestinationModel>
  suggestions;

  final String? searchError;

  final ValueChanged<
      TransportDestinationModel>
  onDestinationSelected;

  const _DestinationAutocompleteArea({
    required this.isLoading,
    required this.suggestions,
    required this.searchError,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading &&
        suggestions.isEmpty) {
      return const Padding(
        padding:
        EdgeInsets.symmetric(
          vertical: 18,
        ),
        child: Column(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
                color:
                TransportModuleColors
                    .brightBlue,
              ),
            ),
            SizedBox(height: 9),
            Text(
              'Searching destinations...',
              style: TextStyle(
                color:
                TransportModuleColors
                    .greyText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      );
    }

    if (searchError != null &&
        suggestions.isEmpty) {
      return Padding(
        padding:
        const EdgeInsets
            .fromLTRB(
          17,
          14,
          17,
          14,
        ),
        child: Row(
          children: [
            const Icon(
              Icons
                  .location_off_outlined,
              color:
              TransportModuleColors
                  .greyText,
              size: 19,
            ),
            const SizedBox(
              width: 10,
            ),
            Expanded(
              child: Text(
                searchError!,
                style:
                const TextStyle(
                  color:
                  TransportModuleColors
                      .greyText,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (int index = 0;
        index <
            suggestions.length;
        index++) ...[
          _DestinationSuggestionTile(
            destination:
            suggestions[index],
            onTap: () {
              onDestinationSelected(
                suggestions[index],
              );
            },
          ),
          if (index !=
              suggestions.length - 1)
            Padding(
              padding:
              const EdgeInsets
                  .only(
                left: 63,
                right: 17,
              ),
              child: Divider(
                height: 1,
                thickness: 1,
                color:
                Colors.grey
                    .shade100,
              ),
            ),
        ],
        if (suggestions.isNotEmpty)
          const Padding(
            padding:
            EdgeInsets
                .fromLTRB(
              17,
              7,
              17,
              10,
            ),
            child: Align(
              alignment:
              Alignment.centerRight,
              child: Text(
                'Powered by Geoapify',
                style: TextStyle(
                  color:
                  TransportModuleColors
                      .lightGreyText,
                  fontSize: 8.5,
                  fontWeight:
                  FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DestinationSuggestionTile
    extends StatelessWidget {
  final TransportDestinationModel
  destination;

  final VoidCallback onTap;

  const _DestinationSuggestionTile({
    required this.destination,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding:
        const EdgeInsets
            .fromLTRB(
          17,
          11,
          17,
          11,
        ),
        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration:
              const BoxDecoration(
                color:
                TransportModuleColors
                    .lightBlueBackground,
                shape:
                BoxShape.circle,
              ),
              child:
              const Icon(
                Icons
                    .location_on_outlined,
                color:
                TransportModuleColors
                    .primaryBlue,
                size: 18,
              ),
            ),
            const SizedBox(
              width: 12,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  Text(
                    destination.name,
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      color:
                      TransportModuleColors
                          .darkText,
                      fontSize: 12.5,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                  const SizedBox(
                    height: 4,
                  ),
                  Text(
                    destination.address,
                    maxLines: 2,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      color:
                      TransportModuleColors
                          .greyText,
                      fontSize: 10,
                      height: 1.25,
                      fontWeight:
                      FontWeight
                          .w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            const Padding(
              padding:
              EdgeInsets.only(
                top: 7,
              ),
              child: Icon(
                Icons
                    .north_west_rounded,
                color:
                TransportModuleColors
                    .lightGreyText,
                size: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransportTravelTools
    extends StatelessWidget {
  final VoidCallback onNearbyTap;
  final VoidCallback onOptimizerTap;
  final VoidCallback onSavedTap;

  const TransportTravelTools({
    super.key,
    required this.onNearbyTap,
    required this.onOptimizerTap,
    required this.onSavedTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Padding(
          padding:
          EdgeInsets.only(
            left: 2,
            bottom: 10,
          ),
          child: Text(
            'Travel Tools',
            style: TextStyle(
              color:
              TransportModuleColors
                  .darkText,
              fontSize: 15,
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ),
        _NearbyTransportationCard(
          onTap: onNearbyTap,
        ),
        const SizedBox(
          height: 10,
        ),
        Row(
          children: [
            Expanded(
              child:
              _TransportSmallToolCard(
                image:
                'assets/images/transport/route_optimizer_icon.png',
                title:
                'Route Optimizer',
                subtitle:
                'Multi-destination',
                onTap:
                onOptimizerTap,
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            Expanded(
              child:
              _TransportSmallToolCard(
                image:
                'assets/images/transport/saved_routes_icon.png',
                title:
                'Saved Routes',
                subtitle:
                '& History',
                onTap:
                onSavedTap,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NearbyTransportationCard
    extends StatelessWidget {
  final VoidCallback onTap;

  const _NearbyTransportationCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(
          17,
        ),
        child: Container(
          height: 82,
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 15,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              17,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(
                  0.045,
                ),
                blurRadius: 10,
                offset:
                const Offset(
                  0,
                  4,
                ),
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
                  fit:
                  BoxFit.contain,
                ),
              ),
              const SizedBox(
                width: 13,
              ),
              const Expanded(
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      'Nearby Transportation',
                      style:
                      TextStyle(
                        color:
                        TransportModuleColors
                            .darkText,
                        fontSize:
                        14,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                    SizedBox(
                      height: 5,
                    ),
                    Text(
                      'Find stops & facilities near you',
                      style:
                      TextStyle(
                        color:
                        TransportModuleColors
                            .greyText,
                        fontSize:
                        10.5,
                        fontWeight:
                        FontWeight
                            .w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration:
                const BoxDecoration(
                  color:
                  TransportModuleColors
                      .lightBlueBackground,
                  shape:
                  BoxShape.circle,
                ),
                child:
                const Icon(
                  Icons
                      .arrow_forward_ios_rounded,
                  color:
                  TransportModuleColors
                      .primaryBlue,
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

class _TransportSmallToolCard
    extends StatelessWidget {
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
      borderRadius:
      BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(
          17,
        ),
        child: Container(
          height: 84,
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 10,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              17,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(
                  0.045,
                ),
                blurRadius: 10,
                offset:
                const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Image.asset(
                  image,
                  fit:
                  BoxFit.contain,
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        TransportModuleColors
                            .darkText,
                        fontSize:
                        12.5,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        TransportModuleColors
                            .greyText,
                        fontSize:
                        9.5,
                        fontWeight:
                        FontWeight
                            .w500,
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

class TransportExploreBanner
    extends StatelessWidget {
  final VoidCallback onTap;

  const TransportExploreBanner({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 122,
      child: Material(
        color: Colors.transparent,
        borderRadius:
        BorderRadius.circular(17),
        clipBehavior:
        Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/transport/transport_explore_bg.png',
                  fit:
                  BoxFit.cover,
                ),
              ),
              Positioned(
                left: 4,
                bottom: -2,
                child: Image.asset(
                  'assets/images/transport/transport_explore_tiger.png',
                  width: 76,
                  height: 100,
                  fit:
                  BoxFit.contain,
                ),
              ),
              const Positioned(
                left: 92,
                top: 14,
                child: Text(
                  'Explore Malaysia\nwith Smart Travel!',
                  style:
                  TextStyle(
                    color:
                    TransportModuleColors
                        .primaryBlue,
                    fontSize:
                    13.5,
                    height:
                    1.12,
                    fontWeight:
                    FontWeight
                        .w900,
                  ),
                ),
              ),
              const Positioned(
                left: 92,
                top: 57,
                child: Text(
                  'Discover amazing places\nand travel like a local.',
                  style:
                  TextStyle(
                    color:
                    Color(
                      0xFF263653,
                    ),
                    fontSize: 9,
                    height: 1.3,
                    fontWeight:
                    FontWeight
                        .w500,
                  ),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: SizedBox(
                  height: 36,
                  child:
                  ElevatedButton(
                    onPressed:
                    onTap,
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      TransportModuleColors
                          .exploreButtonBlue,
                      foregroundColor:
                      Colors.white,
                      elevation: 0,
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal:
                        20,
                      ),
                      minimumSize:
                      Size.zero,
                      tapTargetSize:
                      MaterialTapTargetSize
                          .shrinkWrap,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          19,
                        ),
                      ),
                    ),
                    child:
                    const Text(
                      'Explore Now',
                      style:
                      TextStyle(
                        fontSize:
                        11,
                        fontWeight:
                        FontWeight
                            .w700,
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