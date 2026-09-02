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

  // ============================================================
  // GAME HUB
  // ============================================================

  bool _isGameHubOpen = false;

  // Keep this close to the size of the Cultural Discovery icon.
  static const double _gameIconSize = 64;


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


  // ============================================================
  // COMING SOON MESSAGE
  // ============================================================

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


  // ============================================================
  // HOME FEATURE NAVIGATION
  // ============================================================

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


  // ============================================================
  // GAME HUB
  // ============================================================

  void _toggleGameHub() {
    setState(() {
      _isGameHubOpen =
          !_isGameHubOpen;
    });
  }


  void _closeGameHub() {
    if (!_isGameHubOpen) {
      return;
    }

    setState(() {
      _isGameHubOpen = false;
    });
  }


  void _openQuiz() {
    _closeGameHub();

    // Replace this with Navigator.push when linking your quiz page.
    _showComingSoon(
      'Quiz',
    );
  }


  void _openMiniChallenge() {
    _closeGameHub();

    // Replace this with Navigator.push when linking your mini challenge page.
    _showComingSoon(
      'Mini Challenge',
    );
  }


  void _openNfcHunt() {
    _closeGameHub();

    // Replace this with Navigator.push when linking your NFC page.
    _showComingSoon(
      'NFC Hunt',
    );
  }


  // ============================================================
  // GAME HUB BUTTON
  // ============================================================

  Widget _buildGameHubButton() {
    return Column(
      mainAxisSize:
          MainAxisSize.min,
      children: [
        Material(
          color:
              Colors.white,
          elevation: 5,
          shadowColor:
              Colors.black.withOpacity(
            0.18,
          ),
          shape:
              const CircleBorder(),
          child: InkWell(
            onTap:
                _toggleGameHub,
            customBorder:
                const CircleBorder(),
            child: Container(
              width:
                  _gameIconSize,
              height:
                  _gameIconSize,
              padding:
                  const EdgeInsets.all(
                3,
              ),
              decoration:
                  BoxDecoration(
                shape:
                    BoxShape.circle,
                border:
                    Border.all(
                  color:
                      const Color(
                    0xFFBBD8FF,
                  ),
                  width: 2,
                ),
              ),
              child:
                  ClipOval(
                child:
                    Image.asset(
                  'assets/images/game_icon.png',
                  fit:
                      BoxFit.cover,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(
          height: 5,
        ),

        GestureDetector(
          onTap:
              _toggleGameHub,
          child:
              Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 5,
            ),
            decoration:
                BoxDecoration(
              color:
                  const Color(
                0xFF1267F4,
              ),
              borderRadius:
                  BorderRadius.circular(
                18,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                      Colors.black.withOpacity(
                    0.14,
                  ),
                  blurRadius:
                      7,
                  offset:
                      const Offset(
                    0,
                    3,
                  ),
                ),
              ],
            ),
            child:
                Row(
              mainAxisSize:
                  MainAxisSize.min,
              children: [
                const Text(
                  'Game Hub',
                  style:
                      TextStyle(
                    color:
                        Colors.white,
                    fontSize:
                        11.5,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),

                const SizedBox(
                  width: 3,
                ),

                AnimatedRotation(
                  turns:
                      _isGameHubOpen
                          ? 0.5
                          : 0,
                  duration:
                      const Duration(
                    milliseconds:
                        180,
                  ),
                  child:
                      const Icon(
                    Icons
                        .keyboard_arrow_down_rounded,
                    color:
                        Colors.white,
                    size:
                        17,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }


  // ============================================================
  // GAME HUB MENU
  // ============================================================

  Widget _buildGameHubMenu() {
    return Container(
      width: 210,
      decoration:
          BoxDecoration(
        color:
            Colors.white,
        borderRadius:
            BorderRadius.circular(
          17,
        ),
        border:
            Border.all(
          color:
              const Color(
            0xFFE4E9F3,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withOpacity(
              0.16,
            ),
            blurRadius:
                14,
            offset:
                const Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child:
          Column(
        mainAxisSize:
            MainAxisSize.min,
        children: [
          _buildGameMenuItem(
            icon:
                Icons.quiz_rounded,
            iconColor:
                const Color(
              0xFF8E54E9,
            ),
            iconBackground:
                const Color(
              0xFFF1E9FF,
            ),
            title:
                'Quiz',
            onTap:
                _openQuiz,
          ),

          const Divider(
            height: 1,
            thickness: 1,
            indent: 13,
            endIndent: 13,
            color:
                Color(
              0xFFEDF0F6,
            ),
          ),

          _buildGameMenuItem(
            icon:
                Icons.emoji_events_rounded,
            iconColor:
                const Color(
              0xFFFFA600,
            ),
            iconBackground:
                const Color(
              0xFFFFF2D2,
            ),
            title:
                'Mini Challenge',
            onTap:
                _openMiniChallenge,
          ),

          const Divider(
            height: 1,
            thickness: 1,
            indent: 13,
            endIndent: 13,
            color:
                Color(
              0xFFEDF0F6,
            ),
          ),

          _buildGameMenuItem(
            icon:
                Icons.contactless_rounded,
            iconColor:
                const Color(
              0xFF38B957,
            ),
            iconBackground:
                const Color(
              0xFFE5F8E9,
            ),
            title:
                'NFC Hunt',
            onTap:
                _openNfcHunt,
          ),
        ],
      ),
    );
  }


  Widget _buildGameMenuItem({
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color:
          Colors.transparent,
      child:
          InkWell(
        onTap:
            onTap,
        borderRadius:
            BorderRadius.circular(
          15,
        ),
        child:
            Padding(
          padding:
              const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 11,
          ),
          child:
              Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment:
                    Alignment.center,
                decoration:
                    BoxDecoration(
                  color:
                      iconBackground,
                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                ),
                child:
                    Icon(
                  icon,
                  color:
                      iconColor,
                  size: 20,
                ),
              ),

              const SizedBox(
                width: 11,
              ),

              Expanded(
                child:
                    Text(
                  title,
                  style:
                      const TextStyle(
                    color:
                        Color(
                      0xFF07156A,
                    ),
                    fontSize:
                        12.5,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),

              const Icon(
                Icons
                    .chevron_right_rounded,
                size: 18,
                color:
                    Color(
                  0xFF9AA6C0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final Size screen =
        MediaQuery.sizeOf(
      context,
    );

    return Scaffold(
      backgroundColor:
          Colors.white,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // ======================================================
            // ORIGINAL HOMEPAGE
            // ======================================================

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


            // ======================================================
            // TAP OUTSIDE TO CLOSE GAME HUB
            // ======================================================

            if (_isGameHubOpen)
              Positioned.fill(
                child:
                    GestureDetector(
                  behavior:
                      HitTestBehavior.translucent,
                  onTap:
                      _closeGameHub,
                  child:
                      const SizedBox.expand(),
                ),
              ),


            // ======================================================
            // GAME HUB
            //
            // Positioned over the right side of the Exploration Map.
            // ======================================================

            Positioned(
              right: 15,

              // Relative positioning makes it more suitable
              // for different phone heights.
              top:
                  screen.height *
                      0.49,

              child:
                  _buildGameHubButton(),
            ),


            // ======================================================
            // GAME HUB EXPANDED MENU
            // ======================================================

            if (_isGameHubOpen)
              Positioned(
                right: 15,
                top:
                    (screen.height *
                            0.49) +
                        103,
                child:
                    _buildGameHubMenu(),
              ),


            // ======================================================
            // ORIGINAL BOTTOM NAVIGATION
            // ======================================================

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