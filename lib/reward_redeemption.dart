import 'package:flutter/material.dart';
import 'app_state.dart';

class RewardRedemptionPage extends StatefulWidget {
  const RewardRedemptionPage({super.key});

  @override
  State<RewardRedemptionPage> createState() => _RewardRedemptionPageState();
}

class _RewardRedemptionPageState extends State<RewardRedemptionPage> {
  final AppState state = AppState.instance;

  final List<Map<String, dynamic>> vouchers = [
    {'title': '10% Off', 'provider': 'OldTown White Coffee', 'points': 2000, 'code': 'OLDTOWN10'},
    {'title': 'RM5 Off', 'provider': 'Mydin Supermarket', 'points': 1500, 'code': 'MYDIN5OFF'},
    {'title': 'Buy 1 Free 1', 'provider': 'Tealive Malaysia', 'points': 2500, 'code': 'TEALIVEBOGO'},
    {'title': '10% Off', 'provider': 'TGV Cinemas', 'points': 2000, 'code': 'TGV10PCT'},
    {'title': 'RM10 Off', 'provider': 'Chow Kit Market Craft', 'points': 1800, 'code': 'CHOWKIT10'},
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('Rewards', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF0F172A),
            elevation: 0,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Banner
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF064A86), Color(0xFF1E60AD)]), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("My Points", style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 4),
                        Text("${state.userPoints} PTS", style: const TextStyle(color: Color(0xFFFFB800), fontSize: 26, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 48),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text("Available Vouchers", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),

              ...vouchers.map((v) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Row(
                  children: [
                    CircleAvatar(backgroundColor: const Color(0xFF064A86).withOpacity(0.1), child: const Icon(Icons.confirmation_number_outlined, color: Color(0xFF064A86))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          Text("at ${v['provider']}", style: const TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                          Text("${v['points']} PTS", style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 11)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF064A86), foregroundColor: Colors.white),
                      onPressed: () {
                        if (state.redeemVoucher(v['points'])) {
                          _showCodeModal(context, v['code']);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Insufficient Points!")));
                        }
                      },
                      child: const Text("Redeem", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              )),
            ],
          ),
        );
      },
    );
  }

  void _showCodeModal(BuildContext context, String code) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 48),
            const SizedBox(height: 12),
            const Text("Voucher Claimed!", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
              child: SelectableText(code, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF064A86), letterSpacing: 2)),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF064A86), foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(context),
              child: const Text("Done"),
            ),
          ],
        ),
      ),
    );
  }
}