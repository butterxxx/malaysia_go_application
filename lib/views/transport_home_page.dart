import 'package:flutter/material.dart';

import '../controllers/transport_home_controller.dart';
import '../models/transport_location_model.dart';
import '../services/transport_gtfs_service.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/bottom_navbar.dart';
import '../widgets/transport_homepage_widget.dart';
import 'nearby_transport_facility_page.dart';
import 'transport_multi_destination_page.dart';
import 'transport_recommendation_page.dart';

class TransportHomePage extends StatefulWidget {
  const TransportHomePage({super.key});

  @override
  State<TransportHomePage> createState() => _TransportHomePageState();
}

class _TransportHomePageState extends State<TransportHomePage> {
  late final TransportHomeController controller;

  final TransportGtfsService gtfsService = TransportGtfsService();

  @override
  void initState() {
    super.initState();

    controller = TransportHomeController();

    controller.addListener(_refresh);

    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _detectLocation() async {
    final String? error = await controller.detectCurrentLocation();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showMessage(error);
    }
  }

  Future<bool> _detectLocationFromSheet() async {
    final String? error = await controller.detectCurrentLocation();

    if (!mounted) {
      return false;
    }

    if (error != null) {
      _showMessage(error);

      return false;
    }

    return true;
  }

  Future<void> _searchDestination() async {
    final String value = controller.searchController.text.trim();

    if (value.isEmpty) {
      _showMessage('Please enter a destination.');

      controller.searchFocusNode.requestFocus();

      return;
    }

    if (!controller.hasCurrentLocation) {
      _showMessage('Please set your current location first.');

      _openEditLocation();

      return;
    }

    FocusScope.of(context).unfocus();

    TransportLocationModel? destination;

    try {
      destination = await controller.resolveDestination();
    } catch (_) {
      if (mounted) {
        _showMessage('Unable to find this destination.');
      }

      return;
    }

    if (!mounted) {
      return;
    }

    if (destination == null) {
      _showMessage('Destination could not be found.');

      return;
    }

    _openRecommendation(destination);
  }

  void _selectDestination(TransportLocationModel location) {
    controller.selectDestination(location);

    FocusScope.of(context).unfocus();

    if (!controller.hasCurrentLocation) {
      _showMessage('Please set your current location first.');

      _openEditLocation();

      return;
    }

    _openRecommendation(location);
  }

  void _openRecommendation(TransportLocationModel destination) {
    final TransportLocationModel? origin = controller.currentLocation;

    if (origin == null) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportRecommendationPage(
          originName: origin.name,
          originLatitude: origin.latitude,
          originLongitude: origin.longitude,
          destinationName: destination.name,
          destinationLatitude: destination.latitude,
          destinationLongitude: destination.longitude,
        ),
      ),
    );
  }

  void _openMultiDestination() {
    final TransportLocationModel? origin = controller.currentLocation;

    if (origin == null) {
      _showMessage('Please set your current location first.');

      _openEditLocation();

      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportMultiDestinationPage(initialOrigin: origin),
      ),
    );
  }

  void _openEditLocation() {
    controller.prepareManualLocationEditor();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return _EditCurrentLocationSheet(
          controller: controller,
          onUseDetectedLocation: () async {
            final bool success = await _detectLocationFromSheet();

            if (!success) {
              return;
            }

            if (sheetContext.mounted) {
              Navigator.pop(sheetContext);
            }
          },
          onSuggestionSelected: (TransportLocationModel location) {
            controller.setManualLocation(location);

            if (sheetContext.mounted) {
              Navigator.pop(sheetContext);
            }
          },
          onSaveManual: () async {
            final String? error = await controller.resolveManualLocation();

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
          },
        );
      },
    );
  }

  void _openNotifications() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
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
      },
    );
  }

  void _openPlaceholder(String title) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TransportPlaceholderPage(title: title)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: TransportModuleColors.pageBackground,
      extendBody: true,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 112),
                child: Column(
                  children: [
                    TransportHeader(
                      onBackTap: () {
                        Navigator.maybePop(context);
                      },
                      onNotificationTap: _openNotifications,
                    ),
                    Transform.translate(
                      offset: const Offset(0, -27),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: TransportSearchLocationCard(
                          controller: controller.searchController,
                          focusNode: controller.searchFocusNode,
                          location: controller.currentLocationName,
                          isDetectingLocation: controller.isDetectingLocation,
                          isSearchingSuggestions:
                              controller.isSearchingDestination,
                          isResolvingDestination:
                              controller.isResolvingDestination,
                          suggestions: controller.destinationSuggestions,
                          onDestinationChanged: controller.onDestinationChanged,
                          onSuggestionTap: _selectDestination,
                          onSearch: _searchDestination,
                          onClearSearch: controller.clearDestination,
                          onLocationTap: _openEditLocation,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: TransportTravelTools(
                          onNearbyTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const NearbyTransportFacilityPage(),
                              ),
                            );
                          },
                          onMultiDestinationTap: _openMultiDestination,
                          onSavedTap: () {
                            _openPlaceholder('Saved Routes & History');
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                      child: TransportExploreBanner(
                        onTap: () {
                          _openPlaceholder('Explore Malaysia');
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!keyboardVisible)
              const Align(
                alignment: Alignment.bottomCenter,
                child: MalaysiaGoBottomNavBar(currentIndex: -1),
              ),
          ],
        ),
      ),
    );
  }
}

class _EditCurrentLocationSheet extends StatelessWidget {
  final TransportHomeController controller;

  final Future<void> Function() onUseDetectedLocation;

  final ValueChanged<TransportLocationModel> onSuggestionSelected;

  final Future<void> Function() onSaveManual;

  const _EditCurrentLocationSheet({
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

class TransportPlaceholderPage extends StatelessWidget {
  final String title;

  const TransportPlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TransportModuleColors.pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: TransportModuleColors.primaryBlue,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Center(
        child: Text(
          title,
          style: const TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
