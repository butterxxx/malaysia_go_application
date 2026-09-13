import 'package:flutter/material.dart';

import '../services/trip_collaboration_service.dart';

class JoinTripByCodePage extends StatefulWidget {
  const JoinTripByCodePage({super.key});

  @override
  State<JoinTripByCodePage> createState() => _JoinTripByCodePageState();
}

class _JoinTripByCodePageState extends State<JoinTripByCodePage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);

  final controller = TextEditingController();
  final service = TripCollaborationService();

  bool loading = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = controller.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => loading = true);

    try {
      final tripId = await service.joinByInviteCode(code);
      if (!mounted) return;
      Navigator.of(context).pop(tripId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to join trip: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: const Text(
          'Join Trip',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const SizedBox(height: 30),
            const Text('🐯✈️', style: TextStyle(fontSize: 68)),
            const SizedBox(height: 16),
            const Text(
              'Enter Invite Code',
              style: TextStyle(
                color: navy,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: controller,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: navy,
                fontSize: 25,
                letterSpacing: 5,
                fontWeight: FontWeight.w900,
              ),
              decoration: InputDecoration(
                hintText: 'ABC123',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: loading ? null : _join,
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Join Trip',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
