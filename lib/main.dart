import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';

// App routes
import 'utils/app_routes.dart';

// Pages used by named routes
import 'views/ar_heritage_home_page.dart';
import 'views/community_home_page.dart';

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

class MalaysiaGoApp extends StatelessWidget {
  const MalaysiaGoApp({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Malaysia GO',

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Arial',

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(
            0xFF064A86,
          ),
        ),
      ),

      // =========================================================
      // NAMED ROUTES
      // =========================================================

      routes: {
        AppRoutes.arHeritage: (context) =>
        const ARHeritageHomePage(),

        AppRoutes.community: (context) =>
        const CommunityHomePage(),
      },

      // =========================================================
      // AUTH GATE
      // =========================================================

      home: const AuthGate(),
    );
  }
}