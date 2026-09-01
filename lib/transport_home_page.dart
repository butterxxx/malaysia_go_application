import 'package:flutter/material.dart';

import 'widgets/bottom_navbar.dart';
import 'widgets/transport_homepage_widget.dart';

class TransportHomePage extends StatefulWidget {
  const TransportHomePage({super.key});

  @override
  State<TransportHomePage> createState() => _TransportHomePageState();
}

class _TransportHomePageState extends State<TransportHomePage> {
  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();

  String selectedLocation = 'Kuala Lumpur, Malaysia';
  int _bottomIndex = 0;

  @override
  void initState() {
    super.initState();

    searchController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  void _showComingSoon(String name) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$name page'),
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openPage(String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TransportPlaceholderPage(
          title: title,
        ),
      ),
    );
  }

  void _searchDestination() {
    final String destination = searchController.text.trim();

    if (destination.isEmpty) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a destination.',
            style: TextStyle(
              fontSize: 14,
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );

      searchFocusNode.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TransportSearchResultPage(
          destination: destination,
          currentLocation: selectedLocation,
        ),
      ),
    );
  }

  void _openNotifications() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            30,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8DDE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 22),
                const Row(
                  children: [
                    Icon(
                      Icons.notifications_rounded,
                      color: TransportHomeColors.primaryBlue,
                      size: 27,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Notifications',
                      style: TextStyle(
                        color: TransportHomeColors.darkText,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF2FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    color: TransportHomeColors.brightBlue,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  'No new notifications',
                  style: TextStyle(
                    color: TransportHomeColors.darkText,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Transportation updates and travel alerts\nwill appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: TransportHomeColors.greyText,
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

  void _openLocationSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            28,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8DDE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 22),
                const Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      color: TransportHomeColors.primaryBlue,
                      size: 27,
                    ),
                    SizedBox(width: 9),
                    Text(
                      'Select Location',
                      style: TextStyle(
                        color: TransportHomeColors.darkText,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                _locationOption(
                  title: 'Kuala Lumpur',
                  subtitle: 'Kuala Lumpur, Malaysia',
                  icon: Icons.location_city_rounded,
                ),
                _locationOption(
                  title: 'KL Sentral',
                  subtitle: 'KL Sentral, Kuala Lumpur',
                  icon: Icons.train_rounded,
                ),
                _locationOption(
                  title: 'KLCC',
                  subtitle: 'KLCC, Kuala Lumpur',
                  icon: Icons.apartment_rounded,
                ),
                _locationOption(
                  title: 'Bukit Bintang',
                  subtitle: 'Bukit Bintang, Kuala Lumpur',
                  icon: Icons.shopping_bag_rounded,
                ),
                _locationOption(
                  title: 'Batu Caves',
                  subtitle: 'Batu Caves, Selangor',
                  icon: Icons.place_rounded,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _locationOption({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool selected = selectedLocation == subtitle;

    return InkWell(
      onTap: () {
        setState(() {
          selectedLocation = subtitle;
        });

        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(
          bottom: 5,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 11,
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: TransportHomeColors.primaryBlue,
                size: 23,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: TransportHomeColors.darkText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: TransportHomeColors.greyText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF18B66C),
                size: 23,
              ),
          ],
        ),
      ),
    );
  }

  void _handleBottomNavigation(int index) {
    if (index == 0) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      return;
    }

    setState(() {
      _bottomIndex = index;
    });

    switch (index) {
      case 1:
        _showComingSoon('Explore');
        break;

      case 2:
        _showComingSoon('Scan AR');
        break;

      case 3:
        _showComingSoon('Community');
        break;

      case 4:
        _showComingSoon('Rewards');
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
      backgroundColor: TransportHomeColors.pageBackground,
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
                padding: const EdgeInsets.only(
                  bottom: 112,
                ),
                child: Column(
                  children: [
                    TransportHeader(
                      onNotificationTap: _openNotifications,
                    ),
                    Transform.translate(
                      offset: const Offset(
                        0,
                        -27,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        child: TransportSearchLocationCard(
                          controller: searchController,
                          focusNode: searchFocusNode,
                          location: selectedLocation,
                          onSearch: _searchDestination,
                          onLocationTap: _openLocationSelector,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(
                        0,
                        -10,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        child: TransportFeatureGrid(
                          onRecommendationTap: () {
                            _openPage(
                              'Transportation Recommendation',
                            );
                          },
                          onNearbyTap: () {
                            _openPage(
                              'Nearby Transportation',
                            );
                          },
                          onOptimizerTap: () {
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
                      padding: const EdgeInsets.fromLTRB(
                        14,
                        2,
                        14,
                        14,
                      ),
                      child: TransportExploreBanner(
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
              alignment: Alignment.bottomCenter,
              child: MalaysiaGoBottomNavBar(
                currentIndex: _bottomIndex,
                onTap: _handleBottomNavigation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransportPlaceholderPage extends StatelessWidget {
  final String title;

  const TransportPlaceholderPage({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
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
            size: 20,
            color: TransportHomeColors.primaryBlue,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: TransportHomeColors.primaryBlue,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Center(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: TransportHomeColors.darkText,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class TransportSearchResultPage extends StatelessWidget {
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
      backgroundColor: const Color(0xFFF7F9FC),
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
            size: 20,
            color: TransportHomeColors.primaryBlue,
          ),
        ),
        title: const Text(
          'Transportation Recommendation',
          style: TextStyle(
            color: TransportHomeColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.radio_button_checked_rounded,
                        color: TransportHomeColors.brightBlue,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'From',
                              style: TextStyle(
                                color: TransportHomeColors.greyText,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              currentLocation,
                              style: const TextStyle(
                                color: TransportHomeColors.darkText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.only(
                      left: 11,
                      top: 6,
                      bottom: 6,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        height: 30,
                        child: VerticalDivider(
                          color: Color(0xFFB7C4D8),
                          thickness: 1,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFFF5366),
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'To',
                              style: TextStyle(
                                color: TransportHomeColors.greyText,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              destination,
                              style: const TextStyle(
                                color: TransportHomeColors.darkText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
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
            const SizedBox(height: 22),
            const Text(
              'Route recommendations will be displayed here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TransportHomeColors.greyText,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}