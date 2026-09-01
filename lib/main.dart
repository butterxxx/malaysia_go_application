import 'package:flutter/material.dart';
import 'welcome_page.dart';
import 'database/database_link.dart';

Future<void> main() async {
  // Make sure Flutter is initialized before using plugins
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await DatabaseLink.initialize();

  // Start Malaysia GO
  runApp(const MalaysiaGoApp());
}

class MalaysiaGoApp extends StatelessWidget {
  const MalaysiaGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Malaysia GO',

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,

        // App font
        fontFamily: 'Arial',

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF064A86),
        ),
      ),

      // First page when app starts
      home: const WelcomePage(),
    );
  }
}