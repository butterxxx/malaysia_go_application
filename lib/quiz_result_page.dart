import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';

import 'database/database_link.dart';

class QuizResultPage extends StatefulWidget {
  final int correctAnswers;
  final int totalSeconds;

  const QuizResultPage({
    super.key,
    required this.correctAnswers,
    required this.totalSeconds,
  });

  @override
  State<QuizResultPage> createState() => _QuizResultPageState();
}

class _QuizResultPageState extends State<QuizResultPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _progressAnimation;
  late final ConfettiController _confettiController;

  // ============================================================
  // DAILY QUIZ POINT REWARD STATE
  //
  // The database is the source of truth.
  // A user can attempt the quiz unlimited times, but can receive
  // at most 100 quiz points per Malaysia calendar day.
  //
  // Example:
  // attempt 1 -> 3/10  = reward tier 30  -> +30
  // attempt 2 -> 5/10  = reward tier 50  -> +20
  // attempt 3 -> 10/10 = reward tier 100 -> +50
  // total quiz points received today = 100
  // ============================================================
  bool _isSavingQuizPoints = true;
  int _pointsAddedThisAttempt = 0;
  int _todayQuizPoints = 0;
  int? _profilePoints;
  String? _quizPointError;

  // ============================================================
  // CALCULATE POINTS
  // ============================================================
  int get earnedPoints {
    if (widget.correctAnswers <= 2) {
      return 0;
    } else if (widget.correctAnswers <= 4) {
      return 30;
    } else if (widget.correctAnswers <= 9) {
      return 50;
    } else {
      return 100;
    }
  }

  // ============================================================
  // SAVE QUIZ POINTS
  //
  // IMPORTANT:
  // Do not read profile.points in Flutter and then write
  // profile.points + x here. The RPC handles the whole operation
  // atomically in PostgreSQL so repeated attempts cannot push the
  // daily quiz reward above 100 points.
  // ============================================================

  Future<void> _saveQuizPoints() async {
    try {
      final dynamic response =
      await DatabaseLink.client.rpc(
        'award_quiz_points',
        params: {
          'p_correct_answers': widget.correctAnswers,
        },
      );

      Map<String, dynamic>? row;

      if (response is List && response.isNotEmpty) {
        final dynamic first = response.first;

        if (first is Map) {
          row = Map<String, dynamic>.from(first);
        }
      } else if (response is Map) {
        row = Map<String, dynamic>.from(response);
      }

      if (row == null) {
        throw Exception(
          'award_quiz_points returned no result.',
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _pointsAddedThisAttempt =
            (row!['points_added'] as num?)?.toInt() ?? 0;

        _todayQuizPoints =
            (row['daily_total'] as num?)?.toInt() ?? 0;

        _profilePoints =
            (row['profile_points'] as num?)?.toInt();

        _isSavingQuizPoints = false;
        _quizPointError = null;
      });
    } catch (e, stackTrace) {
      debugPrint('QUIZ POINT SAVE ERROR: $e');
      debugPrint('QUIZ POINT SAVE STACK: $stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        _isSavingQuizPoints = false;
        _quizPointError =
        'Unable to save quiz points.';
      });
    }
  }

  // ============================================================
  // RESULT MESSAGE
  // ============================================================
  String get resultMessage {
    if (widget.correctAnswers <= 2) {
      return 'Keep trying!';
    } else if (widget.correctAnswers <= 4) {
      return 'Good start!';
    } else if (widget.correctAnswers <= 9) {
      return 'Great Effort!';
    } else {
      return 'Perfect!';
    }
  }

  // ============================================================
  // PROGRESS POSITION
  // ============================================================
  double get targetProgress {
    // Continuous progress based on correct answers:
    // 0/10 = 0%, 2/10 = 20%, 3/10 = 30%,
    // 5/10 = 50%, 10/10 = 100%.
    return (widget.correctAnswers / 10.0).clamp(0.0, 1.0);
  }

  // ============================================================
  // INIT
  // ============================================================
  @override
  void initState() {
    super.initState();

    _saveQuizPoints();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _progressAnimation = Tween<double>(
      begin: 0,
      end: targetProgress,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    // ============================================================
    // CONFETTI
    // Only show the celebration effect when score is 3/10 or above.
    // Uses the same party-popper style as the NFC success page.
    // ============================================================
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );

    Future.delayed(
      const Duration(milliseconds: 300),
          () {
        if (mounted) {
          _controller.forward();

          if (widget.correctAnswers >= 3) {
            _confettiController.play();
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _confettiController.dispose();

    super.dispose();
  }


  // ============================================================
  // BACK CONFIRMATION POPUP
  // ============================================================
  void _showQuitConfirmation() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.68),
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 38,
            vertical: 20,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              22,
              25,
              22,
              22,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFEF8),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: const Color(0xFF0870DF),
                width: 3,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Quit Quiz?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF06458D),
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 24,
                ),

                Row(
                  children: [
                    // ==========================================
                    // GO BACK - GREEN #7BC043
                    // ==========================================
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          // Close popup and stay on Result Page
                          Navigator.pop(dialogContext);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF7BC043),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 5,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Text(
                            'Go Back',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      width: 12,
                    ),

                    // ==========================================
                    // CONFIRM - RED
                    // ==========================================
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          // Close popup
                          Navigator.pop(dialogContext);

                          // Leave Result Page
                          Navigator.pop(context);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF04444),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 5,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Text(
                            'Confirm',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
// RULES POPUP
// ============================================================

  void _showRules() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      barrierDismissible: false,

      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,

          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),

          child: Stack(
            children: [
              Image.asset(
                'assets/images/ky/quiz_rules_popup.png',
                width: double.infinity,
                fit: BoxFit.contain,
              ),

              // Invisible clickable X area
              Positioned(
                top: 10,
                right: 10,

                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(dialogContext);
                  },

                  behavior: HitTestBehavior.opaque,

                  child: Container(
                    width: 72,
                    height: 72,
                    color: Colors.transparent,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // TRY AGAIN
  // Return to Quiz Start Page
  // ============================================================
  void _tryAgain() {
    Navigator.of(context).pop();
  }

  // ============================================================
  // PAGE
  // ============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ======================================================
          // BACKGROUND
          // ======================================================
          Positioned.fill(
            child: Image.asset(
              'assets/images/ky/quiz_background.png',
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              gaplessPlayback: true,
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double screenWidth =
                    constraints.maxWidth;

                final double screenHeight =
                    constraints.maxHeight;

                // ==================================================
                // RESPONSIVE SCALE
                //
                // Design reference:
                // approximately 390 x 844
                //
                // Small phones shrink UI.
                // Large phones will not become excessively large.
                // ==================================================
                final double widthScale =
                    screenWidth / 390;

                final double heightScale =
                    screenHeight / 844;

                final double scale =
                ((widthScale + heightScale) / 2)
                    .clamp(0.78, 1.10);

                double s(double value) {
                  return value * scale;
                }

                final bool smallPhone =
                    screenHeight < 700;

                final double resultYOffset = s(22);

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // ==================================================
                    // BACK BUTTON - TOP LEFT
                    // ==================================================
                    Positioned(
                      top: s(8),
                      left: s(24),
                      child: GestureDetector(
                        onTap: _showQuitConfirmation,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: smallPhone ? s(40) : s(46),
                          height: smallPhone ? s(40) : s(46),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 7,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: const Color(0xFF0868DE),
                            size: smallPhone ? s(29) : s(34),
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // RULE BUTTON - TOP RIGHT
                    // ==================================================
                    Positioned(
                      top: s(8),
                      right: s(14),
                      child: GestureDetector(
                        onTap: _showRules,
                        behavior: HitTestBehavior.opaque,
                        child: Image.asset(
                          'assets/images/ky/rule_icon.png',
                          width: smallPhone ? s(78) : s(86),
                          height: smallPhone ? s(78) : s(86),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),

                    // ==================================================
                    // QUIZ CLASS LOGO
                    // ==================================================
                    Positioned(
                      top: s(10)+ resultYOffset,

                      left: screenWidth * 0.40,
                      right: screenWidth * 0.25,

                      child: Image.asset(
                        'assets/images/ky/quiz_class_logo.png',
                        height: s(150),
                        fit: BoxFit.contain,
                      ),
                    ),

                    // ==================================================
                    // TIGER
                    // ==================================================
                    Positioned(
                      top: (smallPhone
                          ? s(125)
                          : s(140))+
                          resultYOffset,
                      left: screenWidth * 0.28,
                      right: screenWidth * 0.28,
                      child: Image.asset(
                        'assets/images/ky/quiz_tiger.png',
                        height: s(105),
                        fit: BoxFit.contain,
                      ),
                    ),

                    // ==================================================
                    // MAIN RESULT CARD
                    // ==================================================
                    Positioned(
                      top: (smallPhone
                          ? screenHeight * 0.34
                          : screenHeight * 0.35)+
                          resultYOffset,

                      left: screenWidth * 0.055,
                      right: screenWidth * 0.055,

                      bottom: (smallPhone
                          ? screenHeight * 0.19
                          : screenHeight * 0.195)-
                          resultYOffset,

                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFAEB),

                          borderRadius:
                          BorderRadius.circular(
                            s(30),
                          ),

                          border: Border.all(
                            color:
                            const Color(0xFFF3B63A),
                            width: s(2.5),
                          ),

                          boxShadow: [
                            BoxShadow(
                              color:
                              const Color(0x44000000),

                              blurRadius: s(10),

                              offset: Offset(
                                0,
                                s(6),
                              ),
                            ),
                          ],
                        ),

                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            s(18),

                            // 留给上面的 score + ribbon
                            s(82),

                            s(18),

                            s(18),
                          ),

                          child: Column(
                            children: [
                              // ========================================
                              // RESULT DESCRIPTION
                              // ========================================
                              // ========================================
                              // RESULT DESCRIPTION + TOTAL ANSWERING TIME
                              // ========================================
                              // 往下移动文字
                              SizedBox(
                                height: s(15), // ← 调这里，越大越往下
                              ),

                              SizedBox(
                                width: double.infinity,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: RichText(
                                    maxLines: 1,
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: TextStyle(
                                        color: const Color(0xFF4D2113),
                                        fontSize: s(18),
                                        fontWeight: FontWeight.w400, // 其他文字 normal
                                        height: 1.0,
                                      ),
                                      children: [
                                        const TextSpan(
                                          text: 'You got ',
                                        ),

                                        // 1/10 - Bold
                                        TextSpan(
                                          text: '${widget.correctAnswers}/10',
                                          style: const TextStyle(
                                            color: Color(0xFFF04424),
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),

                                        TextSpan(
                                          text: widget.correctAnswers == 1
                                              ? ' question right within '
                                              : ' questions right within ',
                                        ),

                                        // 2s - Bold
                                        TextSpan(
                                          text: '${widget.totalSeconds}s',
                                          style: const TextStyle(
                                            color: Color(0xFFF04424),
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),

                                        const TextSpan(
                                          text: '!',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              SizedBox(
                                height: s(7),
                              ),

                              // ========================================
                              // QUIZ REWARD PILLS
                              // ========================================
                              SizedBox(
                                width: double.infinity,
                                height: s(32),
                                child: Center(
                                  child: _QuizRewardPills(
                                    scale: scale,
                                    isSaving: _isSavingQuizPoints,
                                    pointsAdded:
                                    _pointsAddedThisAttempt,
                                    todayPoints:
                                    _todayQuizPoints,
                                    errorMessage:
                                    _quizPointError,
                                  ),
                                ),
                              ),

                              SizedBox(
                                height: s(7),
                              ),

                              // ========================================
                              // SMALLER RESULT CHECK / PROGRESS BOX
                              // ========================================
                              Expanded(
                                child: Center(
                                  child:
                                  ConstrainedBox(
                                    constraints:
                                    BoxConstraints(
                                      maxHeight:
                                      s(175),
                                    ),

                                    child:
                                    Container(
                                      width:
                                      double.infinity,

                                      padding:
                                      EdgeInsets
                                          .fromLTRB(
                                        s(18), //left
                                        s(17), //up
                                        s(18), //right
                                        s(16), //down
                                      ),

                                      decoration:
                                      BoxDecoration(
                                        color: Colors
                                            .white
                                            .withValues(
                                          alpha: 0.35,
                                        ),

                                        borderRadius:
                                        BorderRadius
                                            .circular(
                                          s(24),
                                        ),

                                        border:
                                        Border.all(
                                          color:
                                          const Color(
                                            0xFFFFDDA0,
                                          ),

                                          width:
                                          s(1.8),
                                        ),
                                      ),

                                      child: Column(
                                        mainAxisAlignment:
                                        MainAxisAlignment
                                            .center,

                                        children: [
                                          // ============================
                                          // 3/10 | 5/10 | 10/10
                                          // ============================
                                          _MilestoneLabels(
                                            scale: scale,
                                          ),

                                          SizedBox(
                                            height:
                                            s(6),
                                          ),

                                          // ============================
                                          // ANIMATED PROGRESS
                                          // ============================
                                          AnimatedBuilder(
                                            animation:
                                            _progressAnimation,

                                            builder:
                                                (
                                                context,
                                                child,
                                                ) {
                                              return _ResultProgressBar(
                                                progress:
                                                _progressAnimation
                                                    .value,

                                                correctAnswers:
                                                widget.correctAnswers,

                                                scale:
                                                scale,
                                              );
                                            },
                                          ),

                                          SizedBox(
                                            height:
                                            s(15),
                                          ),

                                          // ============================
                                          // COIN 30 50 100
                                          // ============================
                                          _MilestoneRewards(
                                            earnedPoints: earnedPoints,
                                            scale: scale,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // SCORE BOX
                    // ==================================================
                    Positioned(
                      top: (smallPhone
                          ? screenHeight * 0.275
                          : screenHeight * 0.285)+
                          resultYOffset,

                      left: screenWidth * 0.31,
                      right: screenWidth * 0.31,

                      child: Container(
                        height: s(62),

                        alignment: Alignment.center,

                        decoration: BoxDecoration(
                          gradient:
                          const LinearGradient(
                            colors: [
                              Color(
                                0xFFFFF4B5,
                              ),

                              Color(
                                0xFFFFD65A,
                              ),
                            ],
                          ),

                          borderRadius:
                          BorderRadius.circular(
                            s(16),
                          ),

                          border: Border.all(
                            color:
                            const Color(
                              0xFFF29A22,
                            ),

                            width: s(2.5),
                          ),

                          boxShadow: [
                            BoxShadow(
                              color:
                              const Color(
                                0x33000000,
                              ),

                              blurRadius: s(5),

                              offset: Offset(
                                0,
                                s(3),
                              ),
                            ),
                          ],
                        ),

                        child: FittedBox(
                          fit: BoxFit.scaleDown,

                          child: Text(
                            '${widget.correctAnswers}/10',

                            style: TextStyle(
                              color:
                              const Color(
                                0xFF5B2916,
                              ),

                              fontSize: s(36),

                              fontWeight:
                              FontWeight.w900,

                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // RESULT MESSAGE RIBBON
                    //
                    // Good start!
                    // Great Effort!
                    // etc.
                    // ==================================================
                    Positioned(
                      top: (smallPhone
                          ? screenHeight * 0.350
                          : screenHeight * 0.360)+
                          resultYOffset,

                      left: screenWidth * 0.16,
                      right: screenWidth * 0.16,

                      child: Container(
                        height: s(57),

                        alignment: Alignment.center,

                        padding:
                        EdgeInsets.symmetric(
                          horizontal: s(12),
                        ),

                        decoration:
                        BoxDecoration(
                          gradient:
                          const LinearGradient(
                            colors: [
                              Color(
                                0xFFE9291D,
                              ),

                              Color(
                                0xFFFF4933,
                              ),

                              Color(
                                0xFFE9291D,
                              ),
                            ],
                          ),

                          borderRadius:
                          BorderRadius.circular(
                            s(22),
                          ),

                          border: Border.all(
                            color:
                            const Color(
                              0xFFB51C14,
                            ),

                            width: s(2.5),
                          ),

                          boxShadow: [
                            BoxShadow(
                              color:
                              const Color(
                                0x44000000,
                              ),

                              blurRadius: s(6),

                              offset: Offset(
                                0,
                                s(4),
                              ),
                            ),
                          ],
                        ),

                        child: FittedBox(
                          fit: BoxFit.scaleDown,

                          child: Text(
                            resultMessage,

                            maxLines: 1,

                            style: TextStyle(
                              color:
                              Colors.white,

                              fontSize: s(25),

                              fontWeight:
                              FontWeight.w900,

                              shadows: const [
                                Shadow(
                                  color:
                                  Color(
                                    0x66000000,
                                  ),

                                  offset:
                                  Offset(
                                    0,
                                    2,
                                  ),

                                  blurRadius:
                                  2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // TRY AGAIN BUTTON
                    // ==================================================
                    Positioned(
                      left: screenWidth * 0.27,
                      right: screenWidth * 0.27,

                      bottom:
                      screenHeight * 0.050,

                      child: GestureDetector(
                        onTap: _tryAgain,

                        behavior:
                        HitTestBehavior.opaque,

                        child: Image.asset(
                          'assets/images/ky/try_again_button.png',

                          height: s(70),

                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // =========================================================
          // CONFETTI / PARTY POPPER EFFECT
          // Only appears when the user gets 3/10 or above.
          // Same settings as the NFC success page.
          // =========================================================
          if (widget.correctAnswers >= 3)
            IgnorePointer(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _confettiController,
                  blastDirectionality: BlastDirectionality.explosive,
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
    );
  }
}

// ============================================================================
// QUIZ REWARD PILLS
// ============================================================================

class _QuizRewardPills extends StatelessWidget {
  final double scale;
  final bool isSaving;
  final int pointsAdded;
  final int todayPoints;
  final String? errorMessage;

  const _QuizRewardPills({
    required this.scale,
    required this.isSaving,
    required this.pointsAdded,
    required this.todayPoints,
    required this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    if (errorMessage != null) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: 10 * scale,
          vertical: 5 * scale,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEEEE),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: const Color(0xFFF3A4A4),
            width: 1.2 * scale,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 15 * scale,
              color: const Color(0xFFD63A2F),
            ),
            SizedBox(width: 5 * scale),
            Text(
              'Unable to save quiz points',
              style: TextStyle(
                color: const Color(0xFFA52D26),
                fontSize: 10.5 * scale,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    final String rewardText;

    if (isSaving) {
      rewardText = 'Saving...';
    } else if (pointsAdded > 0) {
      rewardText = '+$pointsAdded points earned';
    } else if (todayPoints >= 100) {
      rewardText = 'Daily reward complete';
    } else {
      rewardText = 'No extra points';
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // GOLD REWARD PILL
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 8 * scale,
              vertical: 4 * scale,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4C6),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFFFFC94A),
                width: 1.2 * scale,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x22000000),
                  blurRadius: 3 * scale,
                  offset: Offset(0, 1.5 * scale),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSaving)
                  SizedBox(
                    width: 17 * scale,
                    height: 17 * scale,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8 * scale,
                      color: const Color(0xFFD18A00),
                    ),
                  )
                else
                  Image.asset(
                    'assets/images/ky/coin_icon.png',
                    width: 21 * scale,
                    height: 21 * scale,
                    fit: BoxFit.contain,
                  ),
                SizedBox(width: 5 * scale),
                Text(
                  rewardText,
                  style: TextStyle(
                    color: const Color(0xFF6B3A00),
                    fontSize: 10.5 * scale,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(width: 7 * scale),

          // BLUE DAILY LIMIT PILL
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 9 * scale,
              vertical: 5 * scale,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F6FF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFFB9D2FF),
                width: 1.2 * scale,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.today_rounded,
                  size: 13.5 * scale,
                  color: const Color(0xFF0A67D8),
                ),
                SizedBox(width: 4 * scale),
                Text(
                  '$todayPoints/100 today',
                  style: TextStyle(
                    color: const Color(0xFF06458D),
                    fontSize: 10 * scale,
                    fontWeight: FontWeight.w800,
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

// ============================================================================
// MILESTONE LABELS
// Align 3/10, 5/10 and 10/10 with the progress nodes.
// ============================================================================

class _MilestoneLabels extends StatelessWidget {
  final double scale;

  const _MilestoneLabels({
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double nodeSize = 34 * scale;

        // Keep the whole tracker visually centered inside the card.
        final double sidePadding = 6 * scale;

        final double startX =
            sidePadding + nodeSize / 2;

        final double endX =
            width - sidePadding - nodeSize / 2;

        final double usableWidth =
            endX - startX;

        // Balanced visual positions:
        // there is a short line before 3/10,
        // then 3/10, 5/10 and 10/10 are nicely spaced.
        const double firstPosition = 0.22;
        const double secondPosition = 0.50;
        const double thirdPosition = 0.84;

        final double firstCenterX =
            startX + usableWidth * firstPosition;

        final double secondCenterX =
            startX + usableWidth * secondPosition;

        final double thirdCenterX =
            startX + usableWidth * thirdPosition;

        return SizedBox(
          height: 24 * scale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _buildLabel(
                centerX: firstCenterX,
                text: '3/10',
              ),
              _buildLabel(
                centerX: secondCenterX,
                text: '5/10',
              ),
              _buildLabel(
                centerX: thirdCenterX,
                text: '10/10',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLabel({
    required double centerX,
    required String text,
  }) {
    final double itemWidth = 65 * scale;

    return Positioned(
      left: centerX - itemWidth / 2,
      width: itemWidth,
      child: Center(
        child: _ScoreLabel(
          text: text,
          scale: scale,
        ),
      ),
    );
  }
}

// ============================================================================
// MILESTONE REWARDS
// Align 30, 50 and 100 points with the progress nodes.
// ============================================================================

class _MilestoneRewards extends StatelessWidget {
  final int earnedPoints;
  final double scale;

  const _MilestoneRewards({
    required this.earnedPoints,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double nodeSize = 34 * scale;

        // Must match _MilestoneLabels and _ResultProgressBar.
        final double sidePadding = 6 * scale;

        final double startX =
            sidePadding + nodeSize / 2;

        final double endX =
            width - sidePadding - nodeSize / 2;

        final double usableWidth =
            endX - startX;

        const double firstPosition = 0.22;
        const double secondPosition = 0.50;
        const double thirdPosition = 0.84;

        final double firstCenterX =
            startX + usableWidth * firstPosition;

        final double secondCenterX =
            startX + usableWidth * secondPosition;

        final double thirdCenterX =
            startX + usableWidth * thirdPosition;

        return SizedBox(
          height: 38 * scale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _buildReward(
                centerX: firstCenterX,
                points: 30,
                unlocked: earnedPoints >= 30,
              ),
              _buildReward(
                centerX: secondCenterX,
                points: 50,
                unlocked: earnedPoints >= 50,
              ),
              _buildReward(
                centerX: thirdCenterX,
                points: 100,
                unlocked: earnedPoints >= 100,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReward({
    required double centerX,
    required int points,
    required bool unlocked,
  }) {
    final double itemWidth = 90 * scale;

    return Positioned(
      left: centerX - itemWidth / 2,
      width: itemWidth,
      child: Center(
        child: _PointReward(
          points: points,
          unlocked: unlocked,
          scale: scale,
        ),
      ),
    );
  }
}

// ============================================================================
// SCORE LABEL
// ============================================================================

class _ScoreLabel extends StatelessWidget {
  final String text;
  final double scale;

  const _ScoreLabel({
    required this.text,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,

      style: TextStyle(
        color: const Color(
          0xFFE84724,
        ),

        fontSize: 17 * scale,

        fontWeight:
        FontWeight.w900,
      ),
    );
  }
}

// ============================================================================
// POINT REWARD
// ============================================================================

class _PointReward extends StatelessWidget {
  final int points;
  final bool unlocked;
  final double scale;

  const _PointReward({
    required this.points,
    required this.unlocked,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration:
      const Duration(
        milliseconds: 400,
      ),

      opacity:
      unlocked ? 1.0 : 0.38,

      child: Row(
        mainAxisSize:
        MainAxisSize.min,

        children: [
          Image.asset(
            'assets/images/ky/coin_icon.png',

            width: 32 * scale,
            height: 32 * scale,

            fit: BoxFit.contain,
          ),

          SizedBox(
            width: 4 * scale,
          ),

          Text(
            '$points',

            style: TextStyle(
              color: unlocked
                  ? const Color(
                0xFF4A210E,
              )
                  : Colors.grey,

              fontSize:
              19 * scale,

              fontWeight:
              FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// ANIMATED RESULT PROGRESS BAR
// ============================================================================

class _ResultProgressBar extends StatelessWidget {
  final double progress;
  final int correctAnswers;
  final double scale;

  const _ResultProgressBar({
    required this.progress,
    required this.correctAnswers,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double nodeSize = 34 * scale;

        // ============================================================
        // CENTER THE WHOLE PROGRESS TRACKER
        // ============================================================
        // Equal left/right padding keeps the complete tracker centered.
        final double sidePadding = 6 * scale;

        final double startX =
            sidePadding + nodeSize / 2;

        final double endX =
            width - sidePadding - nodeSize / 2;

        final double usableWidth =
            endX - startX;

        // ============================================================
        // VISUAL NODE POSITIONS
        // ============================================================
        // Balanced spacing:
        //
        //      3/10             5/10              10/10
        // -------●----------------●------------------●---
        //
        // A short section is kept before the first milestone.
        const double firstPosition = 0.22;
        const double secondPosition = 0.50;
        const double thirdPosition = 0.84;

        final double firstCenterX =
            startX + usableWidth * firstPosition;

        final double secondCenterX =
            startX + usableWidth * secondPosition;

        final double thirdCenterX =
            startX + usableWidth * thirdPosition;

        final double firstX =
            firstCenterX - nodeSize / 2;

        final double secondX =
            secondCenterX - nodeSize / 2;

        final double thirdX =
            thirdCenterX - nodeSize / 2;

        // ============================================================
        // REAL QUIZ PROGRESS -> VISUAL PROGRESS
        // ============================================================
        // 2/10 stops just before 3/10.
        // 3/10 reaches the first node.
        // 5/10 reaches the second node.
        // 10/10 reaches the final node.
        double visualProgress;

        if (progress <= 0.30) {
          visualProgress =
              (progress / 0.30) * firstPosition;
        } else if (progress <= 0.50) {
          final double sectionProgress =
              (progress - 0.30) / 0.20;

          visualProgress =
              firstPosition +
                  sectionProgress *
                      (secondPosition - firstPosition);
        } else {
          final double sectionProgress =
              (progress - 0.50) / 0.50;

          visualProgress =
              secondPosition +
                  sectionProgress *
                      (thirdPosition - secondPosition);
        }

        visualProgress =
            visualProgress.clamp(0.0, thirdPosition);

        return SizedBox(
          height: 46 * scale,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              // ======================================================
              // GREY BASE LINE
              // ======================================================
              Positioned(
                left: startX,
                width: usableWidth * thirdPosition,
                top: 19 * scale,
                child: Container(
                  height: 6 * scale,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC8C8C8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),

              // ======================================================
              // GREEN ANIMATED LINE
              // ======================================================
              Positioned(
                left: startX,
                top: 19 * scale,
                child: Container(
                  width: usableWidth * visualProgress,
                  height: 6 * scale,
                  decoration: BoxDecoration(
                    color: const Color(0xFF18C52F),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),

              // ======================================================
              // 3/10 NODE
              // ======================================================
              Positioned(
                left: firstX,
                child: _ProgressNode(
                  active:
                  correctAnswers >= 3 &&
                      progress >= 0.30,
                  scale: scale,
                ),
              ),

              // ======================================================
              // 5/10 NODE
              // ======================================================
              Positioned(
                left: secondX,
                child: _ProgressNode(
                  active:
                  correctAnswers >= 5 &&
                      progress >= 0.50,
                  scale: scale,
                ),
              ),

              // ======================================================
              // 10/10 NODE
              // ======================================================
              Positioned(
                left: thirdX,
                child: _ProgressNode(
                  active:
                  correctAnswers >= 10 &&
                      progress >= 0.99,
                  scale: scale,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// PROGRESS NODE
// ============================================================================

class _ProgressNode extends StatelessWidget {
  final bool active;
  final double scale;

  const _ProgressNode({
    required this.active,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    final double size =
        34 * scale;

    return AnimatedContainer(
      duration:
      const Duration(
        milliseconds: 300,
      ),

      width: size,
      height: size,

      decoration:
      BoxDecoration(
        shape:
        BoxShape.circle,

        color: active
            ? const Color(
          0xFF43B929,
        )
            : const Color(
          0xFFBDBDBD,
        ),

        border: Border.all(
          color: active
              ? Colors.white
              : const Color(
            0xFFD0D0D0,
          ),

          width:
          3 * scale,
        ),

        boxShadow: active
            ? [
          BoxShadow(
            color:
            const Color(
              0x55000000,
            ),

            blurRadius:
            4 * scale,

            offset: Offset(
              0,
              2 * scale,
            ),
          ),
        ]
            : null,
      ),

      child: active
          ? Icon(
        Icons.check_rounded,

        color:
        Colors.white,

        size:
        23 * scale,
      )
          : null,
    );
  }
}
