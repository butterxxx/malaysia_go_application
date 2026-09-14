import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'game_quiz_startpage.dart';
import 'mini_challenge_page.dart';
import 'nfc_checkpoint_page.dart';

class GameHubPage extends StatefulWidget {
  const GameHubPage({
    super.key,
    this.onQuizTap,
    this.onMiniChallengeTap,
    this.onNfcTap,
  });

  final VoidCallback? onQuizTap;
  final VoidCallback? onMiniChallengeTap;
  final VoidCallback? onNfcTap;

  @override
  State<GameHubPage> createState() => _GameHubPageState();
}

class _GameHubPageState extends State<GameHubPage> {
  static const Color _navy = Color(0xFF07156A);
  static const Color _blue = Color(0xFF1155F5);
  static const Color _grey = Color(0xFF7481A3);

  // ============================================================
  // MINI CHALLENGE NEW BADGE STATE
  // ============================================================

  bool _showMiniChallengeNew = false;

  @override
  void initState() {
    super.initState();

    _loadMiniChallengeNewStatus();

    // Safety re-check after first frame in case Supabase Auth
    // has not restored the current user yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshMiniChallengeStatusAfterEntry();
    });
  }

  // ============================================================
  // CHECK MINI CHALLENGE NEW STATUS
  // ============================================================

  Future<void> _refreshMiniChallengeStatusAfterEntry() async {
    for (int attempt = 0; attempt < 6; attempt++) {
      if (!mounted) {
        return;
      }

      if (DatabaseLink.client.auth.currentUser != null) {
        await _loadMiniChallengeNewStatus();
        return;
      }

      await Future<void>.delayed(
        const Duration(milliseconds: 250),
      );
    }
  }

  Future<String?> _getActiveMiniChallengeCode() async {
    final List<dynamic> activeChallenges =
    await DatabaseLink.client
        .from('mini_challenges')
        .select('challenge_code')
        .eq('active', true)
        .order(
      'created_at',
      ascending: false,
    )
        .limit(1);

    if (activeChallenges.isEmpty) {
      return null;
    }

    final Map<String, dynamic> activeChallenge =
    Map<String, dynamic>.from(
      activeChallenges.first as Map,
    );

    final String challengeCode =
        activeChallenge['challenge_code']
            ?.toString()
            .trim() ??
            '';

    if (challengeCode.isEmpty) {
      return null;
    }

    return challengeCode;
  }

  Future<void> _loadMiniChallengeNewStatus() async {
    try {
      final user =
          DatabaseLink.client.auth.currentUser;

      // No logged-in user -> don't show NEW.
      if (user == null) {
        if (!mounted) {
          return;
        }

        setState(() {
          _showMiniChallengeNew = false;
        });

        return;
      }

      // --------------------------------------------------------
      // 1. Get the latest active Mini Challenge.
      // --------------------------------------------------------
      final String? challengeCode =
      await _getActiveMiniChallengeCode();

      // No active challenge -> no NEW badge.
      if (challengeCode == null) {
        if (!mounted) {
          return;
        }

        setState(() {
          _showMiniChallengeNew = false;
        });

        return;
      }

      // --------------------------------------------------------
      // 2. Check whether THIS user has already opened/viewed
      //    THIS active Mini Challenge.
      //
      // No view record -> show NEW
      // View record    -> hide NEW
      // --------------------------------------------------------
      final List<dynamic> viewedRows =
      await DatabaseLink.client
          .from('mini_challenge_views')
          .select('id')
          .eq(
        'user_id',
        user.id,
      )
          .eq(
        'challenge_id',
        challengeCode,
      )
          .limit(1);

      final bool alreadyViewed =
          viewedRows.isNotEmpty;

      if (!mounted) {
        return;
      }

      setState(() {
        _showMiniChallengeNew = !alreadyViewed;
      });

      debugPrint(
        'Game Hub Mini Challenge NEW status: '
            'challenge=$challengeCode, '
            'viewed=$alreadyViewed, '
            'showNew=$_showMiniChallengeNew',
      );
    } catch (e) {
      debugPrint(
        'Unable to check Mini Challenge NEW status: $e',
      );

      // Fail safely if the DB query fails.
      if (!mounted) {
        return;
      }

      setState(() {
        _showMiniChallengeNew = false;
      });
    }
  }

  Future<void> _markMiniChallengeAsViewed() async {
    try {
      final user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        return;
      }

      final String? challengeCode =
      await _getActiveMiniChallengeCode();

      if (challengeCode == null) {
        return;
      }

      // One row per user + challenge.
      // If the row already exists, upsert keeps it unique.
      await DatabaseLink.client
          .from('mini_challenge_views')
          .upsert(
        {
          'user_id': user.id,
          'challenge_id': challengeCode,
        },
        onConflict: 'user_id,challenge_id',
      );

      if (!mounted) {
        return;
      }

      // User has opened the Mini Challenge, so remove NEW immediately.
      setState(() {
        _showMiniChallengeNew = false;
      });

      debugPrint(
        'Mini Challenge marked as viewed: '
            'user=${user.id}, '
            'challenge=$challengeCode',
      );
    } catch (e) {
      debugPrint(
        'Unable to mark Mini Challenge as viewed: $e',
      );
    }
  }

  // ============================================================
  // OPEN MINI CHALLENGE
  // ============================================================

  Future<void> _openMiniChallenge() async {
    // The moment the user taps Mini Challenge, mark this
    // active challenge as viewed and remove NEW.
    await _markMiniChallengeAsViewed();

    if (!mounted) {
      return;
    }

    // If parent supplied its own navigation callback,
    // keep the original behaviour.
    if (widget.onMiniChallengeTap != null) {
      widget.onMiniChallengeTap!();
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MiniChallengePage(),
      ),
    );

    if (!mounted) {
      return;
    }

    // Re-check after returning in case Admin has published
    // another active challenge while the user was away.
    await _loadMiniChallengeNewStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // ========================================================
                // HEADER
                // ========================================================
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    14,
                    8,
                    18,
                    0,
                  ),
                  child: SizedBox(
                    height: 84,
                    child: Stack(
                      children: [
                        // ------------------------------------------------
                        // BACK BUTTON - TOP LEFT
                        // ------------------------------------------------
                        Positioned(
                          left: 0,
                          top: 2,
                          child: Material(
                            color: Colors.white,
                            elevation: 3,
                            shadowColor:
                            Colors.black.withValues(alpha: 0.10),
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).maybePop();
                              },
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 46,
                                height: 46,
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 25,
                                  color: _blue,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // ------------------------------------------------
                        // TITLE + SUBTITLE
                        // ------------------------------------------------
                        const Positioned.fill(
                          child: Column(
                            mainAxisAlignment:
                            MainAxisAlignment.center,
                            children: [
                              SizedBox(height: 2),
                              Text(
                                'Game',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: _navy,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Choose a game and start exploring!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: _grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ========================================================
                // GAME CARDS
                // ========================================================
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      18,
                      10,
                      18,
                      90,
                    ),
                    child: Column(
                      children: [
                        // ------------------------------------------------
                        // NFC CHECKPOINT - FIRST ROW
                        // ------------------------------------------------
                        _GameImageCard(
                          imagePath:
                          'assets/images/ky/nfc_in.png',
                          aspectRatio: 2.05,
                          onTap: () {
                            if (widget.onNfcTap != null) {
                              widget.onNfcTap!();
                              return;
                            }

                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                const NfcCheckpointPage(),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 16),

                        // ------------------------------------------------
                        // QUIZ + MINI CHALLENGE - SECOND ROW
                        // ------------------------------------------------
                        Row(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _GameImageCard(
                                imagePath:
                                'assets/images/ky/quiz_in.png',
                                aspectRatio: 1,
                                onTap: () {
                                  if (widget.onQuizTap != null) {
                                    widget.onQuizTap!();
                                    return;
                                  }

                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                      const GameQuizStartPage(),
                                    ),
                                  );
                                },
                              ),
                            ),

                            const SizedBox(width: 14),

                            Expanded(
                              child: _GameImageCard(
                                imagePath:
                                'assets/images/ky/mini challenge_in.png',
                                aspectRatio: 1,

                                // ========================================
                                // NEW BADGE
                                // ========================================
                                showNewBadge:
                                _showMiniChallengeNew,

                                onTap: _openMiniChallenge,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // ============================================================
            // BOTTOM GRASS DECORATION
            // ============================================================
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: _BottomGrassDecoration(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// GAME IMAGE CARD
// ======================================================================

class _GameImageCard extends StatelessWidget {
  const _GameImageCard({
    required this.imagePath,
    required this.aspectRatio,
    required this.onTap,
    this.showNewBadge = false,
  });

  final String imagePath;
  final double aspectRatio;
  final VoidCallback onTap;

  // Show little NEW badge at top-right.
  final bool showNewBadge;

  static const Color _grey =
  Color(0xFF7481A3);

  static const Color _lightBlueBorder =
  Color(0xFFBFD9FF);

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ============================================================
        // ORIGINAL CARD
        // ============================================================
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: _lightBlueBorder,
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: Image.asset(
                  imagePath,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return Container(
                      color: const Color(0xFFF6F8FC),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Image not found\n$imagePath',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: _grey,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),

        // ============================================================
        // NEW BADGE - TOP RIGHT
        // ============================================================
        if (showNewBadge)
          Positioned(
            top: 9,
            right: 9,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4D6D),
                  borderRadius:
                  BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                      Colors.black.withValues(alpha: 0.16),
                      blurRadius: 7,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Text(
                  'NEW',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.5,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ======================================================================
// BOTTOM GRASS DECORATION
// ======================================================================

class _BottomGrassDecoration extends StatelessWidget {
  const _BottomGrassDecoration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      child: Stack(
        children: [
          // LEFT GRASS
          Positioned(
            left: -8,
            bottom: -6,
            child: _GrassCluster(
              flip: false,
            ),
          ),

          // RIGHT GRASS
          Positioned(
            right: -8,
            bottom: -6,
            child: _GrassCluster(
              flip: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _GrassCluster extends StatelessWidget {
  const _GrassCluster({
    required this.flip,
  });

  final bool flip;

  @override
  Widget build(BuildContext context) {
    Widget content = SizedBox(
      width: 108,
      height: 60,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // green base
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              width: 84,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF7ED957),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),

          Positioned(
            left: 16,
            bottom: 10,
            child: Container(
              width: 40,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF56C05A),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          Positioned(
            left: 48,
            bottom: 8,
            child: Container(
              width: 32,
              height: 22,
              decoration: BoxDecoration(
                color: const Color(0xFF8DE36A),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          // flower 1
          Positioned(
            left: 52,
            bottom: 18,
            child: _Flower(
              size: 16,
              petalColor:
              const Color(0xFFFF6FAF),
              centerColor:
              const Color(0xFFFFD84D),
            ),
          ),

          // flower 2
          Positioned(
            left: 28,
            bottom: 14,
            child: _Flower(
              size: 13,
              petalColor:
              const Color(0xFFFFC94D),
              centerColor:
              const Color(0xFFFF8A00),
            ),
          ),

          // leaf shapes
          Positioned(
            left: 6,
            bottom: 20,
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 18,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF4DBB63),
                  borderRadius:
                  BorderRadius.circular(20),
                ),
              ),
            ),
          ),

          Positioned(
            left: 18,
            bottom: 26,
            child: Transform.rotate(
              angle: 0.35,
              child: Container(
                width: 16,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(0xFF63CC6F),
                  borderRadius:
                  BorderRadius.circular(20),
                ),
              ),
            ),
          ),

          Positioned(
            left: 70,
            bottom: 20,
            child: Transform.rotate(
              angle: 0.4,
              child: Container(
                width: 14,
                height: 22,
                decoration: BoxDecoration(
                  color: const Color(0xFF5ACB6C),
                  borderRadius:
                  BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (flip) {
      return Transform.flip(
        flipX: true,
        child: content,
      );
    }

    return content;
  }
}

class _Flower extends StatelessWidget {
  const _Flower({
    required this.size,
    required this.petalColor,
    required this.centerColor,
  });

  final double size;
  final Color petalColor;
  final Color centerColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            bottom: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            left: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Positioned(
            right: 0,
            child: _Petal(
              size: size * 0.42,
              color: petalColor,
            ),
          ),
          Container(
            width: size * 0.34,
            height: size * 0.34,
            decoration: BoxDecoration(
              color: centerColor,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}

class _Petal extends StatelessWidget {
  const _Petal({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}
