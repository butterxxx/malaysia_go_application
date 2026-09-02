import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:malaysia_go_application/explore_page.dart';

import '../../controllers/main_home_controller.dart';
import '../../models/main_home_model.dart';
import '../../utils/app_navigation.dart';
import '../../widgets/bottom_navbar.dart';
import '../../widgets/main_homepage_widget.dart';
import 'transport_home_page.dart';


class MalaysiaGoHomePage extends StatefulWidget {
  const MalaysiaGoHomePage({
    super.key,
  });

  @override
  State<MalaysiaGoHomePage> createState() =>
      _MalaysiaGoHomePageState();
}

class _MalaysiaGoHomePageState
    extends State<MalaysiaGoHomePage> {
  late final MainHomeController controller;

  @override
  void initState() {
    super.initState();

    controller =
        MainHomeController();

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor:
        Colors.transparent,
        statusBarIconBrightness:
        Brightness.dark,
        statusBarBrightness:
        Brightness.light,
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _showComingSoon(
      String name,
      ) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          '$name page',
        ),
        behavior:
        SnackBarBehavior.floating,
        duration:
        const Duration(
          milliseconds: 900,
        ),
      ),
    );
  }

  Future<void> _handleFeatureTap(
      HomeFeatureItem item,
      ) async {
    switch (item.type) {
      case HomeFeatureType
          .mobilityGuide:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const TransportHomePage(),
          ),
        );
        return;

      case HomeFeatureType.community:
        await AppNavigation
            .navigateBottomNav(
          context,
          3,
          0,
        );
        return;

      case HomeFeatureType.aiTravelPlan:
        _showComingSoon(
          'AI Travel Plan',
        );
        return;

      case HomeFeatureType.culturalDiscovery:
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const KyExplorePage(),
        ),
      );
      return;

      case HomeFeatureType.rewardsAchievements:
        _showComingSoon(
          'Rewards & Achievements',
        );
        return;
    }
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child:
              MainHomepageContent(
                controller:
                controller,
                onComingSoon:
                _showComingSoon,
                onFeatureTap:
                _handleFeatureTap,
              ),
            ),
            const Align(
              alignment:
              Alignment.bottomCenter,
              child:
              MalaysiaGoBottomNavBar(
                currentIndex: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}