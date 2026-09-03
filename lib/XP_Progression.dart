import 'package:flutter/material.dart';
import 'app_state.dart';

class XpProgressionPage extends StatefulWidget {
  const XpProgressionPage({super.key});

  @override
  State<XpProgressionPage> createState() => _XpProgressionPageState();
}

class _XpProgressionPageState extends State<XpProgressionPage> {
  final AppState state = AppState.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final double levelProgress = (state.userXp % 5000) / 5000.0;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('XP & Level Progression', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF0F172A),
            elevation: 0,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Greeting
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Good morning,", style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
                      Text("${state.userName}! 👋", style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    ],
                  ),
                  const CircleAvatar(
                    radius: 22,
                    backgroundColor: Color(0xFF064A86),
                    child: Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Level Banner Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064A86), Color(0xFF1E3A8A)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF064A86).withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFFFFB800), borderRadius: BorderRadius.circular(12)),
                          child: Text("Level ${state.userLevel} ${state.userRole}", style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                        Text("${state.userXp} / 5,000 XP", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: levelProgress,
                        minHeight: 10,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFB800)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text("${5000 - (state.userXp % 5000)} XP to next level", style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Metrics Row
              Row(
                children: [
                  Expanded(child: _buildMetricTile("XP Earned", "1,250 XP", Icons.bolt_rounded, const Color(0xFF2563EB))),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMetricTile("Total XP", "${state.userXp} XP", Icons.stars_rounded, const Color(0xFFD97706))),
                ],
              ),
              const SizedBox(height: 20),

              // How to Earn List
              const Text("How to earn XP", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 10),
              _buildXpTask("Attraction Check-in", "+50 XP", Icons.place_outlined, () {
                state.incrementCheckIn();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Checked in at attraction! +50 XP Earned 🎉")));
              }),
              _buildXpTask("Trail Completion", "+200 XP", Icons.route_outlined, () {
                state.addXp(200);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Trail milestone completed! +200 XP Earned 🎉")));
              }),
              _buildXpTask("Daily Check-in", "+20 XP", Icons.event_available_outlined, () {
                state.addXp(20);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Daily Check-in complete! +20 XP Earned 🎉")));
              }),
              _buildXpTask("Review Posted", "+30 XP", Icons.rate_review_outlined, () {
                state.addXp(30);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Review submitted! +30 XP Earned 🎉")));
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricTile(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Icon(icon, color: color, size: 18), const SizedBox(width: 6), Text(title, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))]),
          const SizedBox(height: 6),
          Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }

  Widget _buildXpTask(String title, String xp, IconData icon, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: const Color(0xFF064A86).withOpacity(0.08), child: Icon(icon, color: const Color(0xFF064A86), size: 20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(10)),
          child: Text(xp, style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold, fontSize: 11)),
        ),
        onTap: onTap,
      ),
    );
  }
}