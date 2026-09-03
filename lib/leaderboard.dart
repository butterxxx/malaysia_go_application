import 'package:flutter/material.dart';
import 'app_state.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  String selectedFilter = 'XP';

  final Color primaryPurple = const Color(0xFF6D28D9);
  final Color darkPurple = const Color(0xFF4C1D95);
  final Color lightPurpleBg = const Color(0xFFF3E8FF);
  final Color darkText = const Color(0xFF0F172A);
  final Color greyText = const Color(0xFF64748B);

  // Leaderboard Data Sets for XP, Trails, and Badges
  final List<Map<String, dynamic>> xpLeaders = [
    {'rank': 1, 'name': 'Aisyah', 'val': '25,420 XP', 'avatar': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200&q=80'},
    {'rank': 2, 'name': 'Hakimi', 'val': '22,100 XP', 'avatar': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200&q=80'},
    {'rank': 3, 'name': 'Iman', 'val': '19,870 XP', 'avatar': 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=200&q=80'},
    {'rank': 4, 'name': 'Sofia', 'val': '18,450 XP', 'avatar': 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200&q=80'},
    {'rank': 5, 'name': 'Daniel', 'val': '16,230 XP', 'avatar': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=200&q=80'},
    {'rank': 6, 'name': 'Maya', 'val': '15,680 XP', 'avatar': 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=200&q=80'},
    {'rank': 7, 'name': 'Amirul', 'val': '14,320 XP', 'avatar': 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=200&q=80'},
    {'rank': 8, 'name': 'Zara', 'val': '13,210 XP', 'avatar': 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=200&q=80'},
  ];

  final List<Map<String, dynamic>> trailLeaders = [
    {'rank': 1, 'name': 'Hakimi', 'val': '18 Trails', 'avatar': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200&q=80'},
    {'rank': 2, 'name': 'Aisyah', 'val': '16 Trails', 'avatar': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200&q=80'},
    {'rank': 3, 'name': 'Daniel', 'val': '14 Trails', 'avatar': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=200&q=80'},
    {'rank': 4, 'name': 'Iman', 'val': '12 Trails', 'avatar': 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=200&q=80'},
    {'rank': 5, 'name': 'Sofia', 'val': '11 Trails', 'avatar': 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200&q=80'},
  ];

  final List<Map<String, dynamic>> badgeLeaders = [
    {'rank': 1, 'name': 'Sofia', 'val': '24 Badges', 'avatar': 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200&q=80'},
    {'rank': 2, 'name': 'Aisyah', 'val': '22 Badges', 'avatar': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200&q=80'},
    {'rank': 3, 'name': 'Maya', 'val': '19 Badges', 'avatar': 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=200&q=80'},
    {'rank': 4, 'name': 'Hakimi', 'val': '17 Badges', 'avatar': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200&q=80'},
    {'rank': 5, 'name': 'Amirul', 'val': '15 Badges', 'avatar': 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=200&q=80'},
  ];

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    List<Map<String, dynamic>> activeList = xpLeaders;
    if (selectedFilter == 'Trails') activeList = trailLeaders;
    if (selectedFilter == 'Badges') activeList = badgeLeaders;

    final top3 = activeList.length >= 3 ? activeList.sublist(0, 3) : activeList;
    final remaining = activeList.length > 3 ? activeList.sublist(3) : <Map<String, dynamic>>[];

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('Leaderboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: darkPurple,
            elevation: 0,
            centerTitle: true,
          ),
          body: Column(
            children: [
              // 1. Filter Switcher Pills (XP / Trails / Badges)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: ['XP', 'Trails', 'Badges'].map((filter) {
                      final isSelected = selectedFilter == filter;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => selectedFilter = filter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? primaryPurple : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              filter,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: isSelected ? Colors.white : greyText,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 2. Top 3 Podium Cards
                    if (top3.length >= 3) _buildPodiumSection(top3),
                    const SizedBox(height: 20),

                    // 3. Ranks 4+ List View
                    ...remaining.map((user) => _buildUserListTile(user)),
                  ],
                ),
              ),

              // 4. Sticky User Rank Footer Card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: lightPurpleBg,
                  border: const Border(top: BorderSide(color: Color(0xFFDDD6FE))),
                  boxShadow: [
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.08),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Your Rank", style: TextStyle(fontSize: 10, color: greyText, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text("#12", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: primaryPurple)),
                            const SizedBox(width: 12),
                            Text("You (${state.userName})", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: darkText)),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryPurple,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        "${state.userXp} XP",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Podium Section for Top 3 Leaders
  Widget _buildPodiumSection(List<Map<String, dynamic>> top3) {
    final rank1 = top3[0];
    final rank2 = top3[1];
    final rank3 = top3[2];

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Rank 2 (Left)
        Expanded(child: _buildPodiumTile(rank2, 2, 85, const Color(0xFF94A3B8))),
        const SizedBox(width: 8),

        // Rank 1 (Center - Crowned)
        Expanded(child: _buildPodiumTile(rank1, 1, 110, const Color(0xFFFFB800), isFirst: true)),
        const SizedBox(width: 8),

        // Rank 3 (Right)
        Expanded(child: _buildPodiumTile(rank3, 3, 75, const Color(0xFFD97706))),
      ],
    );
  }

  Widget _buildPodiumTile(Map<String, dynamic> user, int rank, double height, Color accentColor, {bool isFirst = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (isFirst)
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFB800), size: 26)
        else
          const SizedBox(height: 26),
        const SizedBox(height: 4),

        // User Avatar
        Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accentColor, width: isFirst ? 3.0 : 2.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: Image.network(
                  user['avatar'],
                  width: isFirst ? 58 : 48,
                  height: isFirst ? 58 : 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => CircleAvatar(
                    radius: isFirst ? 29 : 24,
                    backgroundColor: primaryPurple,
                    child: Text(user['name'][0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ),

            // Rank Badge Pill
            Positioned(
              bottom: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  "$rank",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Text(
          user['name'],
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: isFirst ? 13 : 12, color: darkText),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          user['val'],
          style: TextStyle(fontSize: 10, color: primaryPurple, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),

        // Podium Pillar Base
        Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: isFirst ? primaryPurple : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              "#$rank",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: isFirst ? Colors.white38 : const Color(0xFFCBD5E1),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUserListTile(Map<String, dynamic> user) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              "${user['rank']}",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: greyText),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              user['avatar'],
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => CircleAvatar(
                radius: 18,
                backgroundColor: lightPurpleBg,
                child: Text(user['name'][0], style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              user['name'],
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: darkText),
            ),
          ),
          Text(
            user['val'],
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: primaryPurple),
          ),
        ],
      ),
    );
  }
}