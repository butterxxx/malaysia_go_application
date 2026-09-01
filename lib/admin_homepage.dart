import 'package:flutter/material.dart';

import 'database/database_link.dart';

class AdminHomePage extends StatelessWidget {
  const AdminHomePage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF064A86),
        foregroundColor: Colors.white,
        title: const Text(
          'Malaysia GO Admin',
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.admin_panel_settings_rounded,
                size: 72,
                color: Color(0xFF064A86),
              ),
              const SizedBox(height: 16),
              const Text(
                'Admin Login Successful',
                style: TextStyle(
                  color: Color(0xFF102257),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Replace this temporary page with your real admin dashboard later.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF7A8499),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () async {
                  await DatabaseLink.client.auth
                      .signOut();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                  const Color(0xFF064A86),
                  foregroundColor: Colors.white,
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                ),
                icon: const Icon(
                  Icons.logout_rounded,
                ),
                label: const Text(
                  'Logout',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
