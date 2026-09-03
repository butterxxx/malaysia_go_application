import 'package:flutter/material.dart';
import 'app_state.dart';

class AchievementBadgesPage extends StatefulWidget {
  const AchievementBadgesPage({super.key});

  @override
  State<AchievementBadgesPage> createState() => _AchievementBadgesPageState();
}

class _AchievementBadgesPageState extends State<AchievementBadgesPage> {
  final AppState state = AppState.instance;
  String selectedFilter = 'All Badges';

  final Color primaryPurple = const Color(0xFF6D28D9);
  final Color darkPurple = const Color(0xFF4C1D95);
  final Color goldColor = const Color(0xFFFFB800);

  final List<Map<String, dynamic>> allBadges = [
    {
      'name': 'Trail Explorer',
      'criteria': 'Complete 3 Tourism Trails',
      'stars': 1,
      'unlocked': true,
      'icon': Icons.map_rounded,
      'color': const Color(0xFF2563EB),
    },
    {
      'name': 'Heritage Hunter',
      'criteria': 'Visit 3 UNESCO Heritage Sites',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.account_balance_rounded,
      'color': const Color(0xFFDC2626),
    },
    {
      'name': 'Foodie Finder',
      'criteria': 'Try 15 Local Malaysian Dishes',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.ramen_dining_rounded,
      'color': const Color(0xFFEA580C),
    },
    {
      'name': 'Culture Lover',
      'criteria': 'Attend 5 Cultural Events',
      'stars': 1,
      'unlocked': true,
      'image': 'assets/images/IMG_0132.jpeg',
      'color': const Color(0xFF7C3AED),
    },
    {
      'name': 'Nature Explorer',
      'criteria': 'Visit 10 Nature & Park Spots',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.forest_rounded,
      'color': const Color(0xFF16A34A),
    },
    {
      'name': 'Street Art Fan',
      'criteria': 'Discover 5 Street Art Murals',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.palette_rounded,
      'color': const Color(0xFFDB2777),
    },
    {
      'name': 'Globetrotter',
      'criteria': 'Visit 5 Different Malaysian States',
      'stars': 3,
      'unlocked': true,
      'icon': Icons.public_rounded,
      'color': const Color(0xFF4338CA),
    },
    {
      'name': 'Snap Master',
      'criteria': 'Upload 20 Attraction Photos',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.camera_alt_rounded,
      'color': const Color(0xFF0284C7),
    },
    {
      'name': 'Check-In Champ',
      'criteria': 'Perform 30 Attraction Check-ins',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.pin_drop_rounded,
      'color': const Color(0xFF059669),
    },
    {
      'name': 'State Traveler',
      'criteria': 'Explore Both West & East Malaysia',
      'stars': 3,
      'unlocked': true,
      'icon': Icons.map_outlined,
      'color': const Color(0xFF1D4ED8),
    },
    {
      'name': 'Trail Finisher',
      'criteria': 'Complete 10 Full Tourism Trails',
      'stars': 3,
      'unlocked': true,
      'icon': Icons.hiking_rounded,
      'color': const Color(0xFFD97706),
    },
    {
      'name': 'Badge Collector',
      'criteria': 'Collect 10 Achievement Badges',
      'stars': 3,
      'unlocked': true,
      'icon': Icons.military_tech_rounded,
      'color': const Color(0xFF6D28D9),
    },
    {
      'name': 'Level Master',
      'criteria': 'Reach User Level 10 or Higher',
      'stars': 3,
      'unlocked': true,
      'icon': Icons.emoji_events_rounded,
      'color': const Color(0xFFB45309),
    },
    {
      'name': 'Early Traveler',
      'criteria': 'Check in Before 9:00 AM',
      'stars': 2,
      'unlocked': true,
      'icon': Icons.wb_sunny_rounded,
      'color': const Color(0xFF7C3AED),
    },
    {
      'name': 'Weekend Explorer',
      'criteria': 'Complete 5 Weekend Trips',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.date_range_rounded,
      'color': const Color(0xFF047857),
    },
    {
      'name': 'Solo Traveler',
      'criteria': 'Complete a Solo Trail Journey',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.person_pin_circle_rounded,
      'color': const Color(0xFFC2410C),
    },
    {
      'name': 'Group Adventurer',
      'criteria': 'Check in with 3 Friends',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.groups_rounded,
      'color': const Color(0xFF5B21B6),
    },
    {
      'name': 'Green Traveler',
      'criteria': 'Participate in Eco-Tourism Trail',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.eco_rounded,
      'color': const Color(0xFF15803D),
    },
    {
      'name': 'Review Contributor',
      'criteria': 'Post 10 Verified Place Reviews',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.rate_review_rounded,
      'color': const Color(0xFF0369A1),
    },
    {
      'name': 'Social Sharer',
      'criteria': 'Share 5 Achievements on Social',
      'stars': 2,
      'unlocked': false,
      'icon': Icons.share_rounded,
      'color': const Color(0xFFBE185D),
    },
    {
      'name': 'Malaysia Lover',
      'criteria': 'Visit All 16 States & Territories',
      'stars': 3,
      'unlocked': false,
      'icon': Icons.favorite_rounded,
      'color': const Color(0xFFB91C1C),
    },
  ];

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> displayedBadges = allBadges;
    if (selectedFilter == 'Unlocked') {
      displayedBadges = allBadges.where((b) => b['unlocked'] == true).toList();
    } else if (selectedFilter == 'Locked') {
      displayedBadges = allBadges.where((b) => b['unlocked'] == false).toList();
    }

