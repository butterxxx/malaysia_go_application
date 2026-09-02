import 'package:flutter/material.dart';

import '../../controllers/transport_home_controller.dart';
import '../../models/transport_destination_model.dart';
import '../../models/transport_location_model.dart';
import '../../utils/transport_module_colors.dart';
import '../../widgets/bottom_navbar.dart';
import '../../widgets/transport_homepage_widget.dart';

class TransportHomePage
    extends StatefulWidget {
  const TransportHomePage({
    super.key,
  });

  @override
  State<TransportHomePage>
  createState() =>
      _TransportHomePageState();
}

class _TransportHomePageState
    extends State<TransportHomePage> {
  late final TransportHomeController
  controller;

  @override
  void initState() {
    super.initState();

    controller =
        TransportHomeController();

    controller.addListener(
      _refresh,
    );

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) {
        _detectLocation();
      },
    );
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    controller.removeListener(
      _refresh,
    );

    controller.dispose();

    super.dispose();
  }

  void _showMessage(
      String message, {
        SnackBarAction? action,
      }) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
        behavior:
        SnackBarBehavior.floating,
        action: action,
      ),
    );
  }

  Future<void>
  _detectLocation() async {
    final String? error =
    await controller
        .detectCurrentLocation();

    if (!mounted) {
      return;
    }

    if (error == null) {
      return;
    }

    if (error.contains(
      'permanently disabled',
    )) {
      _showMessage(
        error,
        action:
        SnackBarAction(
          label: 'Settings',
          onPressed:
          controller
              .openAppSettings,
        ),
      );

      return;
    }

    if (error.contains(
      'enable location services',
    )) {
      _showMessage(
        error,
        action:
        SnackBarAction(
          label: 'Settings',
          onPressed:
          controller
              .openLocationSettings,
        ),
      );

      return;
    }

    _showMessage(error);
  }

  void _searchDestination() {
    final String typedValue =
    controller
        .searchController
        .text
        .trim();

    if (typedValue.isEmpty) {
      _showMessage(
        'Please enter a destination.',
      );

      controller
          .searchFocusNode
          .requestFocus();

      return;
    }

    if (!controller
        .hasCurrentLocation) {
      _showMessage(
        'Please set your current location first.',
      );

      _openEditLocation();

      return;
    }

    if (!controller
        .hasSelectedDestination) {
      _showMessage(
        'Please select a destination from the suggestions.',
      );

      controller
          .searchFocusNode
          .requestFocus();

      return;
    }

    final TransportLocationModel
    startLocation =
    controller.currentLocation!;

    final TransportDestinationModel
    destination =
    controller
        .selectedDestination!;

    FocusScope.of(context)
        .unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransportSearchResultPage(
              startLocation:
              startLocation,
              destination:
              destination,
            ),
      ),
    );
  }

  void _openEditLocation() {
    controller
        .manualLocationController
        .text =
    controller.hasCurrentLocation
        ? controller
        .currentLocationName
        : '';

    controller
        .manualLocationController
        .selection =
        TextSelection.fromPosition(
          TextPosition(
            offset: controller
                .manualLocationController
                .text
                .length,
          ),
        );

    showModalBottomSheet(
      context: context,
      backgroundColor:
      Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return AnimatedBuilder(
          animation:
          controller,
          builder: (
              context,
              child,
              ) {
            return Padding(
              padding:
              EdgeInsets.only(
                bottom:
                MediaQuery.of(
                  sheetContext,
                ).viewInsets.bottom,
              ),
              child: Container(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  20,
                  12,
                  20,
                  26,
                ),
                decoration:
                const BoxDecoration(
                  color:
                  Colors.white,
                  borderRadius:
                  BorderRadius
                      .vertical(
                    top:
                    Radius.circular(
                      28,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize:
                    MainAxisSize
                        .min,
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Center(
                        child:
                        Container(
                          width: 44,
                          height: 5,
                          decoration:
                          BoxDecoration(
                            color:
                            const Color(
                              0xFFD8DDE7,
                            ),
                            borderRadius:
                            BorderRadius
                                .circular(
                              20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 22,
                      ),
                      const Text(
                        'Edit Current Location',
                        style:
                        TextStyle(
                          color:
                          TransportModuleColors
                              .darkText,
                          fontSize:
                          20,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                      const SizedBox(
                        height: 6,
                      ),
                      const Text(
                        'Enter a different starting location.',
                        style:
                        TextStyle(
                          color:
                          TransportModuleColors
                              .greyText,
                          fontSize:
                          12,
                        ),
                      ),
                      const SizedBox(
                        height: 18,
                      ),
                      TextField(
                        controller:
                        controller
                            .manualLocationController,
                        autofocus:
                        true,
                        enabled:
                        !controller
                            .isSettingManualLocation,
                        textInputAction:
                        TextInputAction
                            .done,
                        onSubmitted:
                            (_) {
                          _saveEditedLocation(
                            sheetContext,
                          );
                        },
                        style:
                        const TextStyle(
                          color:
                          TransportModuleColors
                              .darkText,
                          fontSize:
                          14,
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                        decoration:
                        InputDecoration(
                          hintText:
                          'Enter current location',
                          prefixIcon:
                          const Icon(
                            Icons
                                .location_on_outlined,
                            color:
                            TransportModuleColors
                                .primaryBlue,
                          ),
                          filled:
                          true,
                          fillColor:
                          TransportModuleColors
                              .inputBackground,
                          enabledBorder:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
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
                            BorderRadius
                                .circular(
                              15,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              TransportModuleColors
                                  .brightBlue,
                              width:
                              1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 12,
                      ),
                      SizedBox(
                        width:
                        double.infinity,
                        height: 46,
                        child:
                        OutlinedButton
                            .icon(
                          onPressed:
                          controller
                              .isSettingManualLocation
                              ? null
                              : () async {
                            Navigator.pop(
                              sheetContext,
                            );

                            await _detectLocation();
                          },
                          icon:
                          const Icon(
                            Icons
                                .my_location_rounded,
                            size: 18,
                          ),
                          label:
                          const Text(
                            'Use My Current Location',
                          ),
                          style:
                          OutlinedButton
                              .styleFrom(
                            foregroundColor:
                            TransportModuleColors
                                .primaryBlue,
                            side:
                            const BorderSide(
                              color:
                              TransportModuleColors
                                  .borderGrey,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius
                                  .circular(
                                15,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 10,
                      ),
                      SizedBox(
                        width:
                        double.infinity,
                        height: 49,
                        child:
                        ElevatedButton(
                          onPressed:
                          controller
                              .isSettingManualLocation
                              ? null
                              : () {
                            _saveEditedLocation(
                              sheetContext,
                            );
                          },
                          style:
                          ElevatedButton
                              .styleFrom(
                            backgroundColor:
                            TransportModuleColors
                                .brightBlue,
                            foregroundColor:
                            Colors.white,
                            elevation:
                            0,
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius
                                  .circular(
                                15,
                              ),
                            ),
                          ),
                          child:
                          controller
                              .isSettingManualLocation
                              ? const SizedBox(
                            width:
                            21,
                            height:
                            21,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2,
                              color:
                              Colors.white,
                            ),
                          )
                              : const Text(
                            'Save Location',
                            style:
                            TextStyle(
                              fontSize:
                              14,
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
      },
    );
  }

  Future<void>
  _saveEditedLocation(
      BuildContext sheetContext,
      ) async {
    FocusScope.of(
      sheetContext,
    ).unfocus();

    final String? error =
    await controller
        .setManualLocation(
      controller
          .manualLocationController
          .text,
    );

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);

      return;
    }

    if (sheetContext.mounted) {
      Navigator.pop(
        sheetContext,
      );
    }
  }

  void _openNotifications() {
    showModalBottomSheet(
      context: context,
      backgroundColor:
      Colors.transparent,
      builder: (_) {
        return Container(
          width: double.infinity,
          padding:
          const EdgeInsets
              .fromLTRB(
            28,
            22,
            28,
            30,
          ),
          decoration:
          const BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.vertical(
              top:
              Radius.circular(
                28,
              ),
            ),
          ),
          child:
          const SafeArea(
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
                SizedBox(
                  height: 12,
                ),
                Text(
                  'No new notifications',
                  style:
                  TextStyle(
                    color:
                    TransportModuleColors
                        .darkText,
                    fontSize:
                    16,
                    fontWeight:
                    FontWeight
                        .w700,
                  ),
                ),
                SizedBox(
                  height: 7,
                ),
                Text(
                  'Transportation updates and travel alerts will appear here.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    color:
                    TransportModuleColors
                        .greyText,
                    fontSize:
                    12,
                    height:
                    1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openNearbyTransportation() {
    if (!controller
        .hasCurrentLocation) {
      _showMessage(
        'Please set your current location first.',
      );

      _openEditLocation();

      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransportPlaceholderPage(
              title:
              'Nearby Transportation',
              subtitle:
              'Location: ${controller.currentLocationName}',
            ),
      ),
    );
  }

  void _openRouteOptimizer() {
    if (!controller
        .hasCurrentLocation) {
      _showMessage(
        'Please set your current location first.',
      );

      _openEditLocation();

      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransportPlaceholderPage(
              title:
              'Multi-Destination Route Planner',
              subtitle:
              'Starting from ${controller.currentLocationName}',
            ),
      ),
    );
  }

  void _openSavedRoutes() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const TransportPlaceholderPage(
          title:
          'Saved Routes & History',
        ),
      ),
    );
  }

  void _openExploreMalaysia() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const TransportPlaceholderPage(
          title:
          'Explore Malaysia',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isKeyboardVisible =
        MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor:
      TransportModuleColors.pageBackground,
      extendBody: true,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: RefreshIndicator(
                onRefresh: _detectLocation,
                color: TransportModuleColors.brightBlue,
                child: SingleChildScrollView(
                  physics:
                  const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(
                    bottom: 112,
                  ),
                  child: Column(
                    children: [
                      TransportHeader(
                        onBackTap: () {
                          Navigator.maybePop(context);
                        },
                        onNotificationTap:
                        _openNotifications,
                      ),
                      Transform.translate(
                        offset: const Offset(0, -27),
                        child: Padding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          child:
                          TransportSearchLocationCard(
                            controller:
                            controller.searchController,
                            focusNode:
                            controller.searchFocusNode,
                            location:
                            controller.currentLocationName,
                            isDetectingLocation:
                            controller
                                .isDetectingLocation,
                            isSearchingDestination:
                            controller
                                .isSearchingDestination,
                            suggestions:
                            controller
                                .destinationSuggestions,
                            searchError:
                            controller
                                .destinationSearchError,
                            onSearch:
                            _searchDestination,
                            onClearSearch:
                            controller.clearDestination,
                            onLocationTap:
                            _openEditLocation,
                            onDestinationSelected:
                            controller.selectDestination,
                          ),
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(0, -10),
                        child: Padding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          child: TransportTravelTools(
                            onNearbyTap:
                            _openNearbyTransportation,
                            onOptimizerTap:
                            _openRouteOptimizer,
                            onSavedTap:
                            _openSavedRoutes,
                          ),
                        ),
                      ),
                      Padding(
                        padding:
                        const EdgeInsets.fromLTRB(
                          14,
                          2,
                          14,
                          14,
                        ),
                        child:
                        TransportExploreBanner(
                          onTap:
                          _openExploreMalaysia,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (!isKeyboardVisible)
              const Align(
                alignment:
                Alignment.bottomCenter,
                child:
                MalaysiaGoBottomNavBar(
                  currentIndex: -1,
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
  final String? subtitle;

  const TransportPlaceholderPage({
    super.key,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        leading:
        IconButton(
          onPressed: () {
            Navigator.pop(
              context,
            );
          },
          icon:
          const Icon(
            Icons
                .arrow_back_ios_new_rounded,
            color:
            TransportModuleColors
                .primaryBlue,
          ),
        ),
        title: Text(
          title,
          style:
          const TextStyle(
            color:
            TransportModuleColors
                .primaryBlue,
            fontSize: 17,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body: Center(
        child: Padding(
          padding:
          const EdgeInsets
              .all(
            24,
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              const Icon(
                Icons
                    .directions_transit_rounded,
                color:
                TransportModuleColors
                    .brightBlue,
                size: 54,
              ),
              const SizedBox(
                height: 18,
              ),
              Text(
                title,
                textAlign:
                TextAlign.center,
                style:
                const TextStyle(
                  color:
                  TransportModuleColors
                      .darkText,
                  fontSize:
                  21,
                  fontWeight:
                  FontWeight
                      .w800,
                ),
              ),
              if (subtitle !=
                  null) ...[
                const SizedBox(
                  height: 10,
                ),
                Text(
                  subtitle!,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    TransportModuleColors
                        .greyText,
                    fontSize:
                    13,
                    height:
                    1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TransportSearchResultPage
    extends StatelessWidget {
  final TransportLocationModel
  startLocation;

  final TransportDestinationModel
  destination;

  const TransportSearchResultPage({
    super.key,
    required this.startLocation,
    required this.destination,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        leading:
        IconButton(
          onPressed: () {
            Navigator.pop(
              context,
            );
          },
          icon:
          const Icon(
            Icons
                .arrow_back_ios_new_rounded,
            color:
            TransportModuleColors
                .primaryBlue,
          ),
        ),
        title:
        const Text(
          'Transportation Recommendation',
          style:
          TextStyle(
            color:
            TransportModuleColors
                .primaryBlue,
            fontSize: 17,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body:
      SingleChildScrollView(
        padding:
        const EdgeInsets
            .all(
          18,
        ),
        child: Column(
          children: [
            Container(
              width:
              double.infinity,
              padding:
              const EdgeInsets
                  .all(
                18,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.white,
                borderRadius:
                BorderRadius
                    .circular(
                  18,
                ),
              ),
              child: Column(
                children: [
                  _RouteLocationRow(
                    icon:
                    Icons
                        .radio_button_checked_rounded,
                    iconColor:
                    TransportModuleColors
                        .brightBlue,
                    label:
                    'From',
                    title:
                    startLocation
                        .name,
                    subtitle:
                    '${startLocation.latitude.toStringAsFixed(5)}, ${startLocation.longitude.toStringAsFixed(5)}',
                  ),
                  Padding(
                    padding:
                    const EdgeInsets
                        .only(
                      left: 11,
                    ),
                    child:
                    Align(
                      alignment:
                      Alignment
                          .centerLeft,
                      child:
                      Container(
                        width: 2,
                        height: 25,
                        color:
                        TransportModuleColors
                            .borderGrey,
                      ),
                    ),
                  ),
                  _RouteLocationRow(
                    icon:
                    Icons
                        .location_on_rounded,
                    iconColor:
                    TransportModuleColors
                        .busColor,
                    label:
                    'To',
                    title:
                    destination
                        .name,
                    subtitle:
                    destination
                        .address,
                  ),
                ],
              ),
            ),
            const SizedBox(
              height: 18,
            ),
            Container(
              width:
              double.infinity,
              padding:
              const EdgeInsets
                  .all(
                22,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.white,
                borderRadius:
                BorderRadius
                    .circular(
                  18,
                ),
              ),
              child:
              const Column(
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      3,
                      color:
                      TransportModuleColors
                          .brightBlue,
                    ),
                  ),
                  SizedBox(
                    height: 14,
                  ),
                  Text(
                    'Preparing transportation recommendations...',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      color:
                      TransportModuleColors
                          .darkText,
                      fontSize:
                      14,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                  SizedBox(
                    height: 6,
                  ),
                  Text(
                    'The recommendation services will use the selected destination coordinates and transportation database.',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      color:
                      TransportModuleColors
                          .greyText,
                      fontSize:
                      11,
                      height:
                      1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteLocationRow
    extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String title;
  final String subtitle;

  const _RouteLocationRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
          const EdgeInsets
              .only(
            top: 2,
          ),
          child: Icon(
            icon,
            color:
            iconColor,
            size: 24,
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
                label,
                style:
                const TextStyle(
                  color:
                  TransportModuleColors
                      .greyText,
                  fontSize:
                  11,
                  fontWeight:
                  FontWeight
                      .w600,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                title,
                style:
                const TextStyle(
                  color:
                  TransportModuleColors
                      .darkText,
                  fontSize:
                  14,
                  fontWeight:
                  FontWeight
                      .w700,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                subtitle,
                style:
                const TextStyle(
                  color:
                  TransportModuleColors
                      .greyText,
                  fontSize:
                  10.5,
                  height:
                  1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}