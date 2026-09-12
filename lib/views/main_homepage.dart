import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:malaysia_go_application/explore_page.dart';
import 'package:malaysia_go_application/game_hub_page.dart';
import 'package:malaysia_go_application/redemption_reward.dart';

import '../../controllers/main_home_controller.dart';
import '../../models/main_home_model.dart';
import '../../utils/app_navigation.dart';
import '../../widgets/bottom_navbar.dart';
import '../../widgets/main_homepage_widget.dart';
import 'transport_home_page.dart';
import '../../widgets/redemption_reward.dart'; // Adjust path to match your folder structure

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
  // FLOATING GAME BUTTON
  // ============================================================

  static const double _gameIconSize = 64;

  // null = use the default position on first build.
  Offset? _gameIconPosition;

  // Used so the button behaves like an AssistiveTouch-style button.
  bool _isDraggingGameIcon = false;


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
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const RewardRedemptionPage(), // Fixed: Changed from _RewardRedemptionPageState()
          ),
        );
        return;
    }
  }


  // ============================================================
  // GAME HUB
  // ============================================================

  Future<void> _openGameHub() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const GameHubPage(),
      ),
    );
  }


  // ============================================================
  // FLOATING GAME BUTTON POSITION HELPERS
  // ============================================================

  Offset _defaultGameIconPosition(
    BoxConstraints constraints,
  ) {
    final double maxX =
        constraints.maxWidth -
            _gameIconSize -
            12;

    // Put it around the right side of the Exploration Map.
    final double defaultY =
        constraints.maxHeight *
            0.49;

    final double maxY =
        constraints.maxHeight -
            _gameIconSize -
            118;

    return Offset(
      maxX.clamp(
        12.0,
        double.infinity,
      ),
      defaultY.clamp(
        12.0,
        maxY > 12
            ? maxY
            : 12.0,
      ),
    );
  }


  Offset _clampGameIconPosition(
    Offset position,
    BoxConstraints constraints,
  ) {
    const double sideMargin = 8;

    // Leave some room above the bottom navigation bar.
    const double bottomReservedSpace = 110;

    final double maxX =
        constraints.maxWidth -
            _gameIconSize -
            sideMargin;

    final double maxY =
        constraints.maxHeight -
            _gameIconSize -
            bottomReservedSpace;

    return Offset(
      position.dx.clamp(
        sideMargin,
        maxX > sideMargin
            ? maxX
            : sideMargin,
      ),
      position.dy.clamp(
        sideMargin,
        maxY > sideMargin
            ? maxY
            : sideMargin,
      ),
    );
  }


  void _moveGameIcon(
    DragUpdateDetails details,
    BoxConstraints constraints,
  ) {
    final Offset current =
        _gameIconPosition ??
            _defaultGameIconPosition(
              constraints,
            );

    final Offset next =
        current +
            details.delta;

    setState(() {
      _gameIconPosition =
          _clampGameIconPosition(
        next,
        constraints,
      );
    });
  }


  void _snapGameIconToNearestSide(
    BoxConstraints constraints,
  ) {
    final Offset current =
        _gameIconPosition ??
            _defaultGameIconPosition(
              constraints,
            );

    const double sideMargin = 8;

    final double rightX =
        constraints.maxWidth -
            _gameIconSize -
            sideMargin;

    final double centreX =
        constraints.maxWidth /
            2;

    final double snappedX =
        current.dx +
                    (_gameIconSize /
                        2) <
                centreX
            ? sideMargin
            : rightX;

    setState(() {
      _gameIconPosition =
          _clampGameIconPosition(
        Offset(
          snappedX,
          current.dy,
        ),
        constraints,
      );

      _isDraggingGameIcon =
          false;
    });
  }


  // ============================================================
  // GAME HUB BUTTON
  // ============================================================

  Widget _buildGameHubButton() {
    return Material(
      color:
          Colors.white,
      elevation:
          _isDraggingGameIcon
              ? 8
              : 5,
      shadowColor:
          Colors.black.withOpacity(
        _isDraggingGameIcon
            ? 0.24
            : 0.18,
      ),
      shape:
          const CircleBorder(),
      child: InkWell(
        onTap:
            _openGameHub,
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
              width:
                  2,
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
    );
  }


  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          Colors.white,
      extendBody:
          true,
      body:
          SafeArea(
        bottom:
            false,
        child:
            LayoutBuilder(
          builder: (
            context,
            constraints,
          ) {
            final Offset position =
                _clampGameIconPosition(
              _gameIconPosition ??
                  _defaultGameIconPosition(
                    constraints,
                  ),
              constraints,
            );

            return Stack(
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
                // DRAGGABLE GAME HUB BUTTON
                //
                // Like an AssistiveTouch button:
                // - Tap -> open Game Hub
                // - Drag -> move anywhere on screen
                // - Release -> snap to left/right edge
                // ======================================================

                Positioned(
                  left:
                      position.dx,
                  top:
                      position.dy,
                  child:
                      GestureDetector(
                    behavior:
                        HitTestBehavior
                            .translucent,

                    onPanStart: (_) {
                      setState(() {
                        _isDraggingGameIcon =
                            true;
                      });
                    },

                    onPanUpdate: (
                      details,
                    ) {
                      _moveGameIcon(
                        details,
                        constraints,
                      );
                    },

                    onPanEnd: (_) {
                      _snapGameIconToNearestSide(
                        constraints,
                      );
                    },

                    onPanCancel: () {
                      setState(() {
                        _isDraggingGameIcon =
                            false;
                      });
                    },

                    child:
                        _buildGameHubButton(),
                  ),
                ),


                // ======================================================
                // ORIGINAL BOTTOM NAVIGATION
                // ======================================================

                const Align(
                  alignment:
                      Alignment.bottomCenter,
                  child:
                      MalaysiaGoBottomNavBar(
                    currentIndex:
                        0,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