    final int unlockedCount = allBadges.where((b) => b['unlocked'] == true).length;

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('Achievement Badges', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: darkPurple,
            elevation: 0,
            centerTitle: true,
          ),
          body: Column(
            children: [
              // Progress Overview Header Banner
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryPurple, darkPurple],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: goldColor.withOpacity(0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: goldColor, width: 1.5),
                      ),
                      child: Icon(Icons.workspace_premium_rounded, color: goldColor, size: 36),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Badges Unlocked", style: TextStyle(color: Colors.white70, fontSize: 12)),
                          const SizedBox(height: 2),
                          Text(
                            "$unlockedCount / ${allBadges.length} Unlocked",
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: unlockedCount / allBadges.length,
                              minHeight: 6,
                              backgroundColor: Colors.white24,
                              valueColor: AlwaysStoppedAnimation<Color>(goldColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Filter Pills
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: ['All Badges', 'Unlocked', 'Locked'].map((tab) {
                    final isSelected = selectedFilter == tab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: ChoiceChip(
                        label: Text(tab),
                        selected: isSelected,
                        onSelected: (_) => setState(() => selectedFilter = tab),
                        selectedColor: primaryPurple,
                        backgroundColor: const Color(0xFFF1F5F9),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFF0F172A),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Badges Grid
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: displayedBadges.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.76,
                  ),
                  itemBuilder: (context, index) {
                    final badge = displayedBadges[index];
                    return _buildBadgeCard(badge);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBadgeCard(Map<String, dynamic> badge) {
    final bool unlocked = badge['unlocked'];
    final Color color = badge['color'];
    final int stars = badge['stars'];

    return GestureDetector(
      onTap: () => _showBadgeDetailModal(context, badge),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: unlocked ? color.withOpacity(0.5) : const Color(0xFFE2E8F0),
            width: unlocked ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: unlocked ? color.withOpacity(0.08) : Colors.black.withOpacity(0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            // Badge Crest Area
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: unlocked ? color.withOpacity(0.12) : const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: badge.containsKey('image') && badge['image'] != null
                        ? ClipOval(
                      child: Image.asset(
                        badge['image'],
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.workspace_premium_rounded,
                          size: 32,
                          color: unlocked ? color : const Color(0xFF94A3B8),
                        ),
                      ),
                    )
                        : Icon(
                      badge['icon'] ?? Icons.workspace_premium_rounded,
                      size: 32,
                      color: unlocked ? color : const Color(0xFF94A3B8),
                    ),
                  ),
                  if (!unlocked)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFF64748B),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_rounded, size: 12, color: Colors.white),
                    ),
                ],
              ),
            ),

            // Badge Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                badge['name'],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: unlocked ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                ),
              ),
            ),
            const SizedBox(height: 6),

            // Star Ribbon Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: unlocked ? color : const Color(0xFF94A3B8),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  stars,
                      (i) => Icon(Icons.star_rounded, size: 10, color: goldColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBadgeDetailModal(BuildContext context, Map<String, dynamic> badge) {
    final bool unlocked = badge['unlocked'];
    final Color color = badge['color'];
    final int stars = badge['stars'];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: unlocked ? color.withOpacity(0.12) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
                border: Border.all(color: unlocked ? color : const Color(0xFFCBD5E1), width: 2),
              ),
              alignment: Alignment.center,
              child: badge.containsKey('image') && badge['image'] != null
                  ? ClipOval(
                child: Image.asset(
                  badge['image'],
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.workspace_premium_rounded,
                    size: 48,
                    color: unlocked ? color : const Color(0xFF94A3B8),
                  ),
                ),
              )
                  : Icon(
                badge['icon'] ?? Icons.workspace_premium_rounded,
                size: 48,
                color: unlocked ? color : const Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                stars,
                    (i) => Icon(Icons.star_rounded, size: 18, color: goldColor),
              ),
            ),
            const SizedBox(height: 6),

            Text(
              badge['name'],
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              badge['criteria'],
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: unlocked ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                    size: 16,
                    color: unlocked ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unlocked ? 'Unlocked & Earned' : 'Locked Badge',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: unlocked ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}