import 'package:flutter/material.dart';

import '../services/trip_collaboration_service.dart';
import 'upcoming_trips_page.dart';

class TripInvitationsPage extends StatefulWidget {
  const TripInvitationsPage({super.key});

  @override
  State<TripInvitationsPage> createState() => _TripInvitationsPageState();
}

class _TripInvitationsPageState extends State<TripInvitationsPage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);

  final service = TripCollaborationService();

  bool loading = true;
  String? error;
  List<PendingTripFriendInvite> invites = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result = await service.loadMyPendingInvites();
      if (!mounted) return;
      setState(() => invites = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _respond(
      PendingTripFriendInvite invite,
      bool accept,
      ) async {
    try {
      await service.respondToInvite(
        inviteId: invite.inviteId,
        accept: accept,
      );

      if (!mounted) return;

      setState(() {
        invites.removeWhere(
              (item) => item.inviteId == invite.inviteId,
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Trip joined!' : 'Invitation declined.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update invite: $e')),
      );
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
          'Trip Invitations',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: loading
            ? ListView(
          children: [
            SizedBox(height: 160),
            Center(child: CircularProgressIndicator()),
          ],
        )
            : error != null
            ? ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(error!, textAlign: TextAlign.center),
          ],
        )
            : invites.isEmpty
            ? ListView(
          children: [
            SizedBox(height: 120),
            Center(
              child: Text(
                '💌 No pending trip invitations',
                style: TextStyle(
                  color: navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        )
            : ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
          itemCount: invites.length,
          separatorBuilder: (_, __) =>
          const SizedBox(height: 12),
          itemBuilder: (_, index) {
            final invite = invites[index];

            return Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFFE4EAF3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${invite.inviterName} invited you to join',
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    invite.tripName,
                    style: const TextStyle(
                      color: navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (invite.destinationCity.isNotEmpty)
                    Text(invite.destinationCity),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              _respond(invite, false),
                          child: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _respond(invite, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: blue,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Join Trip'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
