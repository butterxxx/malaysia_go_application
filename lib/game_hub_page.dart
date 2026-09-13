import 'package:flutter/material.dart';

import 'game_quiz_startpage.dart';
import 'mini_challenge_page.dart';
import 'nfc_checkpoint_page.dart';

class GameHubPage extends StatelessWidget {
  const GameHubPage({
    super.key,
    this.onQuizTap,
    this.onMiniChallengeTap,
    this.onNfcTap,
  });

  final VoidCallback? onQuizTap;
  final VoidCallback? onMiniChallengeTap;
  final VoidCallback? onNfcTap;

  static const Color _navy = Color(0xFF07156A);
  static const Color _blue = Color(0xFF1155F5);
  static const Color _grey = Color(0xFF7481A3);
  static const Color _lightBlueBorder = Color(0xFFBFD9FF);

  void _handleTap(
      BuildContext context,
      VoidCallback? onTap,
      String name,
      ) {
    if (onTap != null) {
      onTap();
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$name page'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 900),
        ),
      );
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
                  padding: const EdgeInsets.fromLTRB(14, 8, 18, 0),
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
                            shadowColor: Colors.black.withOpacity(0.10),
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
                            mainAxisAlignment: MainAxisAlignment.center,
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
                          imagePath: 'assets/images/ky/nfc_in.png',
                          aspectRatio: 2.05,
                          onTap: () {
                            if (onNfcTap != null) {
                              onNfcTap!();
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _GameImageCard(
                                imagePath: 'assets/images/ky/quiz_in.png',
                                aspectRatio: 1,
                                onTap: () {
                                  if (onQuizTap != null) {
                                    onQuizTap!();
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
                                onTap: () {
                                  if (onMiniChallengeTap != null) {
                                    onMiniChallengeTap!();
                                    return;
                                  }

                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                      const MiniChallengePage(),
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

class _GameImageCard extends StatelessWidget {
  const _GameImageCard({
    required this.imagePath,
    required this.aspectRatio,
    required this.onTap,
  });

  final String imagePath;
  final double aspectRatio;
  final VoidCallback onTap;

  static const Color _grey = Color(0xFF7481A3);
  static const Color _lightBlueBorder = Color(0xFFBFD9FF);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _lightBlueBorder,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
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
              petalColor: const Color(0xFFFF6FAF),
              centerColor: const Color(0xFFFFD84D),
            ),
          ),

          // flower 2
          Positioned(
            left: 28,
            bottom: 14,
            child: _Flower(
              size: 13,
              petalColor: const Color(0xFFFFC94D),
              centerColor: const Color(0xFFFF8A00),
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
                  borderRadius: BorderRadius.circular(20),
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
                  borderRadius: BorderRadius.circular(20),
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
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (flip) {
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..scale(-1.0, 1.0),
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
