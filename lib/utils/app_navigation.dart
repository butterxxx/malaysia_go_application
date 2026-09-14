import 'package:flutter/material.dart';

import 'app_routes.dart';

class AppNavigation {
  static Future<void> navigateBottomNav(
      BuildContext context,
      int index,
      int currentIndex,
      ) async {
    if (index == currentIndex && index != 2) {
      return;
    }

    switch (index) {
      case 0:
        Navigator.of(context).popUntil(
              (route) => route.isFirst,
        );
        return;

      case 1:
        _showUnavailable(
          context,
          'Explore',
        );
        return;

      case 2:
        Navigator.of(context).popUntil(
              (route) => route.isFirst,
        );

        await Navigator.of(context).pushNamed(
          AppRoutes.arHeritage,
        );
        return;

      case 3:
        Navigator.of(context).popUntil(
              (route) => route.isFirst,
        );

        await Navigator.of(context).pushNamed(
          AppRoutes.community,
        );
        return;

      case 4:
        _showUnavailable(
          context,
          'Rewards',
        );
        return;
    }
  }

  static void _showUnavailable(
      BuildContext context,
      String name,
      ) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$name page is not available yet.',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(
          milliseconds: 1000,
        ),
      ),
    );
  }
}