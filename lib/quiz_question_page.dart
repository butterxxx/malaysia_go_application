import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'quiz_result_page.dart';

class QuizQuestionPage extends StatefulWidget {
  const QuizQuestionPage({super.key});

  @override
  State<QuizQuestionPage> createState() => _QuizQuestionPageState();
}

class _QuizQuestionPageState extends State<QuizQuestionPage> {
  // ============================================================
  // SUPABASE
  // ============================================================

  final SupabaseClient _supabase = Supabase.instance.client;

  // ============================================================
  // QUIZ DATA
  // ============================================================

  List<Map<String, dynamic>> _quizQuestions = [];

  int _currentQuestionIndex = 0;
  int _correctCount = 0;

  String? _selectedAnswer;

  bool _answerLocked = false;

  // ============================================================
  // TIMER
  // ============================================================

  Timer? _timer;

  // Each question has 20 seconds.
  int _secondsLeft = 20;

  // Counts ONLY user's answering time.
  // 1.5-second answer reveal delay is NOT included.
  final Stopwatch _questionStopwatch = Stopwatch();

  int _totalAnswerMilliseconds = 0;

  // ============================================================
  // PAGE STATE
  // ============================================================

  bool _isLoading = true;

  String? _errorMessage;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadQuizQuestions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _questionStopwatch.stop();

    super.dispose();
  }

  // ============================================================
  // LOAD QUESTIONS FROM SUPABASE
  // RANDOMLY CHOOSE 10
  // ============================================================

  Future<void> _loadQuizQuestions() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final data = await _supabase
          .from('quiz_questions')
          .select()
          .eq('is_active', true);

      final List<Map<String, dynamic>> allQuestions =
      List<Map<String, dynamic>>.from(data);

      if (allQuestions.length < 10) {
        throw Exception(
          'Only ${allQuestions.length} active quiz questions were loaded. '
              'At least 10 are required.',
        );
      }

      // Randomise all questions
      allQuestions.shuffle(Random());

      // Take only 10 questions
      final selectedQuestions =
      allQuestions.take(10).toList();

      if (!mounted) return;

      setState(() {
        _quizQuestions = selectedQuestions;

        _currentQuestionIndex = 0;

        _correctCount = 0;

        _selectedAnswer = null;

        _answerLocked = false;

        _totalAnswerMilliseconds = 0;

        _isLoading = false;
      });

      _startTimer();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;

        _errorMessage =
        'Unable to load quiz questions.\n\n$error';
      });
    }
  }

  // ============================================================
  // START 20 SECOND TIMER
  // ============================================================

  void _startTimer() {
    _timer?.cancel();

    if (!mounted) return;

    _questionStopwatch
      ..reset()
      ..start();

    setState(() {
      _secondsLeft = 20;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_secondsLeft > 1) {
          setState(() {
            _secondsLeft--;
          });
        } else {
          timer.cancel();

          setState(() {
            _secondsLeft = 0;
          });

          _handleTimeOut();
        }
      },
    );
  }

  // ============================================================
  // TIME OUT
  // ============================================================

  void _handleTimeOut() {
    if (_answerLocked) {
      return;
    }

    _questionStopwatch.stop();

    _totalAnswerMilliseconds +=
        _questionStopwatch.elapsedMilliseconds;

    // Time out = wrong
    setState(() {
      _answerLocked = true;
      _selectedAnswer = null;
    });

    // Show correct answer for 1.5 seconds
    Future.delayed(
      const Duration(milliseconds: 1500),
          () {
        if (!mounted) return;

        _nextQuestion();
      },
    );
  }

  // ============================================================
  // USER SELECT ANSWER
  // ============================================================

  void _selectAnswer(String answer) {
    if (_answerLocked) {
      return;
    }

    _timer?.cancel();

    _questionStopwatch.stop();

    _totalAnswerMilliseconds +=
        _questionStopwatch.elapsedMilliseconds;

    final Map<String, dynamic> question =
    _quizQuestions[_currentQuestionIndex];

    final String correctAnswer =
    question['correct_answer']
        .toString()
        .trim()
        .toUpperCase();

    final bool isCorrect =
        answer.toUpperCase() == correctAnswer;

    setState(() {
      _selectedAnswer = answer;

      _answerLocked = true;

      if (isCorrect) {
        _correctCount++;
      }
    });

    // Show answer result for 1.5 seconds
    Future.delayed(
      const Duration(milliseconds: 1500),
          () {
        if (!mounted) return;

        _nextQuestion();
      },
    );
  }

  // ============================================================
  // NEXT QUESTION
  // ============================================================

  void _nextQuestion() {
    if (_currentQuestionIndex <
        _quizQuestions.length - 1) {
      setState(() {
        _currentQuestionIndex++;

        _selectedAnswer = null;

        _answerLocked = false;

        _secondsLeft = 20;
      });

      _startTimer();
    } else {
      _timer?.cancel();

      final int totalSeconds =
      (_totalAnswerMilliseconds / 1000).ceil();

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              QuizResultPage(
                correctAnswers:
                _correctCount,
                totalSeconds:
                totalSeconds,
              ),
        ),
      );
    }
  }


  // ============================================================
