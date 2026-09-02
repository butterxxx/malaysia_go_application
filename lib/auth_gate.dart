import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'login_page.dart';
import 'views/main_homepage.dart';
import 'admin_homepage.dart';
import 'welcome_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
  });

  @override
  State<AuthGate> createState() {
    return _AuthGateState();
  }
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;

  Session? _session;
  String? _role;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    // Check current saved session when app starts.
    _refreshAuthState(
      DatabaseLink.client.auth.currentSession,
    );

    // Listen for login / logout changes.
    _authSubscription =
        DatabaseLink.client.auth.onAuthStateChange.listen(
              (AuthState data) {
            _refreshAuthState(
              data.session,
            );
          },
          onError: (Object error) {
            debugPrint(
              'Auth state error: $error',
            );
          },
        );
  }

  // =========================================================
  // REFRESH AUTH STATE
  // =========================================================

  Future<void> _refreshAuthState(
      Session? session,
      ) async {
    if (!mounted) {
      return;
    }

    // =======================================================
    // NO SESSION -> LOGIN PAGE
    // =======================================================

    if (session == null) {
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
      final user = session.user;

      // =====================================================
      // GET PROFILE ROLE
      // =====================================================

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'id, role',
      )
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      // =====================================================
      // PROFILE DOES NOT EXIST
      // =====================================================

      if (profile == null) {
        debugPrint(
          'Profile not found for ${user.email}',
        );

        await DatabaseLink.client.auth.signOut();

        if (!mounted) {
          return;
        }

        setState(() {
          _session = null;
          _role = null;
          _isLoading = false;
        });

        return;
      }

      // =====================================================
      // GET ROLE
      // =====================================================

      final String role =
      (profile['role'] as String? ?? 'user')
          .trim()
          .toLowerCase();

      debugPrint(
        '================================',
      );

      debugPrint(
        'LOGIN USER: ${user.email}',
      );

      debugPrint(
        'LOGIN ROLE: $role',
      );

      debugPrint(
        '================================',
      );

      // =====================================================
      // ONLY ACCEPT USER / ADMIN
      // =====================================================

      if (role != 'user' &&
          role != 'admin') {
        debugPrint(
          'Invalid role: $role',
        );

        await DatabaseLink.client.auth.signOut();

        if (!mounted) {
          return;
        }

        setState(() {
          _session = null;
          _role = null;
          _isLoading = false;
        });

        return;
      }

      // =====================================================
      // SAVE SESSION + ROLE
      // =====================================================

      if (!mounted) {
        return;
      }

      setState(() {
        _session = session;
        _role = role;
        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      debugPrint(
        'Profile database error: ${e.message}',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _session = session;
        _role = null;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Unable to load user role: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _session = session;
        _role = null;
        _isLoading = false;
      });
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _authSubscription?.cancel();

    super.dispose();
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    // =======================================================
    // LOADING
    // =======================================================

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(
              0xFF064A86,
            ),
          ),
        ),
      );
    }

    // =======================================================
    // NO SESSION -> LOGIN
    // =======================================================

    if (_session == null) {
      return const WelcomePage();
    }

    // =======================================================
    // ADMIN
    // =======================================================

    if (_role == 'admin') {
      return const AdminHomePage();
    }

    // =======================================================
    // USER
    // =======================================================

    if (_role == 'user') {
      return const MalaysiaGoHomePage();
    }

    // =======================================================
    // ROLE ERROR
    // =======================================================

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(
              24,
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                const Icon(
                  Icons
                      .error_outline_rounded,
                  size: 50,
                  color: Color(
                    0xFF064A86,
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                const Text(
                  'Unable to load your account.',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: Color(
                      0xFF102257,
                    ),
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                const Text(
                  'Please try again.',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: Color(
                      0xFF7A8499,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                ElevatedButton(
                  onPressed: () {
                    _refreshAuthState(
                      DatabaseLink
                          .client
                          .auth
                          .currentSession,
                    );
                  },
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    const Color(
                      0xFF064A86,
                    ),
                    foregroundColor:
                    Colors.white,
                  ),
                  child: const Text(
                    'Try Again',
                  ),
                ),

                TextButton(
                  onPressed: () async {
                    await DatabaseLink
                        .client
                        .auth
                        .signOut();
                  },
                  child: const Text(
                    'Logout',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}