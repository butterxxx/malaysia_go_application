import 'dart:async';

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

  RealtimeChannel? _leaderboardChannel;
  Timer? _refreshDebounce;

  // Used to detect rank changes.
  Map<String, int> _previousRanks = {};

  @override
  void initState() {
    super.initState();

    _fetchLeaderboardData();
    _startRealtimeLeaderboard();
  }

  // =========================================================
  // SUPABASE REALTIME
  // =========================================================

  void _startRealtimeLeaderboard() {
    try {
      _leaderboardChannel = DatabaseLink.client
          .channel('leaderboard-realtime-${DateTime.now().millisecondsSinceEpoch}')
          .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'profiles',
        callback: (payload) {
          debugPrint(
            'Leaderboard realtime update received: ${payload.eventType}',
          );

          // Small debounce so multiple database updates do not
          // cause several fetches at exactly the same time.
          _refreshDebounce?.cancel();

          _refreshDebounce = Timer(
            const Duration(milliseconds: 250),
                () {
              if (mounted) {
                _fetchLeaderboardData(showLoading: false);
              }
            },
          );
        },
      )
          .subscribe((status, error) {
        debugPrint('Leaderboard realtime status: $status');

        if (error != null) {
          debugPrint('Leaderboard realtime error: $error');
        }
      });
    } catch (e) {
      debugPrint('Failed to start leaderboard realtime: $e');
    }
  }

  // =========================================================
  // FETCH LEADERBOARD
  // =========================================================

  Future<void> _fetchLeaderboardData({
    bool showLoading = true,
  }) async {
    if (!mounted) return;

    if (showLoading) {
      setState(() => _isLoading = true);
    }

    try {
      final User? currentUser =
          DatabaseLink.client.auth.currentUser;

      // -------------------------------------------------------
      // 1. Sync current user's profile to AppState
      // -------------------------------------------------------

      if (currentUser != null) {
        final userProfile = await DatabaseLink.client
            .from('profiles')
            .select('full_name, xp')
            .eq('id', currentUser.id)
            .maybeSingle();

        if (userProfile != null) {
          if (userProfile['full_name'] != null) {
            AppState.instance.userName =
                userProfile['full_name'].toString();
          }

          AppState.instance.userXp =
              _toInt(userProfile['xp']);
        }
      }

      // -------------------------------------------------------
      // 2. Get profiles sorted by XP
      // -------------------------------------------------------

      final List<dynamic> profilesResponse =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'id, full_name, avatar_url, xp',
      )
          .order(
        'xp',
        ascending: false,
      )
          .limit(50);

      // -------------------------------------------------------
      // 3. Get completed trips
      // -------------------------------------------------------

      final List<dynamic> completedTrips =
      await DatabaseLink.client
          .from('trips')
          .select('user_id')
          .eq('status', 'completed');

      final Map<String, int> userTripCounts = {};

      for (final trip in completedTrips) {
        final userId =
        trip['user_id']?.toString();

        if (userId == null || userId.isEmpty) {
          continue;
        }

        userTripCounts[userId] =
            (userTripCounts[userId] ?? 0) + 1;
      }

      // -------------------------------------------------------
      // 4. Build XP leaderboard
      //
      // IMPORTANT:
      // Rank is generated from the sorted list.
      // Nothing is hardcoded.
      // -------------------------------------------------------

      final List<Map<String, dynamic>> fetchedXp = [];

      for (int i = 0; i < profilesResponse.length; i++) {
        final row = profilesResponse[i];

        final String id =
            row['id']?.toString() ?? '';

        final String name =
        row['full_name'] != null &&
            row['full_name']
                .toString()
                .trim()
                .isNotEmpty
            ? row['full_name']
            .toString()
            .trim()
            : 'Explorer';

        final int xp =
        _toInt(row['xp']);

        fetchedXp.add({
          'id': id,

          // Dynamic rank.
          'rank': i + 1,

          'name': name,

          'val': '$xp XP',

          'avatar':
          row['avatar_url']?.toString() ?? '',

          'rawXp': xp,
        });
      }

      // -------------------------------------------------------
      // 5. Build TRAIL leaderboard
      // -------------------------------------------------------

      final List<Map<String, dynamic>> fetchedTrails =
      fetchedXp
          .map(
            (user) => Map<String, dynamic>.from(user),
      )
          .toList();

      fetchedTrails.sort((a, b) {
        final int countA =
            userTripCounts[a['id']] ?? 0;

        final int countB =
            userTripCounts[b['id']] ?? 0;

        // Higher number of trails first.
        final int result =
        countB.compareTo(countA);

        // If tied, use XP as secondary sorting.
        if (result == 0) {
          return (b['rawXp'] as int)
              .compareTo(a['rawXp'] as int);
        }

        return result;
      });

      for (int i = 0;
      i < fetchedTrails.length;
      i++) {
        final int count =
            userTripCounts[
            fetchedTrails[i]['id']] ??
                0;

        fetchedTrails[i]['rank'] = i + 1;
        fetchedTrails[i]['val'] =
        '$count Trails';
      }

      // -------------------------------------------------------
      // 6. Build BADGE leaderboard
      //
      // Your existing system calculates:
      // every 250 XP = 1 badge
      // -------------------------------------------------------

      final List<Map<String, dynamic>> fetchedBadges =
      fetchedXp
          .map(
            (user) => Map<String, dynamic>.from(user),
      )
          .toList();

      fetchedBadges.sort((a, b) {
        final int badgeA =
        ((a['rawXp'] as int) / 250).floor();

        final int badgeB =
        ((b['rawXp'] as int) / 250).floor();

        final int result =
        badgeB.compareTo(badgeA);

        // Secondary sorting by XP.
        if (result == 0) {
          return (b['rawXp'] as int)
              .compareTo(a['rawXp'] as int);
        }

        return result;
      });

      for (int i = 0;
      i < fetchedBadges.length;
      i++) {
        final int badgeCount =
        ((fetchedBadges[i]['rawXp'] as int) / 250)
            .floor();

        fetchedBadges[i]['rank'] = i + 1;
        fetchedBadges[i]['val'] =
        '$badgeCount Badges';
      }

      // -------------------------------------------------------
      // 7. Save the new data
      // -------------------------------------------------------

      if (!mounted) return;

      setState(() {
        xpLeaders = fetchedXp;
        trailLeaders = fetchedTrails;
        badgeLeaders = fetchedBadges;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Leaderboard error: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  // =========================================================
  // INTEGER CONVERTER
  // =========================================================

  int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is double) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '0',
    ) ??
        0;
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _refreshDebounce?.cancel();

    if (_leaderboardChannel != null) {
      DatabaseLink.client.removeChannel(
        _leaderboardChannel!,
      );
    }

    super.dispose();
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    final User? currentUser =
        DatabaseLink.client.auth.currentUser;

    final String currentUserId =
        currentUser?.id ?? '';

    List<Map<String, dynamic>> activeList =
        xpLeaders;

    if (selectedFilter == 'Trails') {
      activeList = trailLeaders;
    }

    if (selectedFilter == 'Badges') {
      activeList = badgeLeaders;
    }

    final List<Map<String, dynamic>> top3 =
    activeList.length >= 3
        ? activeList.sublist(0, 3)
        : activeList;

    final List<Map<String, dynamic>> remaining =
    activeList.length > 3
        ? activeList.sublist(3)
        : <Map<String, dynamic>>[];

    final int userIndex =
    activeList.indexWhere(
          (u) =>
      u['id'].toString() ==
          currentUserId,
    );

    final bool isUserInList =
        userIndex != -1;

    final int userRank =
    isUserInList
        ? _toInt(
      activeList[userIndex]['rank'],
    )
        : activeList.length + 1;

    final String topPercent =
    isUserInList &&
        activeList.isNotEmpty
        ? 'Top ${((userRank / activeList.length) * 100).ceil()}%'
        : 'Unranked';

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor:
          AppColors.background,

          appBar: AppBar(
            title: const Text(
              'Leaderboard',
              style: TextStyle(
                fontWeight:
                FontWeight.w800,
                fontSize: 18,
                color:
                AppColors.textDark,
              ),
            ),
            backgroundColor:
            AppColors.background,
            foregroundColor:
            AppColors.textDark,
            elevation: 0,
            centerTitle: false,
          ),

          body: _isLoading
              ? const Center(
            child:
            CircularProgressIndicator(
              color:
              AppColors.blueInfo,
            ),
          )
              : RefreshIndicator(
            color:
            AppColors.blueInfo,
            onRefresh:
                () => _fetchLeaderboardData(
              showLoading: false,
            ),
            child: Column(
              children: [
                // =================================================
                // FILTERS
                // =================================================

                Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      'XP',
                      'Trails',
                      'Badges',
                    ].map(
                          (filter) {
                        return Padding(
                          padding:
                          const EdgeInsets.only(
                            right: 8,
                          ),
                          child:
                          _buildFilterChip(
                            filter,
                          ),
                        );
                      },
                    ).toList(),
                  ),
                ),

                // =================================================
                // LEADERBOARD
                // =================================================

                Expanded(
                  child: activeList.isEmpty
                      ? ListView(
                    children: const [
                      SizedBox(
                        height: 250,
                        child:
                        Center(
                          child:
                          Text(
                            'No active leaderboard data yet.',
                            style:
                            TextStyle(
                              color:
                              AppColors.textGray,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                      : ListView(
                    padding:
                    const EdgeInsets.fromLTRB(
                      20,
                      4,
                      20,
                      16,
                    ),
                    children: [
                      if (top3.length >= 3)
                        _buildAnimatedPodium(
                          top3,
                        ),

                      if (top3.length >= 3)
                        const SizedBox(
                          height: 24,
                        ),

                      // =================================================
                      // DYNAMIC MOVING RANK LIST
                      // =================================================

                      if (remaining.isNotEmpty)
                        _buildAnimatedRankingList(
                          remaining,
                          currentUserId,
                        ),
                    ],
                  ),
                ),

                // =================================================
                // CURRENT USER FOOTER
                // =================================================

                _buildRankFooter(
                  state,
                  userRank,
                  topPercent,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // FILTER CHIP
  // =========================================================

  Widget _buildFilterChip(
      String filter,
      ) {
    final bool selected =
        selectedFilter == filter;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedFilter = filter;
        });
      },
      child: AnimatedContainer(
        duration:
        const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        decoration:
        BoxDecoration(
          color: selected
              ? AppColors.blueInfo
              : AppColors.blueInfoSoft,
          borderRadius:
          BorderRadius.circular(20),
          boxShadow: selected
              ? [
            BoxShadow(
              color: AppColors.blueInfo
                  .withOpacity(0.18),
              blurRadius: 8,
              offset:
              const Offset(0, 3),
            ),
          ]
              : null,
        ),
        child: Text(
          'By $filter',
          style: TextStyle(
            fontSize: 12,
            fontWeight:
            FontWeight.w700,
            color: selected
                ? Colors.white
                : AppColors.blueInfo,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // PODIUM
  // =========================================================

  Widget _buildAnimatedPodium(
      List<Map<String, dynamic>> top3,
      ) {
    return AnimatedSwitcher(
      duration:
      const Duration(milliseconds: 450),
      switchInCurve:
      Curves.easeOutBack,
      switchOutCurve:
      Curves.easeIn,
      child: Row(
        key: ValueKey(
          top3
              .map((u) =>
          '${u['id']}_${u['rank']}_${u['rawXp']}')
              .join('|'),
        ),
        mainAxisAlignment:
        MainAxisAlignment.center,
        crossAxisAlignment:
        CrossAxisAlignment.end,
        children: [
          Expanded(
            child: _buildPodiumTile(
              top3[1],
              2,
              85,
              AppColors.textFaint,
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: _buildPodiumTile(
              top3[0],
              1,
              110,
              AppColors.badgeGold,
              isFirst: true,
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: _buildPodiumTile(
              top3[2],
              3,
              75,
              AppColors.xpOrange,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PODIUM TILE
  // =========================================================

  Widget _buildPodiumTile(
      Map<String, dynamic> user,
      int rank,
      double height,
      Color accentColor, {
        bool isFirst = false,
      }) {
    final String avatarUrl =
        user['avatar']?.toString() ?? '';

    return Column(
      mainAxisAlignment:
      MainAxisAlignment.end,
      children: [
        if (isFirst)
          const Icon(
            Icons.workspace_premium_rounded,
            color:
            AppColors.badgeGold,
            size: 26,
          )
        else
          const SizedBox(height: 26),

        const SizedBox(height: 4),

        Stack(
          alignment:
          Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration:
              BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: accentColor,
                  width:
                  isFirst ? 3 : 2,
                ),
              ),
              child: ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  30,
                ),
                child:
                avatarUrl.trim().isNotEmpty
                    ? Image.network(
                  avatarUrl,
                  width:
                  isFirst
                      ? 58
                      : 48,
                  height:
                  isFirst
                      ? 58
                      : 48,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (
                      _,
                      __,
                      ___,
                      ) =>
                      _buildAvatarFallback(
                        user['name']
                            .toString(),
                        isFirst,
                      ),
                )
                    : _buildAvatarFallback(
                  user['name']
                      .toString(),
                  isFirst,
                ),
              ),
            ),

            Positioned(
              bottom: -8,
              child: Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration:
                BoxDecoration(
                  color: accentColor,
                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                ),
                child: Text(
                  '$rank',
                  style:
                  const TextStyle(
                    color: Colors.white,
                    fontWeight:
                    FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Text(
          user['name'].toString(),
          style: TextStyle(
            fontWeight:
            FontWeight.w700,
            fontSize:
            isFirst ? 13 : 12,
            color:
            AppColors.textDark,
          ),
          maxLines: 1,
          overflow:
          TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 2),

        _buildAnimatedNumber(
          value: _toInt(user['rawXp']),
          suffix:
          selectedFilter == 'XP'
              ? ' XP'
              : '',
          style:
          const TextStyle(
            fontSize: 10,
            color:
            AppColors.xpOrange,
            fontWeight:
            FontWeight.w800,
          ),
        ),

        const SizedBox(height: 4),

        if (selectedFilter != 'XP')
          Text(
            user['val'].toString(),
            style:
            const TextStyle(
              fontSize: 10,
              color:
              AppColors.blueInfo,
              fontWeight:
              FontWeight.w700,
            ),
          ),

        const SizedBox(height: 8),

        AnimatedContainer(
          duration:
          const Duration(milliseconds: 350),
          height: height,
          width: double.infinity,
          decoration:
          BoxDecoration(
            color: isFirst
                ? AppColors.badgeGold
                : Colors.white,
            borderRadius:
            const BorderRadius.vertical(
              top: Radius.circular(16),
            ),
            border: Border.all(
              color:
              AppColors.cardBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(0.03),
                blurRadius: 6,
                offset:
                const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              '#$rank',
              style: TextStyle(
                fontWeight:
                FontWeight.bold,
                fontSize: 20,
                color: isFirst
                    ? Colors.white
                    .withOpacity(0.65)
                    : AppColors.textFaint,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // DYNAMIC MOVING LIST
  //
  // This is the important part.
  //
  // Each user's position is calculated from their CURRENT
  // index. AnimatedPositioned moves the card when that index
  // changes.
  // =========================================================

  Widget _buildAnimatedRankingList(
      List<Map<String, dynamic>> users,
      String currentUserId,
      ) {
    const double itemHeight = 82;
    const double itemGap = 10;

    final double totalHeight =
        users.length * (itemHeight + itemGap);

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int index = 0;
          index < users.length;
          index++)
            _buildAnimatedPositionedUser(
              user: users[index],
              index: index,
              currentUserId:
              currentUserId,
              itemHeight:
              itemHeight,
              itemGap:
              itemGap,
            ),
        ],
      ),
    );
  }

  Widget _buildAnimatedPositionedUser({
    required Map<String, dynamic> user,
    required int index,
    required String currentUserId,
    required double itemHeight,
    required double itemGap,
  }) {
    final int rank =
    _toInt(user['rank']);

    final int? previousRank =
    _previousRanks[
    user['id'].toString()];

    final int rankDifference =
    previousRank == null
        ? 0
        : previousRank - rank;

    return AnimatedPositioned(
      key: ValueKey(
        user['id'].toString(),
      ),

      // This value changes when the user moves
      // from one rank to another.
      top: index *
          (itemHeight + itemGap),

      left: 0,
      right: 0,

      height: itemHeight,

      duration:
      const Duration(milliseconds: 650),

      curve:
      Curves.easeInOutCubic,

      child: _buildUserListTile(
        user,
        currentUserId,
        rankDifference,
      ),
    );
  }

  // =========================================================
  // USER ROW
  // =========================================================

  Widget _buildUserListTile(
      Map<String, dynamic> user,
      String currentUserId,
      int rankDifference,
      ) {
    final String avatarUrl =
        user['avatar']?.toString() ?? '';

    final bool isCurrentUser =
        user['id'].toString() ==
            currentUserId;

    final int rank =
    _toInt(user['rank']);

    Color rankChangeColor =
        AppColors.trailGreen;

    if (rankDifference < 0) {
      rankChangeColor =
          AppColors.pinkStreak;
    }

    return SoftCard(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      color: isCurrentUser
          ? AppColors.blueInfoSoft
          : Colors.white,
      child: Row(
        children: [
          // =================================================
          // RANK
          // =================================================

          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style:
              const TextStyle(
                fontWeight:
                FontWeight.bold,
                fontSize: 13,
                color:
                AppColors.textGray,
              ),
              textAlign:
              TextAlign.center,
            ),
          ),

          // =================================================
          // AVATAR
          // =================================================

          ClipRRect(
            borderRadius:
            BorderRadius.circular(20),
            child:
            avatarUrl.trim().isNotEmpty
                ? Image.network(
              avatarUrl,
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              errorBuilder:
                  (
                  _,
                  __,
                  ___,
                  ) =>
                  _buildAvatarFallback(
                    user['name']
                        .toString(),
                    false,
                    radius: 18,
                  ),
            )
                : _buildAvatarFallback(
              user['name']
                  .toString(),
              false,
              radius: 18,
            ),
          ),

          const SizedBox(width: 12),

          // =================================================
          // NAME
          // =================================================

          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    user['name']
                        .toString(),
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight.w700,
                      fontSize: 13,
                      color:
                      AppColors.textDark,
                    ),
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                  ),
                ),

                if (isCurrentUser) ...[
                  const SizedBox(width: 6),

                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      AppColors.blueInfo,
                      borderRadius:
                      BorderRadius.circular(
                        6,
                      ),
                    ),
                    child:
                    const Text(
                      'YOU',
                      style:
                      TextStyle(
                        color:
                        Colors.white,
                        fontSize: 8,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),
                  ),
                ],

                // =================================================
                // RANK CHANGE
                // =================================================

                if (rankDifference != 0) ...[
                  const SizedBox(width: 6),

                  _buildRankChangeIndicator(
                    rankDifference,
                    rankChangeColor,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 8),

          // =================================================
          // VALUE
          // =================================================

          Column(
            crossAxisAlignment:
            CrossAxisAlignment.end,
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: [
              if (selectedFilter == 'XP')
                _buildAnimatedNumber(
                  value:
                  _toInt(user['rawXp']),
                  suffix: ' XP',
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 12,
                    color:
                    AppColors.xpOrange,
                  ),
                )
              else
                Text(
                  user['val'].toString(),
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    fontSize: 12,
                    color:
                    AppColors.blueInfo,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // RANK CHANGE INDICATOR
  // =========================================================

  Widget _buildRankChangeIndicator(
      int difference,
      Color color,
      ) {
    final bool movedUp =
        difference > 0;

    final int amount =
    difference.abs();

    return TweenAnimationBuilder<double>(
      tween:
      Tween(begin: 0, end: 1),
      duration:
      const Duration(milliseconds: 700),
      curve:
      Curves.easeOut,
      builder:
          (context, value, child) {
        return Opacity(
          opacity: 1 - (value * 0.15),
          child:
          Transform.translate(
            offset: Offset(
              0,
              movedUp
                  ? -3 * value
                  : 3 * value,
            ),
            child: child,
          ),
        );
      },
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            movedUp
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 13,
            color: color,
          ),
          Text(
            '$amount',
            style:
            TextStyle(
              fontSize: 9,
              fontWeight:
              FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ANIMATED XP NUMBER
  // =========================================================

  Widget _buildAnimatedNumber({
    required int value,
    required String suffix,
    required TextStyle style,
  }) {
    return TweenAnimationBuilder<double>(
      tween:
      Tween<double>(
        begin: 0,
        end: value.toDouble(),
      ),
      duration:
      const Duration(milliseconds: 500),
      curve:
      Curves.easeOut,
      builder:
          (context, animatedValue, _) {
        return Text(
          '${animatedValue.round()}$suffix',
          style: style,
        );
      },
    );
  }

  // =========================================================
  // FOOTER
  // =========================================================

  Widget _buildRankFooter(
      AppState state,
      int userRank,
      String topPercent,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 14,
      ),
      decoration:
      BoxDecoration(
        color:
        AppColors.blueInfoSoft,
        border: const Border(
          top: BorderSide(
            color:
            AppColors.cardBorder,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.blueInfo
                .withOpacity(0.08),
            blurRadius: 10,
            offset:
            const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                'Your Rank (#$userRank)',
                style:
                const TextStyle(
                  fontSize: 10,
                  color:
                  AppColors.textGray,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),

              const SizedBox(height: 2),

              Row(
                children: [
                  Text(
                    topPercent,
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight.w800,
                      fontSize: 16,
                      color:
                      AppColors.blueInfo,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Text(
                    state.userName,
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight.w700,
                      fontSize: 13,
                      color:
                      AppColors.textDark,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Spacer(),

          Container(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            decoration:
            BoxDecoration(
              color:
              AppColors.xpOrange,
              borderRadius:
              BorderRadius.circular(10),
            ),
            child: Text(
              '${state.userXp} XP',
              style:
              const TextStyle(
                color: Colors.white,
                fontWeight:
                FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // AVATAR FALLBACK
  // =========================================================

  Widget _buildAvatarFallback(
      String name,
      bool isFirst, {
        double? radius,
      }) {
    final double rad =
        radius ??
            (isFirst ? 29 : 24);

    final String initial =
    name.isNotEmpty
        ? name[0].toUpperCase()
        : 'E';

    return CircleAvatar(
      radius: rad,
      backgroundColor:
      AppColors.blueInfo,
      child: Text(
        initial,
        style:
        const TextStyle(
          color: Colors.white,
          fontWeight:
          FontWeight.bold,
        ),
      ),
    );
  }
}

// =========================================================
// TOURISM TRAIL TRACKING PAGE
// =========================================================

class TourismTrailTrackingPage
    extends StatefulWidget {
  const TourismTrailTrackingPage({
    super.key,
  });

  @override
  State<TourismTrailTrackingPage>
  createState() =>
      _TourismTrailTrackingPageState();
}

class _TourismTrailTrackingPageState
    extends State<TourismTrailTrackingPage> {
  String selectedCat = 'All';

  final Color primaryPurple =
  const Color(0xFF6D28D9);

  final List<Map<String, dynamic>> trails =
  [
    {
      'title':
      'Kuala Lumpur Heritage Trail',
      'category': 'Heritage',
      'progress': 0.75,
      'stops': 5,
      'visited': 4,
      'imageUrl':
      'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?w=500&q=80',
    },
    {
      'title':
      'Malacca Heritage Trail',
      'category': 'Heritage',
      'progress': 0.40,
      'stops': 5,
      'visited': 2,
      'imageUrl':
      'https://images.unsplash.com/photo-1590059301828-56eb0c242050?w=500&q=80',
    },
    {
      'title':
      'Penang Heritage Trail',
      'category': 'Street Art',
      'progress': 1.00,
      'stops': 6,
      'visited': 6,
      'imageUrl':
      'https://images.unsplash.com/photo-1562678685-586316403223?w=500&q=80',
    },
    {
      'title':
      'Johor Heritage Trail',
      'category': 'Heritage',
      'progress': 0.20,
      'stops': 5,
      'visited': 1,
      'imageUrl':
      'https://images.unsplash.com/photo-1584282479200-244222080f4f?w=500&q=80',
    },
    {
      'title':
      'Perak Heritage Trail',
      'category': 'Food',
      'progress': 0.00,
      'stops': 5,
      'visited': 0,
      'imageUrl':
      'https://images.unsplash.com/photo-1541085388206-896898b1509a?w=500&q=80',
    },
  ];

  Future<void> _handleCheckIn(
      Map<String, dynamic> trail,
      ) async {
    setState(() {
      if (trail['visited'] <
          trail['stops']) {
        trail['visited'] += 1;

        trail['progress'] =
            trail['visited'] /
                trail['stops'];
      }
    });

    // Add XP locally.
    AppState.instance.addXp(100);

    // Sync XP to Supabase.
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user != null) {
      try {
        await DatabaseLink.client
            .from('profiles')
            .update({
          'xp': AppState.instance.userXp,
        })
            .eq(
          'id',
          user.id,
        );
      } catch (e) {
        debugPrint(
          'Failed to sync XP to Supabase: $e',
        );
      }
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          'Checked in at ${trail['title']}! +100 XP Earned 🎉',
        ),
        backgroundColor:
        const Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered =
    selectedCat == 'All'
        ? trails
        : trails
        .where(
          (t) =>
      t['category'] ==
          selectedCat,
    )
        .toList();

    return Scaffold(
      backgroundColor:
      const Color(0xFFF8FAFC),

      appBar: AppBar(
        title: const Text(
          'My Trails',
          style: TextStyle(
            fontWeight:
            FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor:
        Colors.white,
        foregroundColor:
        primaryPurple,
        elevation: 0,
      ),

      body: Column(
        children: [
          // =================================================
          // CATEGORY FILTER
          // =================================================

          SingleChildScrollView(
            scrollDirection:
            Axis.horizontal,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            child: Row(
              children: [
                'All',
                'Heritage',
                'Food',
                'Cultural',
                'Nature',
                'Street Art',
              ].map(
                    (cat) {
                  final bool
                  isSelected =
                      selectedCat ==
                          cat;

                  return Padding(
                    padding:
                    const EdgeInsets.only(
                      right: 8,
                    ),
                    child:
                    ChoiceChip(
                      label:
                      Text(cat),
                      selected:
                      isSelected,
                      onSelected:
                          (_) {
                        setState(() {
                          selectedCat =
                              cat;
                        });
                      },
                      selectedColor:
                      primaryPurple,
                      labelStyle:
                      TextStyle(
                        color:
                        isSelected
                            ? Colors.white
                            : const Color(
                          0xFF0F172A,
                        ),
                        fontSize: 12,
                        fontWeight:
                        isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  );
                },
              ).toList(),
            ),
          ),

          // =================================================
          // TRAIL LIST
          // =================================================

          Expanded(
            child:
            ListView.builder(
              padding:
              const EdgeInsets.all(
                16,
              ),
              itemCount:
              filtered.length,
              itemBuilder:
                  (context, index) {
                final trail =
                filtered[index];

                final double prog =
                trail['progress'];

                final bool done =
                    prog >= 1.0;

                return _TrailCardWithImage(
                  trail: trail,
                  prog: prog,
                  done: done,
                  primaryColor:
                  primaryPurple,
                  onCheckIn:
                      () =>
                      _handleCheckIn(
                        trail,
                      ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================
// TRAIL CARD
// =========================================================

class _TrailCardWithImage
    extends StatefulWidget {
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
  State<_TrailCardWithImage>
  createState() =>
      _TrailCardWithImageState();
}

class _TrailCardWithImageState
    extends State<_TrailCardWithImage> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() {
          _isHovered = true;
        });
      },
      onExit: (_) {
        setState(() {
          _isHovered = false;
        });
      },
      child: AnimatedContainer(
        duration:
        const Duration(milliseconds: 200),
        margin:
        const EdgeInsets.only(
          bottom: 12,
        ),
        transform:
        Matrix4.identity()
          ..translate(
            0.0,
            _isHovered ? -3.0 : 0.0,
          ),
        decoration:
        BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            16,
          ),
          border:
          Border.all(
            color: _isHovered
                ? widget.primaryColor
                : const Color(
              0xFFE2E8F0,
            ),
            width:
            _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? Colors.black
                  .withOpacity(
                0.08,
              )
                  : Colors.black
                  .withOpacity(
                0.02,
              ),
              blurRadius:
              _isHovered ? 12 : 4,
              offset: Offset(
                0,
                _isHovered ? 6 : 2,
              ),
            ),
          ],
        ),
        child: Padding(
          padding:
          const EdgeInsets.all(
            12,
          ),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                child:
                Image.network(
                  widget.trail[
                  'imageUrl'],
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (
                      _,
                      __,
                      ___,
                      ) =>
                      Container(
                        width: 80,
                        height: 80,
                        color:
                        const Color(
                          0xFFF1F5F9,
                        ),
                        child:
                        const Icon(
                          Icons.photo_rounded,
                          color:
                          Color(
                            0xFF94A3B8,
                          ),
                        ),
                      ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment
                          .spaceBetween,
                      children: [
                        Expanded(
                          child:
                          Text(
                            widget.trail[
                            'title'],
                            style:
                            const TextStyle(
                              fontWeight:
                              FontWeight
                                  .bold,
                              fontSize:
                              13,
                              color:
                              Color(
                                0xFF0F172A,
                              ),
                            ),
                            maxLines:
                            1,
                            overflow:
                            TextOverflow
                                .ellipsis,
                          ),
                        ),

                        Text(
                          widget.done
                              ? 'Completed'
                              : '${(widget.prog * 100).toInt()}%',
                          style:
                          TextStyle(
                            fontWeight:
                            FontWeight
                                .bold,
                            fontSize:
                            11,
                            color: widget
                                .done
                                ? const Color(
                              0xFF16A34A,
                            )
                                : widget
                                .primaryColor,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 2),

                    Text(
                      '${widget.trail['category']} • ${widget.trail['visited']}/${widget.trail['stops']} Stops',
                      style:
                      const TextStyle(
                        color:
                        Color(
                          0xFF64748B,
                        ),
                        fontSize: 11,
                      ),
                    ),

                    const SizedBox(height: 10),

                    ClipRRect(
                      borderRadius:
                      BorderRadius
                          .circular(
                        6,
                      ),
                      child:
                      LinearProgressIndicator(
                        value:
                        widget.prog,
                        minHeight:
                        6,
                        backgroundColor:
                        const Color(
                          0xFFF1F5F9,
                        ),
                        valueColor:
                        AlwaysStoppedAnimation<
                            Color>(
                          widget.done
                              ? const Color(
                            0xFF16A34A,
                          )
                              : widget
                              .primaryColor,
                        ),
                      ),
                    ),

                    if (!widget.done) ...[
                      const SizedBox(
                        height: 8,
                      ),
                      Align(
                        alignment:
                        Alignment
                            .centerRight,
                        child:
                        TextButton.icon(
                          style:
                          TextButton
                              .styleFrom(
                            foregroundColor:
                            widget
                                .primaryColor,
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal:
                              8,
                              vertical:
                              2,
                            ),
                            minimumSize:
                            Size.zero,
                          ),
                          onPressed:
                          widget
                              .onCheckIn,
                          icon:
                          const Icon(
                            Icons
                                .add_location_alt_outlined,
                            size: 12,
                          ),
                          label:
                          const Text(
                            'Check In Stop',
                            style:
                            TextStyle(
                              fontSize:
                              10,
                              fontWeight:
                              FontWeight
                                  .bold,
                            ),
                          ),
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