// QUIT QUIZ CONFIRMATION POPUP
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
              // Popup background
              color: const Color(0xFFFFFEF8),

              borderRadius: BorderRadius.circular(26),

              // Blue border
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

                // ==================================================
                // TITLE
                // ==================================================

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

                // ==================================================
                // BUTTONS
                // ==================================================

                Row(
                  children: [

                    // ==================================================
                    // GO BACK - CYAN
                    // ==================================================

                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          // Close popup and continue quiz
                          Navigator.pop(
                            dialogContext,
                          );
                        },

                        behavior: HitTestBehavior.opaque,

                        child: Container(
                          height: 50,

                          alignment: Alignment.center,

                          decoration: BoxDecoration(
                            // Cyan
                            color: const Color(
                              0xFF7BC043,
                            ),

                            borderRadius:
                            BorderRadius.circular(15),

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

                    // ==================================================
                    // CONFIRM - RED
                    // ==================================================

                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          // Stop quiz timer
                          _timer?.cancel();

                          // Stop stopwatch
                          _questionStopwatch.stop();

                          // Close popup
                          Navigator.pop(
                            dialogContext,
                          );

                          // Leave Quiz
                          Navigator.pop(
                            context,
                          );
                        },

                        behavior: HitTestBehavior.opaque,

                        child: Container(
                          height: 50,

                          alignment: Alignment.center,

                          decoration: BoxDecoration(
                            // Red
                            color: const Color(
                              0xFFF04444,
                            ),

                            borderRadius:
                            BorderRadius.circular(15),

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

      barrierColor:
      Colors.black.withValues(alpha: 0.72),

      barrierDismissible: false,

      builder: (dialogContext) {
        return Dialog(
          backgroundColor:
          Colors.transparent,

          elevation: 0,

          insetPadding:
          const EdgeInsets.symmetric(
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
                    Navigator.pop(
                      dialogContext,
                    );
                  },

                  behavior:
                  HitTestBehavior.opaque,

                  child: Container(
                    width: 72,
                    height: 72,
                    color:
                    Colors.transparent,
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
  // GET OPTION TEXT
  // ============================================================

  String _getOptionText(
      Map<String, dynamic> question,
      String letter,
      ) {
    switch (letter) {
      case 'A':
        return question['option_a']
            .toString();

      case 'B':
        return question['option_b']
            .toString();

      case 'C':
        return question['option_c']
            .toString();

      case 'D':
        return question['option_d']
            .toString();

      default:
        return '';
    }
  }

  // ============================================================
  // QUESTION FONT SIZE
  //
  // Short question = bigger
  // Long question = smaller
  // ============================================================

  double _getQuestionFontSize(
      String question,
      bool compact,
      ) {
    if (compact) {
      if (question.length <= 40) {
        return 19;
      }

      if (question.length <= 65) {
        return 17;
      }

      if (question.length <= 90) {
        return 15;
      }

      return 13.5;
    }

    if (question.length <= 40) {
      return 22;
    }

    if (question.length <= 65) {
      return 19;
    }

    if (question.length <= 90) {
      return 17;
    }

    return 15;
  }

  // ============================================================
  // RESPONSIVE QUESTION TEXT
  // ============================================================

  Widget _buildQuestionText(
      String question,
      bool compact,
      ) {
    return SizedBox(
      // CHANGED:
      // Smaller than previous 82 / 105
      height:
      compact ? 62 : 78,

      width:
      double.infinity,

      child: Center(
        child: Text(
          question,

          textAlign:
          TextAlign.center,

          maxLines: 5,

          overflow:
          TextOverflow.ellipsis,

          style: TextStyle(
            color:
            const Color(
              0xFF06458D,
            ),

            fontSize:
            _getQuestionFontSize(
              question,
              compact,
            ),

            fontWeight:
            FontWeight.w900,

            height: 1.10,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // OPTION BACKGROUND
  // ============================================================

  Color _getOptionBackground(
      String letter,
      String correctAnswer,
      ) {
    if (!_answerLocked) {
      return const Color(
        0xFFF3F8FF,
      );
    }

    // Correct answer
    if (letter == correctAnswer) {
      return const Color(
        0xFF0769DB,
      );
    }

    // Selected wrong answer
    if (_selectedAnswer == letter &&
        letter != correctAnswer) {
      return const Color(
        0xFFFFE8EA,
      );
    }

    return const Color(
      0xFFF3F8FF,
    );
  }

  // ============================================================
  // OPTION BORDER
  // ============================================================

  Color _getOptionBorder(
      String letter,
      String correctAnswer,
      ) {
    if (!_answerLocked) {
      return const Color(
        0xFFA7D1FA,
      );
    }

    if (letter == correctAnswer) {
      return const Color(
        0xFF005AC7,
      );
    }

    if (_selectedAnswer == letter &&
        letter != correctAnswer) {
      return const Color(
        0xFFFF5A66,
      );
    }

    return const Color(
      0xFFA7D1FA,
    );
  }

  // ============================================================
  // OPTION TEXT COLOR
  // ============================================================

  Color _getOptionTextColor(
      String letter,
      String correctAnswer,
      ) {
    if (_answerLocked &&
        letter == correctAnswer) {
      return Colors.white;
    }

    if (_answerLocked &&
        _selectedAnswer == letter &&
        letter != correctAnswer) {
      return const Color(
        0xFFE13A46,
      );
    }

    return const Color(
      0xFF103D80,
    );
  }

  // ============================================================
  // OPTION LETTER CIRCLE COLOR
  // ============================================================

  Color _getLetterCircleColor(
      String letter,
      String correctAnswer,
      ) {
    if (_answerLocked &&
        letter == correctAnswer) {
      return Colors.transparent;
    }

    if (_answerLocked &&
        _selectedAnswer == letter &&
        letter != correctAnswer) {
      return const Color(
        0xFFFF5A66,
      );
    }

    return const Color(
      0xFF0963CF,
    );
  }

  // ============================================================
  // RIGHT ANSWER ICON
  // ============================================================

  Widget _buildRightAnswerIcon(
      String letter,
      String correctAnswer,
      bool compact,
      ) {
    // CHANGED:
    // Previous = 34 / 42
    // New = slightly smaller
    final double size =
    compact ? 29 : 35;

    // Correct answer
    if (_answerLocked &&
        letter == correctAnswer) {
      return Container(
        width: size,
        height: size,

        decoration:
        const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),

        child: Icon(
          Icons.check_rounded,

          color:
          const Color(
            0xFF0868DE,
          ),

          size:
          compact ? 21 : 25,
        ),
      );
    }

    // Wrong selected answer
    if (_answerLocked &&
        _selectedAnswer == letter &&
        letter != correctAnswer) {
      return Container(
        width: size,
        height: size,

        decoration:
        const BoxDecoration(
          color:
          Color(
            0xFFFF5A66,
          ),
          shape:
          BoxShape.circle,
        ),

        child: Icon(
          Icons.close_rounded,

          color:
          Colors.white,

          size:
          compact ? 20 : 24,
        ),
      );
    }

    // Not selected
    return Container(
      width: size,
      height: size,

      decoration:
      BoxDecoration(
        color:
        Colors.white,

        shape:
        BoxShape.circle,

        border:
        Border.all(
          color:
          const Color(
            0xFFA7D1FA,
          ),

          width:
          compact ? 2 : 2.5,
        ),
      ),
    );
  }

  // ============================================================
  // ANSWER FONT SIZE
  // ============================================================

  double _getAnswerFontSize(
      String text,
      bool compact,
      ) {
    if (compact) {
      if (text.length > 38) {
        return 12.5;
      }

      if (text.length > 26) {
        return 13.5;
      }

      return 15;
    }

    if (text.length > 38) {
      return 14;
    }

    if (text.length > 26) {
      return 15;
    }

    return 17;
  }

  // ============================================================
  // ANSWER OPTION
  // ============================================================

  Widget _buildAnswerOption({
    required String letter,
    required String text,
    required String correctAnswer,
    required bool compact,
  }) {
    // CHANGED:
    // Previous 38 / 48
    final double circleSize =
    compact ? 32 : 39;

    return GestureDetector(
      onTap: () {
        _selectAnswer(letter);
      },

      behavior:
      HitTestBehavior.opaque,

      child: AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 250,
        ),

        width:
        double.infinity,

        // CHANGED:
        // Smaller internal spacing
        padding:
        EdgeInsets.symmetric(
          horizontal:
          compact ? 8 : 10,

          vertical:
          compact ? 3 : 5,
        ),

        decoration:
        BoxDecoration(
          color:
          _getOptionBackground(
            letter,
            correctAnswer,
          ),

          // Smaller rounded corner
          borderRadius:
          BorderRadius.circular(
            compact ? 13 : 16,
          ),

          border:
          Border.all(
            color:
            _getOptionBorder(
              letter,
              correctAnswer,
            ),

            width: 2,
          ),
        ),

        child: Row(
          children: [
            // ============================================
            // A / B / C / D CIRCLE
            // ============================================

            Container(
              width:
              circleSize,

              height:
              circleSize,

              alignment:
              Alignment.center,

              decoration:
              BoxDecoration(
                color:
                _getLetterCircleColor(
                  letter,
                  correctAnswer,
                ),

                shape:
                BoxShape.circle,

                border:
                Border.all(
                  color:
                  _answerLocked &&
                      letter ==
                          correctAnswer
                      ? Colors.white
                      : Colors
                      .transparent,

                  width: 2,
                ),
              ),

              child: Text(
                letter,

                style:
                TextStyle(
                  color:
                  Colors.white,

                  fontSize:
                  compact
                      ? 16
                      : 19,

                  fontWeight:
                  FontWeight
                      .w900,
                ),
              ),
            ),

            SizedBox(
              width:
              compact ? 9 : 12,
            ),

            // ============================================
            // ANSWER TEXT
            // ============================================

            Expanded(
              child: Text(
                text,

                maxLines: 2,

                overflow:
                TextOverflow
                    .ellipsis,

                style:
                TextStyle(
                  color:
                  _getOptionTextColor(
                    letter,
                    correctAnswer,
                  ),

                  fontSize:
                  _getAnswerFontSize(
                    text,
                    compact,
                  ),

                  fontWeight:
                  FontWeight
                      .w800,

                  height:
                  1.08,
                ),
              ),
            ),

            SizedBox(
              width:
              compact ? 5 : 8,
            ),

            // ============================================
            // RIGHT SIDE CIRCLE / TICK / X
            // ============================================

            _buildRightAnswerIcon(
              letter,
              correctAnswer,
              compact,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TIMER
  // ============================================================

  Widget _buildTimer({
    required double size,
  }) {
    return SizedBox(
      width: size,
      height: size,

      child: Stack(
        alignment:
        Alignment.center,

        children: [
          // Clock PNG
          Image.asset(
            'assets/images/ky/timer_clock.png',

            width: size,
            height: size,

            fit:
            BoxFit.contain,
          ),

          // Dynamic countdown
          Padding(
            padding:
            EdgeInsets.only(
              top: size * 0.11,
            ),

            child: Text(
              '$_secondsLeft',

              style:
              TextStyle(
                fontSize:
                size * 0.28,

                fontWeight:
                FontWeight.w900,

                // Last 10 seconds = red
                color:
                _secondsLeft <= 10
                    ? const Color(
                  0xFFE92828,
                )
                    : const Color(
                  0xFF143A7C,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LOADING
  // ============================================================

  Widget _buildLoading() {
    return const Scaffold(
      backgroundColor:
      Color(
        0xFF31A9F4,
      ),

      body: Center(
        child:
        CircularProgressIndicator(
          color:
          Colors.white,
        ),
      ),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError() {
    return Scaffold(
      backgroundColor:
      const Color(
        0xFF31A9F4,
      ),

      body: SafeArea(
        child: Center(
          child: Padding(
            padding:
            const EdgeInsets.all(
              30,
            ),

            child: Column(
              mainAxisSize:
              MainAxisSize.min,

              children: [
                const Icon(
                  Icons.error_outline,

                  color:
                  Colors.white,

                  size: 70,
                ),

                const SizedBox(
                  height: 20,
                ),

                Text(
                  _errorMessage ??
                      'Unable to load quiz.',

                  textAlign:
                  TextAlign.center,

                  style:
                  const TextStyle(
                    color:
                    Colors.white,

                    fontSize: 17,

                    fontWeight:
                    FontWeight
                        .w700,
                  ),
                ),

                const SizedBox(
                  height: 25,
                ),

                ElevatedButton(
                  onPressed:
                  _loadQuizQuestions,

                  child:
                  const Text(
                    'Retry',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoading();
    }

    if (_errorMessage != null ||
        _quizQuestions.isEmpty) {
      return _buildError();
    }

    final Map<String, dynamic>
    currentQuestion =
    _quizQuestions[
    _currentQuestionIndex];

    final String correctAnswer =
    currentQuestion[
    'correct_answer']
        .toString()
        .trim()
        .toUpperCase();

    return Scaffold(
      body: Stack(
        fit:
        StackFit.expand,

        children: [
          // ====================================================
          // BACKGROUND
          // ====================================================

          Image.asset(
            'assets/images/ky/quiz_background.png',

            fit:
            BoxFit.cover,

            alignment:
            Alignment.center,
          ),

          // ====================================================
          // UI
          // ====================================================

          SafeArea(
            child: LayoutBuilder(
              builder: (
                  context,
                  constraints,
                  ) {
                final double screenWidth =
                    constraints.maxWidth;

                final double screenHeight =
                    constraints.maxHeight;

                // ==================================================
                // RESPONSIVE SCALE
                //
                // Works with current vivo 1907,
                // final Vivo X100 Pro,
                // and other phone sizes.
                // ==================================================

                const double designWidth =
                390.0;

                const double designHeight =
                844.0;

                final double widthScale =
                    screenWidth /
                        designWidth;

                final double heightScale =
                    screenHeight /
                        designHeight;

                final double scale =
                (widthScale <
                    heightScale
                    ? widthScale
                    : heightScale)
                    .clamp(
                  0.78,
                  1.15,
                );

                double s(
                    double value,
                    ) {
                  return value *
                      scale;
                }

                // ==================================================
                // PHONE SIZE
                // ==================================================

                final bool compact =
                    screenHeight < 760;

                // ==================================================
                // RESPONSIVE POSITION VALUES
                // ==================================================

                final double logoHeight =
                compact
                    ? s(105)
                    : s(130);

                // Tiger is moved slightly upward and made a little larger
                // so both paws are fully visible above the question banner.
                final double tigerHeight =
                compact
                    ? s(118)
                    : s(145);

                final double tigerTop =
                compact
                    ? s(119)
                    : s(140);

                // ==================================================
                // QUESTION CARD SIZE
                //
                // Smaller card = more breathing room below.
                // This also gives the timer more visual importance.
                // ==================================================

                final double cardTop =
                compact
                    ? s(240)
                    : s(278);

                final double cardBottom =
                compact
                    ? s(142)
                    : s(160);

                final double cardSide =
                compact
                    ? s(28)
                    : s(32);

                // Bigger countdown clock.
                final double timerSize =
                compact
                    ? s(138)
                    : s(158);

                return Stack(
                  clipBehavior:
                  Clip.none,

                  children: [
                    // ==========================================
                    // BACK + RULE BUTTON
                    // ==========================================

                    Positioned(
                      top: s(8),
                      left: s(24),

                      child: Row(
                        children: [
                          // ==============================
                          // BACK BUTTON
                          // ==============================

                          GestureDetector(
                            onTap: _showQuitConfirmation,

                            child:
                            Container(
                              width:
                              compact
                                  ? s(46)
                                  : s(52),

                              height:
                              compact
                                  ? s(46)
                                  : s(52),

                              decoration:
                              const BoxDecoration(
                                color:
                                Colors.white,

                                shape:
                                BoxShape.circle,

                                boxShadow: [
                                  BoxShadow(
                                    color:
                                    Color(
                                      0x33000000,
                                    ),

                                    blurRadius:
                                    7,

                                    offset:
                                    Offset(
                                      0,
                                      4,
                                    ),
                                  ),
                                ],
                              ),

                              child: Icon(
                                Icons
                                    .arrow_back_rounded,

                                color:
                                const Color(
                                  0xFF0868DE,
                                ),

                                size:
                                compact
                                    ? s(29)
                                    : s(34),
                              ),
                            ),
                          ),

                          SizedBox(
                            width: s(3),
                          ),

                          // ==============================
                          // RULE BUTTON
                          // ==============================

                          GestureDetector(
                            onTap:
                            _showRules,

                            child:
                            Image.asset(
                              'assets/images/ky/rule_icon.png',

                              width:
                              compact
                                  ? s(78)
                                  : s(86),

                              height:
                              compact
                                  ? s(78)
                                  : s(86),

                              fit:
                              BoxFit
                                  .contain,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ==========================================
                    // QUIZ CLASS LOGO
                    // ==========================================

                    Positioned(
                      top:
                      compact
                          ? s(22)
                          : s(26),

                      left:
                      screenWidth *
                          0.30,

                      right:
                      screenWidth *
                          0.08,

                      child: Image.asset(
                        'assets/images/ky/quiz_class_logo.png',

                        height:
                        logoHeight,

                        fit:
                        BoxFit.contain,
                      ),
                    ),

                    // ==========================================
                    // TIGER
                    // ==========================================

                    Positioned(
                      top: tigerTop,

                      left:
                      screenWidth *
                          0.23,

                      right:
                      screenWidth *
                          0.23,

                      child: Image.asset(
                        'assets/images/ky/quiz_tiger.png',

                        height:
                        tigerHeight,

                        fit:
                        BoxFit.contain,
                      ),
                    ),

                    // ==========================================
                    // QUESTION CARD
                    // WHOLE AREA IS SMALLER
                    // ==========================================

                    Positioned(
                      top: cardTop,

                      left: cardSide,

                      right: cardSide,

                      bottom:
                      cardBottom,

                      child: Container(
                        decoration:
                        BoxDecoration(
                          color:
                          const Color(
                            0xFFFFFEF8,
                          ),

                          borderRadius:
                          BorderRadius
                              .circular(
                            compact
                                ? s(24)
                                : s(28),
                          ),

                          border:
                          Border.all(
                            color:
                            const Color(
                              0xFF0870DF,
                            ),

                            width:
                            s(3.5),
                          ),

                          boxShadow:
                          const [
                            BoxShadow(
                              color:
                              Color(
                                0x33000000,
                              ),

                              blurRadius:
                              10,

                              offset:
                              Offset(
                                0,
                                7,
                              ),
                            ),
                          ],
                        ),

                        child: Stack(
                          clipBehavior:
                          Clip.none,

                          children: [
                            // ==================================
                            // QUESTION X OF 10 BANNER
                            // ==================================

                            Positioned(
                              top:
                              compact
                                  ? s(-23)
                                  : s(-26),

                              left:
                              compact
                                  ? s(48)
                                  : s(55),

                              right:
                              compact
                                  ? s(48)
                                  : s(55),

                              child:
                              Container(
                                height:
                                compact
                                    ? s(47)
                                    : s(54),

                                padding:
                                EdgeInsets.symmetric(
                                  horizontal:
                                  s(12),
                                ),

                                alignment:
                                Alignment.center,

                                decoration:
                                BoxDecoration(
                                  gradient:
                                  const LinearGradient(
                                    colors: [
                                      Color(
                                        0xFF1489F9,
                                      ),
                                      Color(
                                        0xFF0055C9,
                                      ),
                                    ],
                                  ),

                                  borderRadius:
                                  BorderRadius.circular(
                                    s(13),
                                  ),

                                  boxShadow:
                                  const [
                                    BoxShadow(
                                      color:
                                      Color(
                                        0x33000000,
                                      ),

                                      blurRadius:
                                      5,

                                      offset:
                                      Offset(
                                        0,
                                        4,
                                      ),
                                    ),
                                  ],
                                ),

                                child:
                                FittedBox(
                                  fit:
                                  BoxFit.scaleDown,

                                  child:
                                  Text(
                                    'Question ${_currentQuestionIndex + 1} of ${_quizQuestions.length}',

                                    maxLines:
                                    1,

                                    style:
                                    TextStyle(
                                      color:
                                      Colors.white,

                                      fontSize:
                                      compact
                                          ? s(20)
                                          : s(23),

                                      fontWeight:
                                      FontWeight
                                          .w900,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // ==================================
                            // QUESTION + ANSWERS CONTENT
                            // ==================================

                            Padding(
                              padding:
                              EdgeInsets.fromLTRB(
                                compact
                                    ? s(13)
                                    : s(17),

                                compact
                                    ? s(34)
                                    : s(40),

                                compact
                                    ? s(13)
                                    : s(17),

                                compact
                                    ? s(8)
                                    : s(10),
                              ),

                              child: Column(
                                children: [
                                  // ============================
                                  // QUESTION
                                  // ============================

                                  _buildQuestionText(
                                    currentQuestion[
                                    'question']
                                        .toString(),

                                    compact,
                                  ),

                                  SizedBox(
                                    height:
                                    compact
                                        ? s(2)
                                        : s(5),
                                  ),

                                  // ============================
                                  // DIVIDER
                                  // ============================

                                  Row(
                                    children: [
                                      const Expanded(
                                        child:
                                        Divider(
                                          color:
                                          Color(
                                            0xFFA7D1FA,
                                          ),

                                          thickness:
                                          2,
                                        ),
                                      ),

                                      Padding(
                                        padding:
                                        EdgeInsets.symmetric(
                                          horizontal:
                                          s(8),
                                        ),

                                        child:
                                        Icon(
                                          Icons
                                              .star_rounded,

                                          color:
                                          const Color(
                                            0xFFFFB900,
                                          ),

                                          size:
                                          compact
                                              ? s(18)
                                              : s(21),
                                        ),
                                      ),

                                      const Expanded(
                                        child:
                                        Divider(
                                          color:
                                          Color(
                                            0xFFA7D1FA,
                                          ),

                                          thickness:
                                          2,
                                        ),
                                      ),
                                    ],
                                  ),

                                  SizedBox(
                                    height:
                                    compact
                                        ? s(5)
                                        : s(8),
                                  ),

                                  // ============================
                                  // ANSWERS
                                  //
                                  // 4 answer boxes automatically
                                  // share the smaller space.
                                  // ============================

                                  Expanded(
                                    child: Column(
                                      children: [
                                        // ======================
                                        // A
                                        // ======================

                                        Expanded(
                                          child:
                                          _buildAnswerOption(
                                            letter:
                                            'A',

                                            text:
                                            _getOptionText(
                                              currentQuestion,
                                              'A',
                                            ),

                                            correctAnswer:
                                            correctAnswer,

                                            compact:
                                            compact,
                                          ),
                                        ),

                                        SizedBox(
                                          height:
                                          compact
                                              ? s(5)
                                              : s(7),
                                        ),

                                        // ======================
                                        // B
                                        // ======================

                                        Expanded(
                                          child:
                                          _buildAnswerOption(
                                            letter:
                                            'B',

                                            text:
                                            _getOptionText(
                                              currentQuestion,
                                              'B',
                                            ),

                                            correctAnswer:
                                            correctAnswer,

                                            compact:
                                            compact,
                                          ),
                                        ),

                                        SizedBox(
                                          height:
                                          compact
                                              ? s(5)
                                              : s(7),
                                        ),

                                        // ======================
                                        // C
                                        // ======================

                                        Expanded(
                                          child:
                                          _buildAnswerOption(
                                            letter:
                                            'C',

                                            text:
                                            _getOptionText(
                                              currentQuestion,
                                              'C',
                                            ),

                                            correctAnswer:
                                            correctAnswer,

                                            compact:
                                            compact,
                                          ),
                                        ),

                                        SizedBox(
                                          height:
                                          compact
                                              ? s(5)
                                              : s(7),
                                        ),

                                        // ======================
                                        // D
                                        // ======================

                                        Expanded(
                                          child:
                                          _buildAnswerOption(
                                            letter:
                                            'D',

                                            text:
                                            _getOptionText(
                                              currentQuestion,
                                              'D',
                                            ),

                                            correctAnswer:
                                            correctAnswer,

                                            compact:
                                            compact,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ==========================================
                    // TIMER
                    // ==========================================

                    Positioned(
                      right:
                      compact
                          ? s(18)
                          : s(24),

                      bottom:
                      compact
                          ? s(8)
                          : s(14),

                      child:
                      _buildTimer(
                        size:
                        timerSize,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
