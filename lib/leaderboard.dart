import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_state.dart';
import 'app_theme.dart';
import 'database/database_link.dart';

// =========================================================
// LEADERBOARD PAGE
// =========================================================
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  String selectedFilter = 'XP';
  bool _isLoading = true;

  List<Map<String, dynamic>> xpLeaders = [];
  List<Map<String, dynamic>> trailLeaders = [];
  List<Map<String, dynamic>> badgeLeaders = [];

  @override
  void initState() {
    super.initState();
    _fetchLeaderboardData();
  }

  Future<void> _fetchLeaderboardData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final User? currentUser = DatabaseLink.client.auth.currentUser;

      // 1. Sync current user's profile info to AppState
      if (currentUser != null) {
        final userProfile = await DatabaseLink.client
            .from('profiles')
            .select('full_name, xp')
            .eq('id', currentUser.id)
            .maybeSingle();

        if (userProfile != null && userProfile['full_name'] != null) {
          AppState.instance.userName = userProfile['full_name'].toString();
          AppState.instance.userXp = userProfile['xp'] ?? 0;
        }
      }

      // 2. Fetch leaderboard profiles
      final List<dynamic> profilesResponse = await DatabaseLink.client
          .from('profiles')
          .select('id, full_name, avatar_url, xp')
          .order('xp', ascending: false)
          .limit(50);

      // 3. Fetch completed trips per user
      final List<dynamic> completedTrips = await DatabaseLink.client
          .from('trips')
          .select('user_id')
          .eq('status', 'completed');

      Map<String, int> userTripCounts = {};
      for (var trip in completedTrips) {
        final uid = trip['user_id'].toString();
        userTripCounts[uid] = (userTripCounts[uid] ?? 0) + 1;
      }

      // 4. Format XP Leaders List
      List<Map<String, dynamic>> fetchedXp = [];
      for (int i = 0; i < profilesResponse.length; i++) {
        final row = profilesResponse[i];
        final String name = (row['full_name'] != null && row['full_name'].toString().trim().isNotEmpty)
            ? row['full_name'].toString().trim()
            : 'Explorer';
        final int xp = row['xp'] is int ? row['xp'] : int.tryParse(row['xp']?.toString() ?? '0') ?? 0;

        fetchedXp.add({
          'id': row['id'].toString(),
          'rank': i + 1,
          'name': name,
          'val': '$xp XP',
          'avatar': row['avatar_url'] ?? '',
          'rawXp': xp,
        });
      }

      // 5. Format Trail Leaders List
      List<Map<String, dynamic>> fetchedTrails = List.from(fetchedXp);
      fetchedTrails.sort((a, b) {
        int countA = userTripCounts[a['id']] ?? 0;
        int countB = userTripCounts[b['id']] ?? 0;
        return countB.compareTo(countA);
      });
      for (int i = 0; i < fetchedTrails.length; i++) {
        final uid = fetchedTrails[i]['id'];
        final count = userTripCounts[uid] ?? 0;
        fetchedTrails[i] = Map<String, dynamic>.from(fetchedTrails[i]);
        fetchedTrails[i]['rank'] = i + 1;
        fetchedTrails[i]['val'] = '$count Trails';
      }

      // 6. Format Badge Leaders List
      List<Map<String, dynamic>> fetchedBadges = List.from(fetchedXp);
      fetchedBadges.sort((a, b) {
        int badgeA = ((a['rawXp'] as int) / 250).floor();
        int badgeB = ((b['rawXp'] as int) / 250).floor();
        return badgeB.compareTo(badgeA);
      });
      for (int i = 0; i < fetchedBadges.length; i++) {
        int badgeCount = ((fetchedBadges[i]['rawXp'] as int) / 250).floor();
        fetchedBadges[i] = Map<String, dynamic>.from(fetchedBadges[i]);
        fetchedBadges[i]['rank'] = i + 1;
        fetchedBadges[i]['val'] = '$badgeCount Badges';
      }

      if (!mounted) return;
      setState(() {
        xpLeaders = fetchedXp;
        trailLeaders = fetchedTrails;
        badgeLeaders = fetchedBadges;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Leaderboard error: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final User? currentUser = DatabaseLink.client.auth.currentUser;
    final String currentUserId = currentUser?.id ?? '';

    List<Map<String, dynamic>> activeList = xpLeaders;
    if (selectedFilter == 'Trails') activeList = trailLeaders;
    if (selectedFilter == 'Badges') activeList = badgeLeaders;

    final top3 = activeList.length >= 3 ? activeList.sublist(0, 3) : activeList;
    final remaining = activeList.length > 3 ? activeList.sublist(3) : <Map<String, dynamic>>[];

    final int userIndex = activeList.indexWhere((u) => u['id'].toString() == currentUserId);
    final bool isUserInList = userIndex != -1;
    final int userRank = isUserInList ? activeList[userIndex]['rank'] : activeList.length + 1;

    final String topPercent = isUserInList && activeList.isNotEmpty
        ? 'Top ${((userRank / activeList.length) * 100).ceil()}%'
        : 'Unranked';

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Leaderboard', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.textDark)),
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.textDark,
            elevation: 0,
            centerTitle: false,
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _fetchLeaderboardData,
            child: Column(
              children: [
                // Filter Pills
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: ['XP', 'Trails', 'Badges'].map((filter) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChipTab(
                          label: 'By $filter',
                          selected: selectedFilter == filter,
                          onTap: () => setState(() => selectedFilter = filter),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                Expanded(
                  child: activeList.isEmpty
                      ? const Center(
                    child: Text('No active leaderboard data yet.', style: TextStyle(color: AppColors.textGray)),
                  )
                      : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    children: [
                      if (top3.length >= 3) _buildPodiumSection(top3),
                      const SizedBox(height: 20),
                      ...remaining.map((user) => _buildUserListTile(user, currentUserId)),
                    ],
                  ),
                ),

                // Sticky Rank Footer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    border: const Border(top: BorderSide(color: AppColors.cardBorder)),
                    boxShadow: [
                      BoxShadow(color: AppColors.primary.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, -3)),
                    ],
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Your Rank (#$userRank)', style: const TextStyle(fontSize: 10, color: AppColors.textGray, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(topPercent, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.primary)),
                              const SizedBox(width: 10),
                              Text(state.userName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textDark)),
                            ],
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
                        child: Text('${state.userXp} XP', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPodiumSection(List<Map<String, dynamic>> top3) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _buildPodiumTile(top3[1], 2, 85, AppColors.textFaint)),
        const SizedBox(width: 8),
        Expanded(child: _buildPodiumTile(top3[0], 1, 110, AppColors.badgeGold, isFirst: true)),
        const SizedBox(width: 8),
        Expanded(child: _buildPodiumTile(top3[2], 3, 75, AppColors.xpOrange)),
      ],
    );
  }

  Widget _buildPodiumTile(Map<String, dynamic> user, int rank, double height, Color accentColor, {bool isFirst = false}) {
    final String avatarUrl = user['avatar'] ?? '';

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (isFirst)
          const Icon(Icons.workspace_premium_rounded, color: AppColors.badgeGold, size: 26)
        else
          const SizedBox(height: 26),
        const SizedBox(height: 4),
        Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: accentColor, width: isFirst ? 3.0 : 2.0)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: avatarUrl.trim().isNotEmpty
                    ? Image.network(
                  avatarUrl,
                  width: isFirst ? 58 : 48,
                  height: isFirst ? 58 : 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildAvatarFallback(user['name'], isFirst),
                )
                    : _buildAvatarFallback(user['name'], isFirst),
              ),
            ),
            Positioned(
              bottom: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(10)),
                child: Text('$rank', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(user['name'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: isFirst ? 13 : 12, color: AppColors.textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(user['val'], style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: isFirst ? AppColors.primary : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Center(
            child: Text('#$rank', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: isFirst ? Colors.white38 : AppColors.textFaint)),
          ),
        ),
      ],
    );
  }

  Widget _buildUserListTile(Map<String, dynamic> user, String currentUserId) {
    final String avatarUrl = user['avatar'] ?? '';
    final bool isCurrentUser = user['id'].toString() == currentUserId;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        color: isCurrentUser ? AppColors.primarySoft : Colors.white,
        child: Row(
          children: [
            SizedBox(width: 22, child: Text('${user['rank']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textGray))),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: avatarUrl.trim().isNotEmpty
                  ? Image.network(
                avatarUrl,
                width: 36,
                height: 36,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildAvatarFallback(user['name'], false, radius: 18),
              )
                  : _buildAvatarFallback(user['name'], false, radius: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Text(user['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textDark)),
                  if (isCurrentUser) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
                      child: const Text('YOU', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ),
            Text(user['val'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.primary)),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarFallback(String name, bool isFirst, {double? radius}) {
    final double rad = radius ?? (isFirst ? 29 : 24);
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : 'E';

    return CircleAvatar(
      radius: rad,
      backgroundColor: AppColors.primary,
      child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }
}

// =========================================================
// TOURISM TRAIL TRACKING PAGE
// =========================================================
class TourismTrailTrackingPage extends StatefulWidget {
  const TourismTrailTrackingPage({super.key});

  @override
  State<TourismTrailTrackingPage> createState() => _TourismTrailTrackingPageState();
}

class _TourismTrailTrackingPageState extends State<TourismTrailTrackingPage> {
  String selectedCat = 'All';
  final Color primaryPurple = const Color(0xFF6D28D9);

  final List<Map<String, dynamic>> trails = [
    {
      'title': 'Kuala Lumpur Heritage Trail',
      'category': 'Heritage',
      'progress': 0.75,
      'stops': 5,
      'visited': 4,
      'imageUrl': 'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?w=500&q=80',
    },
    {
      'title': 'Malacca Heritage Trail',
      'category': 'Heritage',
      'progress': 0.40,
      'stops': 5,
      'visited': 2,
      'imageUrl': 'https://images.unsplash.com/photo-1590059301828-56eb0c242050?w=500&q=80',
    },
    {
      'title': 'Penang Heritage Trail',
      'category': 'Street Art',
      'progress': 1.00,
      'stops': 6,
      'visited': 6,
      'imageUrl': 'https://images.unsplash.com/photo-1562678685-586316403223?w=500&q=80',
    },
    {
      'title': 'Johor Heritage Trail',
      'category': 'Heritage',
      'progress': 0.20,
      'stops': 5,
      'visited': 1,
      'imageUrl': 'https://images.unsplash.com/photo-1584282479200-244222080f4f?w=500&q=80',
    },
    {
      'title': 'Perak Heritage Trail',
      'category': 'Food',
      'progress': 0.00,
      'stops': 5,
      'visited': 0,
      'imageUrl': 'https://images.unsplash.com/photo-1541085388206-896898b1509a?w=500&q=80',
    },
  ];

  Future<void> _handleCheckIn(Map<String, dynamic> trail) async {
    setState(() {
      if (trail['visited'] < trail['stops']) {
        trail['visited'] += 1;
        trail['progress'] = trail['visited'] / trail['stops'];
      }
    });

    // 1. Update AppState locally
    AppState.instance.addXp(100);

    // 2. Sync updated XP score to Supabase Profiles Table
    final user = DatabaseLink.client.auth.currentUser;
    if (user != null) {
      try {
        await DatabaseLink.client
            .from('profiles')
            .update({'xp': AppState.instance.userXp})
            .eq('id', user.id);
      } catch (e) {
        debugPrint('Failed to sync XP to Supabase: $e');
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Checked in at ${trail['title']}! +100 XP Earned 🎉"),
        backgroundColor: const Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = selectedCat == 'All'
        ? trails
        : trails.where((t) => t['category'] == selectedCat).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('My Trails', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: primaryPurple,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: ['All', 'Heritage', 'Food', 'Cultural', 'Nature', 'Street Art'].map((cat) {
                final isSelected = selectedCat == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (_) => setState(() => selectedCat = cat),
                    selectedColor: primaryPurple,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final trail = filtered[index];
                final double prog = trail['progress'];
                final bool done = prog >= 1.0;

                return _TrailCardWithImage(
                  trail: trail,
                  prog: prog,
                  done: done,
                  primaryColor: primaryPurple,
                  onCheckIn: () => _handleCheckIn(trail),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailCardWithImage extends StatefulWidget {
  final Map<String, dynamic> trail;
  final double prog;
  final bool done;
  final Color primaryColor;
  final VoidCallback onCheckIn;

  const _TrailCardWithImage({
    required this.trail,
    required this.prog,
    required this.done,
    required this.primaryColor,
    required this.onCheckIn,
  });

  @override
  State<_TrailCardWithImage> createState() => _TrailCardWithImageState();
}

class _TrailCardWithImageState extends State<_TrailCardWithImage> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        transform: Matrix4.identity()..translate(0.0, _isHovered ? -3.0 : 0.0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered ? widget.primaryColor : const Color(0xFFE2E8F0),
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered ? Colors.black.withOpacity(0.08) : Colors.black.withOpacity(0.02),
              blurRadius: _isHovered ? 12 : 4,
              offset: Offset(0, _isHovered ? 6 : 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  widget.trail['imageUrl'],
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 80,
                    height: 80,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(Icons.photo_rounded, color: Color(0xFF94A3B8)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.trail['title'],
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          widget.done ? "Completed" : "${(widget.prog * 100).toInt()}%",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: widget.done ? const Color(0xFF16A34A) : widget.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${widget.trail['category']} • ${widget.trail['visited']}/${widget.trail['stops']} Stops",
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: widget.prog,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFF1F5F9),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          widget.done ? const Color(0xFF16A34A) : widget.primaryColor,
                        ),
                      ),
                    ),
                    if (!widget.done) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: widget.primaryColor,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            minimumSize: Size.zero,
                          ),
                          onPressed: widget.onCheckIn,
                          icon: const Icon(Icons.add_location_alt_outlined, size: 12),
                          label: const Text("Check In Stop", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}