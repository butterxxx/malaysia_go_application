import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  bool _loading = true;

  List<Map<String, dynamic>> _profiles = [];
  List<Map<String, dynamic>> _trailLeaderboard = [];
  List<Map<String, dynamic>> _badgeLeaderboard = [];

  Map<String, int> _previousRanks = {};

  String? _currentUserId;
  int _currentUserRank = 0;

  @override
  void initState() {
    super.initState();
    _currentUserId = Supabase.instance.client.auth.currentUser?.id;
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      /*
       * ============================================================
       * 1. LOAD ACTIVE PROFILES ONLY
       * ============================================================
       *
       * IMPORTANT:
       * is_active = true
       *
       * This prevents deactivated accounts such as ccatherineyy
       * from appearing anywhere in the leaderboard.
       */
      final List<dynamic> profilesResponse =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'id, full_name, avatar_url, xp, is_active',
      )
          .eq('is_active', true)
          .eq('role', 'user')
          .order(
        'xp',
        ascending: false,
      )
          .limit(50);

      final List<Map<String, dynamic>> activeProfiles =
      profilesResponse
          .map(
            (profile) =>
        Map<String, dynamic>.from(profile as Map),
      )
          .toList();

      /*
       * ============================================================
       * 2. SAVE OLD RANKS BEFORE REBUILDING THEM
       * ============================================================
       */
      final Map<String, int> oldRanks =
      Map<String, int>.from(_previousRanks);

      /*
       * ============================================================
       * 3. CALCULATE NEW RANKS
       * ============================================================
       */
      final Map<String, int> newRanks = {};

      for (int i = 0; i < activeProfiles.length; i++) {
        final String userId =
        activeProfiles[i]['id'].toString();

        newRanks[userId] = i + 1;
      }

      /*
       * ============================================================
       * 4. CURRENT USER RANK
       * ============================================================
       */
      int currentUserRank = 0;

      if (_currentUserId != null) {
        currentUserRank =
            newRanks[_currentUserId!] ?? 0;
      }

      /*
       * ============================================================
       * 5. TRAIL LEADERBOARD
       * ============================================================
       *
       * First load active user IDs.
       */
      final Set<String> activeUserIds = activeProfiles
          .map((profile) => profile['id'].toString())
          .toSet();

      /*
       * Load completed trips.
       */
      final List<dynamic> tripsResponse =
      await DatabaseLink.client
          .from('trips')
          .select(
        'id, user_id, status',
      )
          .eq('status', 'completed');

      /*
       * Count completed trips for ACTIVE users only.
       */
      final Map<String, int> trailCounts = {};

      for (final trip in tripsResponse) {
        final Map<String, dynamic> tripMap =
        Map<String, dynamic>.from(trip as Map);

        final String? userId =
        tripMap['user_id']?.toString();

        if (userId == null) continue;

        /*
         * CRITICAL:
         * Ignore trips belonging to deactivated users.
         */
        if (!activeUserIds.contains(userId)) {
          continue;
        }

        trailCounts[userId] =
            (trailCounts[userId] ?? 0) + 1;
      }

      /*
       * Build trail leaderboard.
       */
      final List<Map<String, dynamic>> trailLeaderboard = [];

      for (final profile in activeProfiles) {
        final String userId =
        profile['id'].toString();

        trailLeaderboard.add({
          ...profile,
          'completed_trails':
          trailCounts[userId] ?? 0,
        });
      }

      trailLeaderboard.sort(
            (a, b) =>
            (b['completed_trails'] as int)
                .compareTo(
              a['completed_trails'] as int,
            ),
      );

      /*
       * ============================================================
       * 6. BADGE LEADERBOARD
       * ============================================================
       *
       * Badge count is calculated from XP.
       *
       * 250 XP = 1 badge
       *
       * Change this formula if your badge system uses another rule.
       */
      final List<Map<String, dynamic>> badgeLeaderboard =
      activeProfiles.map((profile) {
        final int xp =
            (profile['xp'] as num?)?.toInt() ?? 0;

        return {
          ...profile,
          'badge_count': xp ~/ 250,
        };
      }).toList();

      badgeLeaderboard.sort(
            (a, b) =>
            (b['badge_count'] as int)
                .compareTo(
              a['badge_count'] as int,
            ),
      );

      /*
       * ============================================================
       * 7. UPDATE STATE
       * ============================================================
       */
      if (!mounted) return;

      setState(() {
        _profiles = activeProfiles;
        _trailLeaderboard = trailLeaderboard;
        _badgeLeaderboard = badgeLeaderboard;

        _currentUserRank = currentUserRank;

        _previousRanks
          ..clear()
          ..addAll(newRanks);

        _loading = false;
      });
    } catch (e) {
      debugPrint(
        'Leaderboard loading error: $e',
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to load leaderboard: $e',
          ),
        ),
      );
    }
  }

  int _rankDifference(String userId) {
    final int currentRank =
        _previousRanks[userId] ?? 0;

    if (currentRank == 0) {
      return 0;
    }

    return 0;
  }

  String _rankLabel(int rank) {
    switch (rank) {
      case 1:
        return '🥇';
      case 2:
        return '🥈';
      case 3:
        return '🥉';
      default:
        return '#$rank';
    }
  }

  Widget _buildAvatar(
      Map<String, dynamic> profile, {
        double radius = 28,
      }) {
    final String? avatarUrl =
    profile['avatar_url']?.toString();

    final String name =
        profile['full_name']?.toString() ?? 'User';

    if (avatarUrl != null &&
        avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(avatarUrl),
      );
    }

    return CircleAvatar(
      radius: radius,
      child: Text(
        name.isNotEmpty
            ? name[0].toUpperCase()
            : '?',
        style: TextStyle(
          fontSize: radius * 0.75,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildPodiumUser(
      Map<String, dynamic> profile,
      int rank,
      ) {
    final int xp =
        (profile['xp'] as num?)?.toInt() ?? 0;

    final String name =
        profile['full_name']?.toString() ??
            'User';

    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _rankLabel(rank),
            style: const TextStyle(
              fontSize: 28,
            ),
          ),
          const SizedBox(height: 6),
          _buildAvatar(
            profile,
            radius: rank == 1 ? 36 : 30,
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$xp XP',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodium() {
    if (_profiles.isEmpty) {
      return const SizedBox.shrink();
    }

    final List<Map<String, dynamic>> topUsers =
    _profiles.take(3).toList();

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Theme.of(context)
            .colorScheme
            .surface,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.end,
        children: [
          if (topUsers.length > 1)
            _buildPodiumUser(
              topUsers[1],
              2,
            )
          else
            const Expanded(child: SizedBox()),

          if (topUsers.isNotEmpty)
            _buildPodiumUser(
              topUsers[0],
              1,
            )
          else
            const Expanded(child: SizedBox()),

          if (topUsers.length > 2)
            _buildPodiumUser(
              topUsers[2],
              3,
            )
          else
            const Expanded(child: SizedBox()),
        ],
      ),
    );
  }

  Widget _buildXpLeaderboard() {
    if (_profiles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text(
            'No active users found.',
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics:
      const NeverScrollableScrollPhysics(),
      itemCount: _profiles.length,
      itemBuilder: (context, index) {
        final profile = _profiles[index];

        final int rank = index + 1;

        final String userId =
        profile['id'].toString();

        final int xp =
            (profile['xp'] as num?)?.toInt() ?? 0;

        final String name =
            profile['full_name']?.toString() ??
                'User';

        final bool isCurrentUser =
            userId == _currentUserId;

        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),
          child: ListTile(
            leading: SizedBox(
              width: 45,
              child: Center(
                child: Text(
                  _rankLabel(rank),
                  style: TextStyle(
                    fontWeight:
                    FontWeight.bold,
                    fontSize:
                    rank <= 3 ? 24 : 15,
                  ),
                ),
              ),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    overflow:
                    TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: isCurrentUser
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
                if (isCurrentUser) ...[
                  const SizedBox(width: 6),
                  const Text(
                    '(You)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Text(
              '$xp XP',
            ),
            trailing: Text(
              '#$rank',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrailLeaderboard() {
    if (_trailLeaderboard.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(
          child: Text(
            'No active users found.',
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics:
      const NeverScrollableScrollPhysics(),
      itemCount: _trailLeaderboard.length,
      itemBuilder: (context, index) {
        final profile =
        _trailLeaderboard[index];

        final int rank = index + 1;

        final String name =
            profile['full_name']?.toString() ??
                'User';

        final int trails =
            (profile['completed_trails']
            as num?)
                ?.toInt() ??
                0;

        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),
          child: ListTile(
            leading: Text(
              _rankLabel(rank),
              style: TextStyle(
                fontSize:
                rank <= 3 ? 24 : 15,
                fontWeight:
                FontWeight.bold,
              ),
            ),
            title: Text(
              name,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: const Text(
              'Completed tourism trails',
            ),
            trailing: Text(
              '$trails trails',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBadgeLeaderboard() {
    if (_badgeLeaderboard.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(
          child: Text(
            'No active users found.',
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics:
      const NeverScrollableScrollPhysics(),
      itemCount: _badgeLeaderboard.length,
      itemBuilder: (context, index) {
        final profile =
        _badgeLeaderboard[index];

        final int rank = index + 1;

        final String name =
            profile['full_name']?.toString() ??
                'User';

        final int badges =
            (profile['badge_count'] as num?)
                ?.toInt() ??
                0;

        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 5,
          ),
          child: ListTile(
            leading: Text(
              _rankLabel(rank),
              style: TextStyle(
                fontSize:
                rank <= 3 ? 24 : 15,
                fontWeight:
                FontWeight.bold,
              ),
            ),
            title: Text(
              name,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: const Text(
              'Badges earned',
            ),
            trailing: Row(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                const Icon(
                  Icons.workspace_premium,
                ),
                const SizedBox(width: 5),
                Text(
                  '$badges',
                  style: const TextStyle(
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCurrentUserSummary() {
    if (_currentUserId == null ||
        _currentUserRank == 0) {
      return const SizedBox.shrink();
    }

    final Map<String, dynamic>?
    currentProfile = _profiles
        .where(
          (profile) =>
      profile['id'].toString() ==
          _currentUserId,
    )
        .cast<Map<String, dynamic>>()
        .firstOrNull;

    if (currentProfile == null) {
      return const SizedBox.shrink();
    }

    final int xp =
        (currentProfile['xp'] as num?)
            ?.toInt() ??
            0;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context)
            .colorScheme
            .primaryContainer,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.emoji_events,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Ranking',
                  style: TextStyle(
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '#$_currentUserRank • $xp XP',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Leaderboard',
          ),
          actions: [
            IconButton(
              icon: const Icon(
                Icons.refresh,
              ),
              onPressed:
              _loading
                  ? null
                  : _loadLeaderboard,
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(
                  Icons.emoji_events,
                ),
                text: 'XP',
              ),
              Tab(
                icon: Icon(
                  Icons.route,
                ),
                text: 'Trails',
              ),
              Tab(
                icon: Icon(
                  Icons.workspace_premium,
                ),
                text: 'Badges',
              ),
            ],
          ),
        ),
        body: _loading
            ? const Center(
          child:
          CircularProgressIndicator(),
        )
            : RefreshIndicator(
          onRefresh: _loadLeaderboard,
          child: TabBarView(
            children: [
              SingleChildScrollView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    _buildPodium(),
                    _buildCurrentUserSummary(),
                    _buildXpLeaderboard(),
                    const SizedBox(
                      height: 30,
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 16,
                    ),
                    _buildTrailLeaderboard(),
                    const SizedBox(
                      height: 30,
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 16,
                    ),
                    _buildBadgeLeaderboard(),
                    const SizedBox(
                      height: 30,
                    ),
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

/*
 * ================================================================
 * TOURISM TRAIL TRACKING PAGE
 * ================================================================
 */

class TourismTrailTrackingPage
    extends StatefulWidget {
  final String? trailId;

  const TourismTrailTrackingPage({
    super.key,
    this.trailId,
  });

  @override
  State<TourismTrailTrackingPage>
  createState() =>
      _TourismTrailTrackingPageState();
}

class _TourismTrailTrackingPageState
    extends State<TourismTrailTrackingPage> {
  bool _loading = true;

  List<Map<String, dynamic>> _trails = [];

  @override
  void initState() {
    super.initState();
    _loadTrails();
  }

  Future<void> _loadTrails() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      /*
       * Load active tourism trails.
       */
      final List<dynamic> response =
      await DatabaseLink.client
          .from('tourism_trails')
          .select(
        'id, title, description, is_active',
      )
          .eq('is_active', true)
          .order(
        'title',
        ascending: true,
      );

      final trails = response
          .map(
            (item) =>
        Map<String, dynamic>.from(
          item as Map,
        ),
      )
          .toList();

      if (!mounted) return;

      setState(() {
        _trails = trails;
        _loading = false;
      });
    } catch (e) {
      debugPrint(
        'Trail loading error: $e',
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Failed to load tourism trails: $e',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tourism Trails',
        ),
      ),
      body: _loading
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : _trails.isEmpty
          ? const Center(
        child: Text(
          'No active tourism trails found.',
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadTrails,
        child: ListView.builder(
          physics:
          const AlwaysScrollableScrollPhysics(),
          itemCount: _trails.length,
          itemBuilder:
              (context, index) {
            final trail =
            _trails[index];

            return _TrailCardWithImage(
              trail: trail,
            );
          },
        ),
      ),
    );
  }
}

class _TrailCardWithImage
    extends StatelessWidget {
  final Map<String, dynamic> trail;

  const _TrailCardWithImage({
    required this.trail,
  });

  @override
  Widget build(BuildContext context) {
    final String title =
        trail['title']?.toString() ??
            'Tourism Trail';

    final String description =
        trail['description']?.toString() ??
            '';

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(description),
            ],
          ],
        ),
      ),
    );
  }
}