import 'package:flutter/material.dart';

import '../controllers/travel_qna_controller.dart';

class AskQuestionPage extends StatefulWidget {
  const AskQuestionPage({
    super.key,
  });

  @override
  State<AskQuestionPage> createState() =>
      _AskQuestionPageState();
}

class _AskQuestionPageState extends State<AskQuestionPage> {
  final TravelQnaController controller =
  TravelQnaController();

  final TextEditingController questionController =
  TextEditingController();

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);
  bool submitting = false;

  @override
  void dispose() {
    questionController.dispose();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            18,
            14,
            18,
            28,
          ),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              // =====================================================
              // TOP BAR
              // =====================================================

              _header(),

              const SizedBox(
                height: 22,
              ),

              // =====================================================
              // TIGER
              // =====================================================

              Center(
                child: Image.asset(
                  'assets/images/glossy_tiger_explorer_mascot.png',
                  width: 100,
                  height: 100,
                  fit: BoxFit.contain,
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              const Center(
                child: Text(
                  'What would you like to ask?',
                  style: TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(
                height: 24,
              ),

              // =====================================================
              // AUTO CATEGORY NOTE
              // =====================================================

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F8FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFDCE8FB),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: primaryBlue,
                      size: 19,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Just enter your question. Malaysia GO will automatically detect the most relevant category or categories.',
                        style: TextStyle(
                          color: grey,
                          fontSize: 11.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 18,
              ),

              // =====================================================
              // QUESTION
              // =====================================================

              const Text(
                'Your Question',
                style: TextStyle(
                  color: navy,
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              TextField(
                controller:
                questionController,

                minLines: 6,
                maxLines: 12,
                maxLength: 500,

                keyboardType:
                TextInputType.multiline,

                decoration:
                _inputDecoration()
                    .copyWith(
                  hintText:
                  'Enter your travel question. Categories will be detected automatically...',
                ),
              ),

              const SizedBox(
                height: 22,
              ),

              // =====================================================
              // PUBLISH
              // =====================================================

              SizedBox(
                width:
                double.infinity,
                height: 54,

                child:
                ElevatedButton.icon(
                  onPressed:
                  submitting
                      ? null
                      : _submit,

                  icon: submitting
                      ? const SizedBox
                      .shrink()
                      : const Icon(
                    Icons
                        .send_rounded,
                  ),

                  label: submitting
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Text(
                    'Publish Question',
                    style:
                    TextStyle(
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),

                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    primaryBlue,
                    foregroundColor:
                    Colors.white,

                    elevation: 0,

                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        16,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HEADER - SAME PATTERN AS PROFILE PAGE
  // =========================================================

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,

          decoration:
          BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,

            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withValues(
                  alpha: 0.07,
                ),
                blurRadius: 10,
                offset:
                const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),

          child: IconButton(
            onPressed: () {
              Navigator.maybePop(
                context,
              );
            },

            icon: const Icon(
              Icons
                  .arrow_back_rounded,
              color: deepBlue,
            ),
          ),
        ),

        const Expanded(
          child: Text(
            'Ask a Question',
            textAlign:
            TextAlign.center,

            style: TextStyle(
              color: navy,
              fontSize: 21,
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ),

        const SizedBox(
          width: 46,
        ),
      ],
    );
  }

  // =========================================================
  // INPUT DECORATION
  // =========================================================

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,

      fillColor: const Color(
        0xFFF8FAFD,
      ),

      hintStyle:
      const TextStyle(
        color: Color(
          0xFF9BA4B8,
        ),
        fontSize: 12,
      ),

      border:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color: Color(
            0xFFE4EAF3,
          ),
        ),
      ),

      enabledBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color: Color(
            0xFFE4EAF3,
          ),
        ),
      ),

      focusedBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color: primaryBlue,
          width: 1.4,
        ),
      ),
    );
  }

  // =========================================================
  // SUBMIT
  // =========================================================

  Future<void> _submit() async {
    setState(() {
      submitting = true;
    });

    try {
      await controller
          .createQuestion(
        content:
        questionController.text,
      );

      if (!mounted) return;

      Navigator.pop(
        context,
        true,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            e
                .toString()
                .replaceFirst(
              'Exception: ',
              '',
            ),
          ),
          behavior:
          SnackBarBehavior
              .floating,
        ),
      );
    } finally {
      if (!mounted) return;

      setState(() {
        submitting = false;
      });
    }
  }
}