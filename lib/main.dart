import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';
import 'utils/app_routes.dart';
import 'views/ar_heritage_home_page.dart';
import 'views/community_home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await DatabaseLink.initialize();

  runApp(
    const MalaysiaGoApp(),
  );
}

class MalaysiaGoApp
    extends StatelessWidget {
  const MalaysiaGoApp({
    super.key,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return MaterialApp(
      title: 'Malaysia GO',
      debugShowCheckedModeBanner:
      false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor:
        Colors.white,
        fontFamily: 'Arial',
        colorScheme:
        ColorScheme.fromSeed(
          seedColor:
          const Color(
            0xFF064A86,
          ),
        ),
      ),
      routes: {
        AppRoutes.arHeritage:
            (context) =>
        const ARHeritageHomePage(),
        AppRoutes.community:
            (context) =>
        const CommunityHomePage(),
      },
      home: const AuthGate(),
    );
  }
}