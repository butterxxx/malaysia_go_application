import 'package:flutter/material.dart';

import '../controllers/transport_home_controller.dart';
import '../models/transport_location_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/bottom_navbar.dart';
import '../widgets/transport_homepage_widget.dart';
import 'nearby_transport_facility_page.dart';
import 'transport_multi_destination_page.dart';
import 'transport_recommendation_page.dart';
import 'transport_saved_routes_page.dart';

class TransportHomePage extends StatefulWidget {
  const TransportHomePage({super.key});

  @override
  State<TransportHomePage> createState() => _TransportHomePageState();
}

class _TransportHomePageState extends State<TransportHomePage> {
  late final TransportHomeController controller;

  TransportLocationModel? _primaryDestination;

  final List<TransportLocationModel> _additionalDestinations = [];

  static const int _maximumDestinations = 5;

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

  List<TransportLocationModel> get _journeyDestinations {
    return [
      if (_primaryDestination != null) _primaryDestination!,
      ..._additionalDestinations,
    ];
  }

  bool get _canAddDestination {
    return _primaryDestination != null &&
        _journeyDestinations.length < _maximumDestinations;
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

  void _onPrimaryDestinationChanged(String value) {
    controller.onDestinationChanged(value);

    final TransportLocationModel? current = _primaryDestination;

    if (current == null) {
      return;
    }

    if (value.trim() == current.name.trim()) {
      return;
    }

    setState(() {
      _primaryDestination = null;
    });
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

    _setPrimaryDestination(destination);
  }

  void _selectDestination(TransportLocationModel location) {
    controller.selectDestination(location);

    FocusScope.of(context).unfocus();

    if (!controller.hasCurrentLocation) {
      _showMessage('Please set your current location first.');

      _openEditLocation();

      return;
    }

    _setPrimaryDestination(location);
  }

  void _setPrimaryDestination(TransportLocationModel destination) {
    final TransportLocationModel? origin = controller.currentLocation;

    if (origin != null && _samePlace(origin, destination)) {
      _showMessage(
        'The destination cannot be the same as your starting point.',
      );

      return;
    }

    final bool duplicated = _additionalDestinations.any((
      TransportLocationModel item,
    ) {
      return _samePlace(item, destination);
    });

    if (duplicated) {
      _showMessage('This destination has already been added.');

      return;
    }

    controller.selectDestination(destination);

    setState(() {
      _primaryDestination = destination;
    });
  }

  void _clearPrimaryDestination() {
    controller.clearDestination();

    setState(() {
      _primaryDestination = null;

      _additionalDestinations.clear();
    });
  }

  Future<void> _continueJourney() async {
    final TransportLocationModel? origin = controller.currentLocation;

    if (origin == null) {
      _showMessage('Please set your current location first.');

      _openEditLocation();

      return;
    }

    final TransportLocationModel? primary = _primaryDestination;

    if (primary == null) {
      await _searchDestination();

      return;
    }

    final List<TransportLocationModel> destinations = _journeyDestinations;

    FocusScope.of(context).unfocus();

    if (destinations.length == 1) {
      _openRecommendation(destinations.first);

      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportMultiDestinationPage(
          origin: origin,
          destinations: destinations,
        ),
      ),
    );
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

  Future<void> _openAddDestinationSheet() async {
    if (_primaryDestination == null) {
      _showMessage(
        'Please select your first destination before adding another destination.',
      );

      controller.searchFocusNode.requestFocus();

      return;
    }

    if (!_canAddDestination) {
      _showMessage('You can add up to $_maximumDestinations destinations.');

      return;
    }

    final TransportLocationModel primary = _primaryDestination!;

    controller.searchController.clear();

    controller.onDestinationChanged('');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return _AddDestinationSheet(
          controller: controller,
          destinationNumber: _journeyDestinations.length + 1,
          onSuggestionSelected: (TransportLocationModel location) {
            if (_addAdditionalDestination(location)) {
              Navigator.pop(sheetContext);
            }
          },
          onSearch: () async {
            final String value = controller.searchController.text.trim();

            if (value.isEmpty) {
              _showMessage('Please enter a destination.');

              return;
            }

            TransportLocationModel? location;

            try {
              location = await controller.resolveDestination();
            } catch (_) {
              if (mounted) {
                _showMessage('Unable to find this destination.');
              }

              return;
            }

            if (!mounted || location == null) {
              if (location == null) {
                _showMessage('Destination could not be found.');
              }

              return;
            }

            if (_addAdditionalDestination(location)) {
              if (sheetContext.mounted) {
                Navigator.pop(sheetContext);
              }
            }
          },
        );
      },
    );

    if (!mounted) {
      return;
    }

    controller.selectDestination(primary);

