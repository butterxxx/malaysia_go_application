import 'package:flutter/material.dart';

/// Shared design tokens for the Tourism Rewards & Achievement System module.
/// Colors/shapes match the "Malaysia Go" reference mockups: an indigo/purple
/// primary, with orange for XP, green for trails/success, gold for badges,
/// pink for streaks, and blue for informational accents — all on a soft
/// lavender-gray canvas with rounded, low-shadow cards.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF6C5DD3);
  static const Color primaryDark = Color(0xFF4B3FB0);
  static const Color primarySoft = Color(0xFFEFEBFB);

  static const Color background = Color(0xFFF7F7FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFEDEDF4);

  static const Color textDark = Color(0xFF1F2130);
  static const Color textGray = Color(0xFF8B8D9E);
  static const Color textFaint = Color(0xFFB6B8C4);

  static const Color xpOrange = Color(0xFFFF9F43);
  static const Color xpOrangeSoft = Color(0xFFFFF1E2);

  static const Color trailGreen = Color(0xFF2ED9A8);
  static const Color trailGreenSoft = Color(0xFFE3FBF4);

  static const Color badgeGold = Color(0xFFE7B93A);
  static const Color badgeGoldSoft = Color(0xFFFCF3DA);

  static const Color pinkStreak = Color(0xFFFF6B8A);
  static const Color pinkStreakSoft = Color(0xFFFFE9EE);

  static const Color blueInfo = Color(0xFF4C8DFF);
  static const Color blueInfoSoft = Color(0xFFE7F0FF);

  static const Color locked = Color(0xFFD3D5DE);
  static const Color lockedSoft = Color(0xFFF0F0F4);

  static const List<Color> heroGradient = [Color(0xFF6C5DD3), Color(0xFF4B3FB0)];
}

/// A rounded white card with the soft shadow used throughout every screen
/// in the mockup — swap in for the old `Container(border: ...)` pattern.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.card,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: child,
    );
  }
}

/// Slim rounded progress bar with colored fill — used for XP / trail /
/// daily-goal progress.
class AppProgressBar extends StatelessWidget {
  final double value; // 0..1
  final Color color;
  final Color background;
  final double height;

  const AppProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.primary,
    this.background = const Color(0x33FFFFFF),
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: background,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

/// Rounded filter-chip tab used for "All / Unlocked / Locked",
/// "By XP / By Trails", category filters, etc.
class FilterChipTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const FilterChipTab({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.primarySoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.primary)),
      ),
    );
  }
}

/// Mascot / avatar placeholder — a colored circle with an icon, standing in
/// for the tiger mascot artwork from the reference mockup. Swap the icon or
/// wrap in an Image.asset once real mascot artwork is available.
class MascotAvatar extends StatelessWidget {
  final double radius;
  final Color background;
  final Color foreground;
  final IconData icon;

  const MascotAvatar({
    super.key,
    this.radius = 22,
    this.background = AppColors.xpOrangeSoft,
    this.foreground = AppColors.xpOrange,
    this.icon = Icons.pets_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Icon(icon, color: foreground, size: radius),
    );
  }
}

/// Shared AppBar styling: transparent, dark-indigo title text, no elevation
/// — matches the clean header treatment across every mockup screen.
PreferredSizeWidget buildAppHeader(String title, {Widget? trailing}) {
  return AppBar(
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.textDark)),
    backgroundColor: AppColors.background,
    foregroundColor: AppColors.textDark,
    elevation: 0,
    centerTitle: false,
    actions: trailing == null ? null : [Padding(padding: const EdgeInsets.only(right: 16), child: trailing)],
  );
}
