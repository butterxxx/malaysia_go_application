import 'package:flutter/material.dart';

import '../../controllers/transport_home_controller.dart';
import '../../utils/transport_module_colors.dart';
import '../../widgets/bottom_navbar.dart';
import '../../widgets/transport_homepage_widget.dart';

class TransportHomePage extends StatefulWidget {
  const TransportHomePage({super.key});

  @override
  State<TransportHomePage> createState() =>
      _TransportHomePageState();
}

class _TransportHomePageState
    extends State<TransportHomePage> {
  late final TransportHomeController controller;

  int _bottomIndex = 0;

  @override
  void initState() {
    super.initState();

    controller = TransportHomeController();
    controller.addListener(_refresh);

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      _detectLocation();
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _detectLocation() async {
    final String? error =
    await controller.detectCurrentLocation();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);
    }
  }

  void _openPage(String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransportPlaceholderPage(
              title: title,
            ),
      ),
    );
  }

  void _searchDestination() {
    final String destination =
    controller.searchController.text.trim();

    if (destination.isEmpty) {
      _showMessage(
        'Please enter a destination.',
      );

      controller.searchFocusNode
          .requestFocus();

      return;
    }

    if (!controller.hasCurrentLocation) {
      _showMessage(
        'Please set your current location first.',
      );

      _openLocationInput();

      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransportSearchResultPage(
              destination: destination,
              currentLocation:
              controller.currentLocationName,
            ),
      ),
    );
  }

  void _openLocationInput() {
    controller.manualLocationController.clear();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom:
            MediaQuery.of(sheetContext)
                .viewInsets
                .bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              20,
              12,
              20,
              26,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD8DDE7,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Set Current Location',
                    style: TextStyle(
                      color:
                      TransportModuleColors
                          .darkText,
                      fontSize: 21,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Use your device location or enter a location manually.',
                    style: TextStyle(
                      color:
                      TransportModuleColors
                          .greyText,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child:
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(
                          sheetContext,
                        );

                        _detectLocation();
                      },
                      icon: const Icon(
                        Icons
                            .my_location_rounded,
                        size: 20,
                      ),
                      label: const Text(
                        'Use My Current Location',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton
                          .styleFrom(
                        backgroundColor:
                        TransportModuleColors
                            .brightBlue,
                        foregroundColor:
                        Colors.white,
                        elevation: 0,
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            15,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Expanded(
                        child: Divider(),
                      ),
                      Padding(
                        padding:
                        EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        child: Text(
                          'OR',
                          style: TextStyle(
                            color:
                            TransportModuleColors
                                .greyText,
                            fontSize: 11,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller
                        .manualLocationController,
                    textInputAction:
                    TextInputAction.search,
                    onSubmitted: (_) async {
                      await _submitManualLocation(
                        sheetContext,
                      );
                    },
                    style: const TextStyle(
                      color:
                      TransportModuleColors
                          .darkText,
                      fontSize: 14,
                      fontWeight:
                      FontWeight.w600,
                    ),
                    decoration:
                    InputDecoration(
                      hintText:
                      'Enter current location',
                      hintStyle:
                      const TextStyle(
                        color:
                        TransportModuleColors
                            .lightGreyText,
                        fontSize: 13,
                      ),
                      prefixIcon:
                      const Icon(
                        Icons
                            .location_on_outlined,
                        color:
                        TransportModuleColors
                            .primaryBlue,
                      ),
                      filled: true,
                      fillColor:
                      TransportModuleColors
                          .inputBackground,
                      enabledBorder:
                      OutlineInputBorder(
                        borderRadius:
                        BorderRadius.circular(
                          15,
                        ),
                        borderSide:
                        const BorderSide(
                          color:
                          TransportModuleColors
                              .borderGrey,
                        ),
                      ),
                      focusedBorder:
                      OutlineInputBorder(
                        borderRadius:
                        BorderRadius.circular(
                          15,
                        ),
                        borderSide:
                        const BorderSide(
                          color:
                          TransportModuleColors
                              .brightBlue,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 49,
                    child: OutlinedButton(
                      onPressed: () async {
                        await _submitManualLocation(
                          sheetContext,
                        );
                      },
                      style:
                      OutlinedButton.styleFrom(
                        foregroundColor:
                        TransportModuleColors
                            .primaryBlue,
                        side: const BorderSide(
                          color:
                          TransportModuleColors
                              .brightBlue,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            15,
                          ),
                        ),
                      ),
                      child: const Text(
                        'Use This Location',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w700,
                        ),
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

  Future<void> _submitManualLocation(
      BuildContext sheetContext,
      ) async {
    final String? error =
    await controller.setManualLocation(
      controller.manualLocationController.text,
    );

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);
      return;
    }

    if (sheetContext.mounted) {
      Navigator.pop(sheetContext);
    }
  }

  void _openNotifications() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            28,
            22,
            28,
            30,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: const SafeArea(
            top: false,
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                Icon(
                  Icons
                      .notifications_none_rounded,
                  color:
                  TransportModuleColors
                      .brightBlue,
                  size: 42,
                ),
                SizedBox(height: 12),
                Text(
                  'No new notifications',
                  style: TextStyle(
                    color:
                    TransportModuleColors
                        .darkText,
                    fontSize: 16,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Transportation updates and travel alerts will appear here.',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color:
                    TransportModuleColors
                        .greyText,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleBottomNavigation(
      int index,
      ) {
    if (index == 0) {
      Navigator.maybePop(context);
      return;
    }

    setState(() {
      _bottomIndex = index;
    });

    switch (index) {
      case 1:
        _openPage('Explore');
        break;

      case 2:
        _openPage('Scan AR');
        break;

      case 3:
        _openPage('Community');
        break;

      case 4:
        _openPage('Rewards');
        break;
    }

    Future.delayed(
      const Duration(milliseconds: 150),
          () {
        if (mounted) {
          setState(() {
            _bottomIndex = 0;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      extendBody: true,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child:
              SingleChildScrollView(
                physics:
                const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior
                    .onDrag,
                padding:
                const EdgeInsets.only(
                  bottom: 112,
                ),
                child: Column(
                  children: [
                    TransportHeader(
                      onBackTap: () {
                        Navigator.maybePop(
                          context,
                        );
                      },
                      onNotificationTap:
                      _openNotifications,
                    ),
                    Transform.translate(
                      offset:
                      const Offset(
                        0,
                        -27,
                      ),
                      child: Padding(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal: 14,
                        ),
                        child:
                        TransportSearchLocationCard(
                          controller:
                          controller
                              .searchController,
                          focusNode:
                          controller
                              .searchFocusNode,
                          location:
                          controller
                              .currentLocationName,
                          isDetectingLocation:
                          controller
                              .isDetectingLocation,
                          onSearch:
                          _searchDestination,
                          onClearSearch:
                          controller
                              .clearDestination,
                          onLocationTap:
                          _openLocationInput,
                          onDetectLocationTap:
                          _detectLocation,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset:
                      const Offset(
                        0,
                        -10,
                      ),
                      child: Padding(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal: 14,
                        ),
                        child:
                        TransportFeatureGrid(
                          onRecommendationTap:
                              () {
                            _openPage(
                              'Transportation Recommendation',
                            );
                          },
                          onNearbyTap: () {
                            _openPage(
                              'Nearby Transportation',
                            );
                          },
                          onOptimizerTap:
                              () {
                            _openPage(
                              'Route Optimizer',
                            );
                          },
                          onSavedTap: () {
                            _openPage(
                              'Saved Routes & History',
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding:
                      const EdgeInsets
                          .fromLTRB(
                        14,
                        2,
                        14,
                        14,
                      ),
                      child:
                      TransportExploreBanner(
                        onTap: () {
                          _openPage(
                            'Explore Malaysia',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment:
              Alignment.bottomCenter,
              child:
              MalaysiaGoBottomNavBar(
                currentIndex:
                _bottomIndex,
                onTap:
                _handleBottomNavigation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransportPlaceholderPage
    extends StatelessWidget {
  final String title;

  const TransportPlaceholderPage({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons
                .arrow_back_ios_new_rounded,
            color:
            TransportModuleColors
                .primaryBlue,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color:
            TransportModuleColors
                .primaryBlue,
            fontSize: 18,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body: Center(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color:
            TransportModuleColors
                .darkText,
            fontSize: 22,
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class TransportSearchResultPage
    extends StatelessWidget {
  final String destination;
  final String currentLocation;

  const TransportSearchResultPage({
    super.key,
    required this.destination,
    required this.currentLocation,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons
                .arrow_back_ios_new_rounded,
            color:
            TransportModuleColors
                .primaryBlue,
          ),
        ),
        title: const Text(
          'Transportation Recommendation',
          style: TextStyle(
            color:
            TransportModuleColors
                .primaryBlue,
            fontSize: 17,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body: Padding(
        padding:
        const EdgeInsets.all(18),
        child: Container(
          width: double.infinity,
          padding:
          const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons
                        .radio_button_checked_rounded,
                    color:
                    TransportModuleColors
                        .brightBlue,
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
                        const Text(
                          'From',
                          style: TextStyle(
                            color:
                            TransportModuleColors
                                .greyText,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(
                          height: 3,
                        ),
                        Text(
                          currentLocation,
                          style:
                          const TextStyle(
                            color:
                            TransportModuleColors
                                .darkText,
                            fontSize: 14,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color:
                    TransportModuleColors
                        .busColor,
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
                        const Text(
                          'To',
                          style: TextStyle(
                            color:
                            TransportModuleColors
                                .greyText,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(
                          height: 3,
                        ),
                        Text(
                          destination,
                          style:
                          const TextStyle(
                            color:
                            TransportModuleColors
                                .darkText,
                            fontSize: 14,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}