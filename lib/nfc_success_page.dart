import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';

class KyNfcScanSuccessPage extends StatefulWidget {
  final String placeName;
  final String objectName;
  final int reward;
  final int totalPoints;
  final String badgeImageUrl;

  const KyNfcScanSuccessPage({
    super.key,
    required this.placeName,
    required this.objectName,
    required this.reward,
    required this.totalPoints,
    required this.badgeImageUrl,
  });

  @override
  State<KyNfcScanSuccessPage> createState() =>
      _KyNfcScanSuccessPageState();
}

class _KyNfcScanSuccessPageState extends State<KyNfcScanSuccessPage> {
  late final ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();

    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _confettiController.play();
      }
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double cardWidth =
    screen.width > 430 ? 350 : screen.width - 48;

    return Scaffold(
      backgroundColor: const Color(0xFF18B5F6),
      body: Stack(
        children: [
          // =========================================================
          // SAME SKY BACKGROUND AS NFC SCAN PAGE
          // =========================================================
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF109FF4),
                    Color(0xFF3CC7FA),
                    Color(0xFF79DDF6),
                  ],
                ),
              ),
            ),
          ),

          // Clouds
          Positioned(
            left: -28,
            top: 150,
            child: _NfcCloud(
              width: 145,
              opacity: 0.78,
            ),
          ),
          Positioned(
            right: -40,
            top: 280,
            child: _NfcCloud(
              width: 175,
              opacity: 0.70,
            ),
          ),

          // Green landscape
          Positioned(
            left: -45,
            right: -45,
            bottom: -45,
            child: Container(
              height: 225,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF9EE553),
                    Color(0xFF54C332),
                    Color(0xFF2AAE2B),
                  ],
                ),
                borderRadius: BorderRadius.vertical(
                  top: Radius.elliptical(
                    360,
                    110,
                  ),
                ),
              ),
            ),
          ),

          // Small decorative flowers
          const Positioned(
            left: 22,
            bottom: 54,
            child: Icon(
              Icons.local_florist_rounded,
              color: Color(0xFFFF70A9),
              size: 25,
            ),
          ),
          const Positioned(
            right: 24,
            bottom: 80,
            child: Icon(
              Icons.local_florist_rounded,
              color: Color(0xFFFFC53C),
              size: 28,
            ),
          ),

          SafeArea(
            child: Stack(
              children: [
                // Back button
                Positioned(
                  left: 16,
                  top: 12,
                  child: _NfcRoundTopButton(
                    backgroundColor: const Color(0xFF1E9A31),
                    icon: Icons.arrow_back_rounded,
                    iconColor: Colors.white,
                    onTap: () {
                      Navigator.maybePop(context);
                    },
                  ),
                ),

                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      24,
                      16,
                      28,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        // =================================================
                        // MAIN SUCCESS CARD
                        // =================================================
                        Container(
                          width: cardWidth,
                          margin: const EdgeInsets.only(top: 34),
                          padding: const EdgeInsets.fromLTRB(
                            18,
                            74,
                            18,
                            20,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFCF3),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: const Color(0xFFF3E5C7),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.13),
                                blurRadius: 22,
                                offset: const Offset(0, 9),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Unlocked checkpoint badge from Supabase
                              Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 146,
                                    height: 146,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color:
                                        const Color(
                                          0xFFB8EAFF,
                                        ),
                                        width: 8,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                          Colors.black
                                              .withOpacity(
                                            0.10,
                                          ),
                                          blurRadius: 14,
                                          offset:
                                          const Offset(
                                            0,
                                            6,
                                          ),
                                        ),
                                      ],
                                    ),
                                    child: ClipOval(
                                      child:
                                      widget.badgeImageUrl
                                          .trim()
                                          .isNotEmpty
                                          ? Padding(
                                        padding:
                                        const EdgeInsets
                                            .all(
                                          8,
                                        ),
                                        child:
                                        Image.network(
                                          widget
                                              .badgeImageUrl,
                                          fit:
                                          BoxFit.contain,
                                          errorBuilder:
                                              (
                                              _,
                                              __,
                                              ___,
                                              ) {
                                            return const Icon(
                                              Icons
                                                  .workspace_premium_rounded,
                                              color:
                                              Color(
                                                0xFF1155F5,
                                              ),
                                              size:
                                              78,
                                            );
                                          },
                                        ),
                                      )
                                          : const Icon(
                                        Icons
                                            .workspace_premium_rounded,
                                        color:
                                        Color(
                                          0xFF1155F5,
                                        ),
                                        size: 78,
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    right: -2,
                                    bottom: 4,
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration:
                                      BoxDecoration(
                                        color:
                                        const Color(
                                          0xFF20B83A,
                                        ),
                                        shape:
                                        BoxShape.circle,
                                        border:
                                        Border.all(
                                          color:
                                          Colors.white,
                                          width: 4,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                            const Color(
                                              0xFF20B83A,
                                            ).withOpacity(
                                              0.25,
                                            ),
                                            blurRadius:
                                            8,
                                          ),
                                        ],
                                      ),
                                      child:
                                      const Icon(
                                        Icons
                                            .check_rounded,
                                        color:
                                        Colors.white,
                                        size: 28,
                                      ),
                                    ),
                                  ),

                                  const Positioned(
                                    left: -7,
                                    top: 17,
                                    child: Icon(
                                      Icons
                                          .auto_awesome_rounded,
                                      color:
                                      Color(
                                        0xFFFFC628,
                                      ),
                                      size: 25,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              const Text(
                                'Checkpoint Complete!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF071E4A),
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),

                              const SizedBox(height: 8),

                              const Text(
                                'Great job! Your checkpoint badge is now unlocked.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF40506B),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1.4,
                                ),
                              ),

                              const SizedBox(height: 18),

                              // Place card
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5FBFF),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF69C9F6),
                                    width: 1.8,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDDEFFF),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFF9BD8FF),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.location_on_rounded,
                                        color: Color(0xFF1264D8),
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Checkpoint',
                                            style: TextStyle(
                                              color: Color(0xFF1264D8),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            widget.placeName,
                                            style: const TextStyle(
                                              color: Color(0xFF0A2A68),
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            widget.objectName,
                                            style: const TextStyle(
                                              color: Color(0xFF40506B),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 12),

                              // Reward card
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF6DA),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFE8C66A),
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFFE477),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.star_rounded,
                                        color: Color(0xFFF3A600),
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Text(
                                        'Reward earned',
                                        style: TextStyle(
                                          color: Color(0xFF3B2A10),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '+${widget.reward} Points',
                                          style:
                                          const TextStyle(
                                            color:
                                            Color(
                                              0xFF1264D8,
                                            ),
                                            fontSize:
                                            17,
                                            fontWeight:
                                            FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(
                                          height: 2,
                                        ),
                                        Text(
                                          'Total ${widget.totalPoints} pts',
                                          style:
                                          const TextStyle(
                                            color:
                                            Color(
                                              0xFF6A7893,
                                            ),
                                            fontSize:
                                            10.5,
                                            fontWeight:
                                            FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                    const Color(0xFF12B528),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.map_rounded,
                                        size: 22,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Back to Map',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // =================================================
                        // BLUE RIBBON HEADER
                        // =================================================
                        Positioned(
                          top: 0,
                          child: _NfcSuccessRibbonHeader(
                            width: cardWidth > 340 ? 280 : 260,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // =========================================================
                // CONFETTI / PARTY POPPER EFFECT
                // =========================================================
                IgnorePointer(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConfettiWidget(
                      confettiController: _confettiController,
                      blastDirectionality:
                      BlastDirectionality.explosive,
                      shouldLoop: false,
                      emissionFrequency: 0.04,
                      numberOfParticles: 28,
                      maxBlastForce: 18,
                      minBlastForce: 8,
                      gravity: 0.24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NfcSuccessRibbonHeader extends StatelessWidget {
  final double width;

  const _NfcSuccessRibbonHeader({
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -18,
          top: 18,
          child: Transform.rotate(
            angle: -0.10,
            child: Container(
              width: 46,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF0C72E7),
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(7),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: -18,
          top: 18,
          child: Transform.rotate(
            angle: 0.10,
            child: Container(
              width: 46,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF0C72E7),
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(7),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: width,
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1778EE),
                Color(0xFF0B5FD4),
              ],
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: const Color(0xFF074FAE),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFFFD86A),
                size: 17,
              ),
              SizedBox(width: 7),
              Text(
                'CHECKPOINT COMPLETE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NfcRoundTopButton extends StatelessWidget {
  final Color backgroundColor;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _NfcRoundTopButton({
    required this.backgroundColor,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 28,
          ),
        ),
      ),
    );
  }
}

class _NfcCloud extends StatelessWidget {
  final double width;
  final double opacity;

  const _NfcCloud({
    required this.width,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: SizedBox(
        width: width,
        height: width * 0.55,
        child: Stack(
          children: [
            Positioned(
              left: width * 0.10,
              bottom: 0,
              child: Container(
                width: width * 0.72,
                height: width * 0.30,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(width),
                ),
              ),
            ),
            Positioned(
              left: width * 0.18,
              bottom: width * 0.08,
              child: Container(
                width: width * 0.30,
                height: width * 0.30,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: width * 0.40,
              bottom: width * 0.10,
              child: Container(
                width: width * 0.36,
                height: width * 0.36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
