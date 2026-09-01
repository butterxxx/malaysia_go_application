import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'login_page.dart';
import 'main_homepage.dart';
import 'admin_homepage.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;

  Session? _session;
  String? _role;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _session =
        DatabaseLink.client.auth.currentSession;

    _refreshAuthState();

    _authSubscription =
        DatabaseLink.client.auth.onAuthStateChange.listen(
              (AuthState data) async {
            await _refreshAuthState(
              session: data.session,
            );
          },
          onError: (
              Object error,
              StackTrace stackTrace,
              ) {
            debugPrint(
              'Auth state error: $error',
            );
          },
        );
  }

  Future<void> _refreshAuthState({
    Session? session,
  }) async {
    if (!mounted) return;

    final activeSession =
        session ??
            DatabaseLink.client.auth.currentSession;

    // No Supabase session -> show LoginPage.
    if (activeSession == null) {
      setState(() {
        _session = null;
        _role = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = activeSession.user;

      final profile = await DatabaseLink.client
          .from('profiles')
          .select('id, role')
          .eq('id', user.id)
          .maybeSingle();

      if (profile == null) {
        // A valid auth account without a public profile
        // should not enter the application.
        await DatabaseLink.client.auth.signOut();

        if (!mounted) return;

        setState(() {
          _session = null;
          _role = null;
          _isLoading = false;
        });
        return;
      }

      final role =
      (profile['role'] as String? ?? 'user')
          .trim()
          .toLowerCase();

      // Only allow known application roles.
      if (role != 'user' && role != 'admin') {
        await DatabaseLink.client.auth.signOut();

        if (!mounted) return;

        setState(() {
          _session = null;
          _role = null;
          _isLoading = false;
        });
        return;
      }

      if (!mounted) return;

      setState(() {
        _session = activeSession;
        _role = role;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Unable to load user role: $e',
      );

      if (!mounted) return;

      // Do not accidentally route an unknown role
      // to the user homepage.
      setState(() {
        _session = activeSession;
        _role = null;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF064A86),
          ),
        ),
      );
    }

    // Not logged in
    if (_session == null) {
      return const LoginPage();
    }

    // Admin
    if (_role == 'admin') {
      return const AdminHomePage();
    }

    // Normal user
    if (_role == 'user') {
      return const MalaysiaGoHomePage();
    }

    // Session exists but role could not be loaded.
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: Color(0xFF064A86),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Unable to load your account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF102257),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please check your connection and try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF7A8499),
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () {
                    _refreshAuthState();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                    const Color(0xFF064A86),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Try Again'),
                ),
                TextButton(
                  onPressed: () async {
                    await DatabaseLink.client.auth
                        .signOut();
                  },
                  child: const Text('Back to Login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
