import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Supabase must be initialized BEFORE AuthGate reads currentSession.
  await DatabaseLink.initialize();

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
      title: 'Malaysia GO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Arial',
        colorScheme: ColorScheme.fromSeed(
          seedColor:
          const Color(0xFF064A86),
        ),
      ),

      // AuthGate handles:
      // no session -> LoginPage
      // user       -> MalaysiaGoHomePage
      // admin      -> AdminHomePage
      home: const AuthGate(),
    );
  }
}
