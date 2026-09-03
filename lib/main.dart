import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase first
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
      debugShowCheckedModeBanner: false,

      title: 'Malaysia GO',

      theme: ThemeData(
        useMaterial3: true,

        scaffoldBackgroundColor:
        Colors.white,

        fontFamily: 'Arial',

        colorScheme:
        ColorScheme.fromSeed(
          seedColor:
          const Color(0xFF064A86),
        ),
      ),

      // IMPORTANT:
      // AuthGate controls Login / User / Admin
      home: const AuthGate(),
    );
  }
}