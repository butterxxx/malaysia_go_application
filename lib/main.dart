import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';

// App routes
import 'utils/app_routes.dart';

// Pages used by named routes
import 'views/ar_heritage_home_page.dart';
import 'views/community_home_page.dart';
import 'views/post_detail_page.dart';
import 'views/tourist_profile_page.dart';

// ============================================================
// GLOBAL NAVIGATOR KEY
// ============================================================

final GlobalKey<NavigatorState> navigatorKey =
GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ============================================================
  // LOAD .env FIRST
  // ============================================================

  await dotenv.load(
    fileName: '.env',
  );

  // ============================================================
  // INITIALIZE SUPABASE
  // ============================================================

  await DatabaseLink.initialize();

  // ============================================================
  // START APP
  // ============================================================

  runApp(
    const MalaysiaGoApp(),
  );
}

class MalaysiaGoApp extends StatefulWidget {
  const MalaysiaGoApp({
    super.key,
  });

  @override
  State<MalaysiaGoApp> createState() =>
      _MalaysiaGoAppState();
}

class _MalaysiaGoAppState
    extends State<MalaysiaGoApp> {
  final AppLinks _appLinks =
  AppLinks();

  StreamSubscription<Uri>?
  _linkSubscription;

  @override
  void initState() {
    super.initState();

    _initDeepLinks();
  }

  // ============================================================
  // INITIALIZE DEEP LINKS
  // ============================================================

  Future<void> _initDeepLinks() async {
    // ----------------------------------------------------------
    // APP IS ALREADY OPEN
    // ----------------------------------------------------------

    _linkSubscription =
        _appLinks.uriLinkStream.listen(
              (uri) {
            _handleDeepLink(
              uri,
            );
          },
        );

    // ----------------------------------------------------------
    // APP WAS CLOSED AND OPENED USING DEEP LINK
    // ----------------------------------------------------------

    final Uri? initialUri =
    await _appLinks.getInitialLink();

    if (initialUri != null) {
      WidgetsBinding.instance
          .addPostFrameCallback(
            (_) {
          _handleDeepLink(
            initialUri,
          );
        },
      );
    }
  }

  // ============================================================
  // HANDLE DEEP LINK
  // ============================================================

  void _handleDeepLink(
      Uri uri,
      ) {
    debugPrint(
      'Deep Link Received: $uri',
    );

    if (uri.scheme !=
        'malaysiago') {
      return;
    }

    // ==========================================================
    // POST
    // malaysiago://post/<postId>
    // ==========================================================

    if (uri.host == 'post' &&
        uri.pathSegments.isNotEmpty) {
      final String postId =
          uri.pathSegments.first;

      navigatorKey.currentState
          ?.push(
        MaterialPageRoute(
          builder: (_) =>
              PostDetailPage(
                postId:
                postId,
              ),
        ),
      );

      return;
    }

    // ==========================================================
    // FRIEND PROFILE
    // malaysiago://friend/<userId>
    // ==========================================================

    if (uri.host == 'friend' &&
        uri.pathSegments.isNotEmpty) {
      final String userId =
          uri.pathSegments.first;

      navigatorKey.currentState
          ?.push(
        MaterialPageRoute(
          builder: (_) =>
              TouristProfilePage(
                userId:
                userId,
              ),
        ),
      );

      return;
    }

    // ==========================================================
    // RESET PASSWORD
    // malaysiago://reset-password
    //
    // Keep your existing reset-password handling if you already
    // handle this somewhere else.
    // ==========================================================

    if (uri.host ==
        'reset-password') {
      debugPrint(
        'Reset password deep link received.',
      );

      return;
    }
  }

  @override
  void dispose() {
    _linkSubscription
        ?.cancel();

    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return MaterialApp(
      navigatorKey:
      navigatorKey,

      debugShowCheckedModeBanner:
      false,

      title:
      'Malaysia GO',

      theme: ThemeData(
        useMaterial3:
        true,

        scaffoldBackgroundColor:
        Colors.white,

        fontFamily:
        'Arial',

        colorScheme:
        ColorScheme.fromSeed(
          seedColor:
          const Color(
            0xFF064A86,
          ),
        ),
      ),

      // =========================================================
      // NAMED ROUTES
      // =========================================================

      routes: {
        AppRoutes.arHeritage:
            (context) =>
        const ARHeritageHomePage(),

        AppRoutes.community:
            (context) =>
        const CommunityHomePage(),
      },

      // =========================================================
      // AUTH GATE
      // =========================================================

      home:
      const AuthGate(),
    );
  }
}