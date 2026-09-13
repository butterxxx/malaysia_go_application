import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'auth_gate.dart';
import 'reset_password_page.dart';

final GlobalKey<NavigatorState> navigatorKey =
GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ============================================================
  // LOAD ENVIRONMENT VARIABLES
  // ============================================================
  await dotenv.load(
    fileName: '.env',
  );

  // ============================================================
  // INITIALIZE SUPABASE
  // ============================================================
  await DatabaseLink.initialize();

  // ============================================================
  // RUN APP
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
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();

    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen(
              (data) {
            final event = data.event;

            if (event == AuthChangeEvent.passwordRecovery) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                navigatorKey.currentState?.push(
                  MaterialPageRoute(
                    builder: (_) =>
                    const ResetPasswordPage(),
                  ),
                );
              });
            }
          },
        );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return MaterialApp(
      navigatorKey: navigatorKey,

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
          const Color(
            0xFF064A86,
          ),
        ),
      ),

      // ========================================================
      // AUTH GATE
      // ========================================================
      // Controls:
      // - Login
      // - User
      // - Admin
      home: const AuthGate(),
    );
  }
}