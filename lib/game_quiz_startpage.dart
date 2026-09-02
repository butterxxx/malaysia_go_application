import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'quiz_question_page.dart';

// ============================================================
// TEMP MAIN
// 让你可以直接 run game_quiz_startpage.dart
// ============================================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://cwxwhuyirayqvryakpow.supabase.co',
    anonKey: 'sb_publishable_gUtDXaF8CqkPc8MuWFisQQ_Wampo9So',
  );

  runApp(const QuizStartTestApp());
}

// ============================================================
// TEST APP
// ============================================================
class QuizStartTestApp extends StatelessWidget {
  const QuizStartTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameQuizStartPage(),
    );
  }
}

// ============================================================
// QUIZ START PAGE
// ============================================================
class GameQuizStartPage extends StatelessWidget {
  const GameQuizStartPage({super.key});

  // ============================================================
  // SHOW QUIZ RULES POPUP
  // ============================================================
  void _showRules(BuildContext context) {
    showDialog(
      context: context,

      // Popup 出现时，后面的页面变暗
      barrierColor: Colors.black.withValues(alpha: 0.72),

      // 不允许点击外面关闭
      // 用户必须点击右上角 X
      barrierDismissible: false,

      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,

          // 控制 popup 距离手机边缘的距离
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),

          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // ==================================================
                  // COMPLETE RULES POPUP PNG
                  // ==================================================
                  Image.asset(
                    'assets/images/ky/quiz_rules_popup.png',
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),

                  // ==================================================
                  // INVISIBLE CLOSE BUTTON
                  // 放在图片右上角 X 的位置
                  // ==================================================
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(dialogContext).pop();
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
              );
            },
          ),
        );
      },
    );
  }

  // ============================================================
  // START QUIZ
  // ============================================================
  void _startQuiz(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const QuizQuestionPage(),
      ),
    );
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
              'assets/images/ky/quiz_start_background.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),

          // ======================================================
          // BUTTON LAYER
          // ======================================================
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double screenWidth = constraints.maxWidth;
                final double screenHeight = constraints.maxHeight;

                return Stack(
                  children: [
                    // ==================================================
                    // RULE ICON - TOP LEFT
                    // ==================================================
                    Positioned(
                      top: screenHeight * 0.012,
                      left: screenWidth * 0.025,
                      child: GestureDetector(
                        onTap: () {
                          _showRules(context);
                        },
                        behavior: HitTestBehavior.translucent,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Image.asset(
                            'assets/images/ky/rule_icon.png',

                            // 放大 rule icon
                            width: screenWidth * 0.18,
                            height: screenWidth * 0.18,

                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // POINT AREA
                    // ==================================================
                    // 暂时不放积分
                    //
                    // 等 database point process 做好后，
                    // 再从 database retrieve current user points
                    // 放在右上角。
                    // ==================================================

                    // ==================================================
                    // START QUIZ BUTTON
                    // ==================================================
                    Positioned(
                      left: screenWidth * 0.10,
                      right: screenWidth * 0.10,

                      // 已经往上移
                      bottom: screenHeight * 0.055,

                      child: GestureDetector(
                        onTap: () {
                          _startQuiz(context);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Image.asset(
                          'assets/images/ky/start_button.png',
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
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