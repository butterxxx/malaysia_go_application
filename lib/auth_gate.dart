import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'login_page.dart';
import 'views/main_homepage.dart';
//import 'admin_homepage.dart';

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

    _loadUserRole();

    _authSubscription =
        DatabaseLink.client.auth
            .onAuthStateChange
            .listen(
              (AuthState data) async {
            _session = data.session;

            await _loadUserRole();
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

  // =====================================================
  // LOAD USER ROLE
  // =====================================================

  Future<void> _loadUserRole() async {
    if (!mounted) return;

    final session =
        DatabaseLink.client.auth.currentSession;

    // No session = not logged in
    if (session == null) {
      setState(() {
        _session = null;
        _role = null;
        _isLoading = false;
      });

      return;
    }

    try {
      setState(() {
        _isLoading = true;
      });

      final user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        setState(() {
          _session = null;
          _role = null;
          _isLoading = false;
        });

        return;
      }

      // Read role from profiles
      final profile = await DatabaseLink.client
          .from('profiles')
          .select(
        'id, role',
      )
          .eq('id', user.id)
          .maybeSingle();

      if (profile == null) {
        // Profile missing, don't allow login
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

      if (!mounted) return;

      setState(() {
        _session = session;
        _role = role;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Unable to load user role: $e',
      );

      if (!mounted) return;

      setState(() {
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
    // Loading session / role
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

    // ===============================================
    // NO SESSION → LOGIN
    // ===============================================

    if (_session == null) {
      return const LoginPage();
    }

    // ===============================================
    // ADMIN
    // ===============================================

    if (_role == 'admin') {
      //return const AdminHomePage();
    }

    // ===============================================
    // USER
    // ===============================================

    return const MalaysiaGoHomePage();
  }
}