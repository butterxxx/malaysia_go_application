// admin/screens/reports_menu_screen.dart

import 'package:flutter/material.dart';
import 'report_detail_screen.dart';
import 'report_data_service.dart';

class ReportsMenuScreen extends StatelessWidget {
  const ReportsMenuScreen({super.key});

  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _ReportTileData(
        type: ReportType.user,
        icon: Icons.people_alt_rounded,
        iconBg: const Color(0xFFEAF3FF),
        iconColor: primaryBlue,
        subtitle: 'Registered users, roles, XP, and AI flag counts',
      ),
      _ReportTileData(
        type: ReportType.tourismContent,
        icon: Icons.place_rounded,
        iconBg: const Color(0xFFFFF6DD),
        iconColor: const Color(0xFFE6A100),
        subtitle: 'Places and destinations, ratings, and popularity',
      ),
      _ReportTileData(
        type: ReportType.community,
        icon: Icons.forum_rounded,
        iconBg: const Color(0xFFEAF8EE),
        iconColor: const Color(0xFF30A95A),
        subtitle: 'Posts, moderation status, and AI flags',
      ),
      _ReportTileData(
        type: ReportType.rewards,
        icon: Icons.emoji_events_rounded,
        iconBg: const Color(0xFFF4EDFF),
        iconColor: const Color(0xFF8E5BD9),
        subtitle: 'Voucher redemptions and reward activity',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: const Text('Reports', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: tiles.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final tile = tiles[index];
          return _buildTile(context, tile);
        },
      ),
    );
  }

  Widget _buildTile(BuildContext context, _ReportTileData tile) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ReportDetailScreen(type: tile.type),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE7EBF1)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tile.iconBg,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(tile.icon, color: tile.iconColor, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tile.type.title,
                      style: const TextStyle(color: navy, fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tile.subtitle,
                      style: const TextStyle(color: greyText, fontSize: 11.5, height: 1.3),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF9DA7B8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportTileData {
  final ReportType type;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String subtitle;

  _ReportTileData({
    required this.type,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.subtitle,
  });
}