    FocusScope.of(context).unfocus();
  }

  bool _addAdditionalDestination(TransportLocationModel location) {
    final TransportLocationModel? origin = controller.currentLocation;

    if (origin != null && _samePlace(origin, location)) {
      _showMessage(
        'The destination cannot be the same as your starting point.',
      );

      return false;
    }

    final bool duplicated = _journeyDestinations.any((
      TransportLocationModel item,
    ) {
      return _samePlace(item, location);
    });

    if (duplicated) {
      _showMessage('This destination has already been added.');

      return false;
    }

    if (_journeyDestinations.length >= _maximumDestinations) {
      _showMessage('You can add up to $_maximumDestinations destinations.');

      return false;
    }

    setState(() {
      _additionalDestinations.add(location);
    });

    return true;
  }

  void _removeAdditionalDestination(int index) {
    if (index < 0 || index >= _additionalDestinations.length) {
      return;
    }

    setState(() {
      _additionalDestinations.removeAt(index);
    });
  }

  bool _samePlace(TransportLocationModel first, TransportLocationModel second) {
    return (first.latitude - second.latitude).abs() < 0.00001 &&
        (first.longitude - second.longitude).abs() < 0.00001;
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
                        child: Column(
                          children: [
                            TransportSearchLocationCard(
                              controller: controller.searchController,
                              focusNode: controller.searchFocusNode,
                              location: controller.currentLocationName,
                              isDetectingLocation:
                                  controller.isDetectingLocation,
                              isSearchingSuggestions:
                                  controller.isSearchingDestination,
                              isResolvingDestination:
                                  controller.isResolvingDestination,
                              suggestions: controller.destinationSuggestions,
                              onDestinationChanged:
                                  _onPrimaryDestinationChanged,
                              onSuggestionTap: _selectDestination,
                              onSearch: _searchDestination,
                              onClearSearch: _clearPrimaryDestination,
                              onLocationTap: _openEditLocation,
                            ),
                            if (_primaryDestination != null) ...[
                              const SizedBox(height: 10),
                              _JourneyDestinationCard(
                                primaryDestination: _primaryDestination!,
                                additionalDestinations: _additionalDestinations,
                                maximumDestinations: _maximumDestinations,
                                canAddDestination: _canAddDestination,
                                onAddDestination: _openAddDestinationSheet,
                                onRemovePrimary: _clearPrimaryDestination,
                                onRemoveAdditional:
                                    _removeAdditionalDestination,
                                onContinue: _continueJourney,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _TransportHomeTravelTools(
                          onNearbyTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const NearbyTransportFacilityPage(),
                              ),
                            );
                          },
                          onSavedTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const TransportSavedRoutesPage(),
                              ),
                            );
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

class _JourneyDestinationCard extends StatelessWidget {
  final TransportLocationModel primaryDestination;

  final List<TransportLocationModel> additionalDestinations;

  final int maximumDestinations;

  final bool canAddDestination;

  final VoidCallback onAddDestination;

  final VoidCallback onRemovePrimary;

  final ValueChanged<int> onRemoveAdditional;

  final VoidCallback onContinue;

  const _JourneyDestinationCard({
    required this.primaryDestination,
    required this.additionalDestinations,
    required this.maximumDestinations,
    required this.canAddDestination,
    required this.onAddDestination,
    required this.onRemovePrimary,
    required this.onRemoveAdditional,
    required this.onContinue,
  });

  int get destinationCount {
    return 1 + additionalDestinations.length;
  }

  @override
  Widget build(BuildContext context) {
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
                '$destinationCount/$maximumDestinations',
                style: const TextStyle(
                  color: TransportModuleColors.greyText,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DestinationItem(
            number: 1,
            location: primaryDestination,
            onRemove: onRemovePrimary,
          ),
          ...List<Widget>.generate(additionalDestinations.length, (int index) {
            return Padding(
              padding: const EdgeInsets.only(top: 7),
              child: _DestinationItem(
                number: index + 2,
                location: additionalDestinations[index],
                onRemove: () {
                  onRemoveAdditional(index);
                },
              ),
            );
          }),
          const SizedBox(height: 10),
          Row(
            children: [
              if (canAddDestination)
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
              if (canAddDestination) const SizedBox(width: 8),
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
                    destinationCount >= 2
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

class _AddDestinationSheet extends StatelessWidget {
  final TransportHomeController controller;

  final int destinationNumber;

  final ValueChanged<TransportLocationModel> onSuggestionSelected;

  final Future<void> Function() onSearch;

  const _AddDestinationSheet({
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
                      controller: controller.searchController,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: controller.onDestinationChanged,
                      onSubmitted: (_) {
                        onSearch();
                      },
                      decoration: InputDecoration(
                        hintText: 'Search another destination',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: TransportModuleColors.primaryBlue,
                        ),
                        suffixIcon: controller.isResolvingDestination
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
                  if (controller.isSearchingDestination)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(18, 8, 18, 0),
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: TransportModuleColors.brightBlue,
                        backgroundColor: Color(0xFFE8EDF6),
                      ),
                    ),
                  if (controller.destinationSuggestions.isNotEmpty)
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                        itemCount: controller.destinationSuggestions.length,
                        separatorBuilder: (context, index) {
                          return const Divider(height: 1);
                        },
                        itemBuilder: (context, index) {
                          final TransportLocationModel location =
                              controller.destinationSuggestions[index];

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
                  if (controller.destinationSuggestions.isEmpty)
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

class _TransportHomeTravelTools extends StatelessWidget {
  final VoidCallback onNearbyTap;

  final VoidCallback onSavedTap;

  const _TransportHomeTravelTools({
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
        Row(
          children: [
            Expanded(
              child: _HomeToolCard(
                image: 'assets/images/transport/nearby_transport_icon.png',
                title: 'Nearby Transport',
                subtitle: 'Stops & facilities',
                onTap: onNearbyTap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _HomeToolCard(
                image: 'assets/images/transport/saved_routes_icon.png',
                title: 'Saved Routes',
                subtitle: '& History',
                onTap: onSavedTap,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HomeToolCard extends StatelessWidget {
  final String image;

  final String title;

  final String subtitle;

  final VoidCallback onTap;

  const _HomeToolCard({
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
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 10,
                offset: Offset(0, 4),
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
                        fontSize: 12,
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
                        fontSize: 9.3,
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
