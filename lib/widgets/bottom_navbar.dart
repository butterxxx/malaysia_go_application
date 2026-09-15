import 'package:flutter/material.dart';
import 'package:malaysia_go_application/redemption_reward.dart';

import '../utils/app_navigation.dart';
import '../redemption_reward.dart';
class MalaysiaGoBottomNavBar extends StatelessWidget {
  final int currentIndex;

  const MalaysiaGoBottomNavBar({
    super.key,
    required this.currentIndex,
  });

  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color inactive = Color(0xFF6D788F);

  void _navigate(
      BuildContext context,
      int index,
      ) {
    AppNavigation.navigateBottomNav(
      context,
      index,
      currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        14,
        0,
        14,
        8,
      ),
      child: SizedBox(
        height: 98,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              height: 76,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: const Color(0xFFE5EAF2),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 18,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(36),
                child: Stack(
                  children: [
                    Positioned(
                      left: 8,
                      bottom: -18,
                      child: IgnorePointer(
                        child: SizedBox(
                          width: 96,
                          height: 38,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Image.asset(
                              'assets/images/grass1.png',
                              width: 96,
                              height: 38,
                              fit: BoxFit.cover,
                              alignment: Alignment.bottomLeft,
                              errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: -6,
                      child: IgnorePointer(
                        child: SizedBox(
                          width: 96,
                          height: 38,
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: Image.asset(
                              'assets/images/grass2.png',
                              width: 96,
                              height: 38,
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomRight,
                              errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _NavItem(
                            label: 'Home',
                            icon: Icons.home_outlined,
                            selectedIcon: Icons.home_rounded,
                            selected: currentIndex == 0,
                            onTap: () {
                              _navigate(
                                context,
                                0,
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _NavItem(
                            label: 'Explore',
                            icon: Icons.explore_outlined,
                            selectedIcon: Icons.explore_rounded,
                            selected: currentIndex == 1,
                            onTap: () {
                              _navigate(
                                context,
                                1,
                              );
                            },
                          ),
                        ),
                        const SizedBox(
                          width: 84,
                        ),
                        Expanded(
                          child: _NavItem(
                            label: 'Community',
                            icon: Icons.groups_2_outlined,
                            selectedIcon: Icons.groups_2_rounded,
                            selected: currentIndex == 3,
                            onTap: () {
                              _navigate(
                                context,
                                3,
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _NavItem(
                            label: 'Rewards',
                            icon: Icons.emoji_events_outlined,
                            selectedIcon: Icons.emoji_events_rounded,
                            selected: currentIndex == 4,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const RewardRedemptionPage(),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () {
                      _navigate(
                        context,
                        2,
                      );
                    },
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: primaryBlue,
                        border: Border.all(
                          color: const Color(0xFFDCEBFF),
                          width: 6,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x332E7CF6),
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.center_focus_strong_rounded,
                          color: Colors.white,
                          size: 35,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Scan AR',
                    style: TextStyle(
                      color: currentIndex == 2
                          ? primaryBlue
                          : primaryBlue,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const Color primaryBlue = Color(0xFF2E7CF6);
    const Color navy = Color(0xFF102257);
    const Color inactive = Color(0xFF6D788F);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: 74,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected
                  ? selectedIcon
                  : icon,
              color: selected
                  ? primaryBlue
                  : navy,
              size: 27,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: TextStyle(
                color: selected
                    ? primaryBlue
                    : inactive,
                fontSize: label == 'Community'
                    ? 8.4
                    : 9.5,
                fontWeight: selected
                    ? FontWeight.w800
                    : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}