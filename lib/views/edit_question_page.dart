import 'package:flutter/material.dart';

import '../controllers/travel_qna_controller.dart';
import '../models/travel_qna_model.dart';

class EditQuestionPage
    extends StatefulWidget {
  final TravelQuestion question;

  const EditQuestionPage({
    super.key,
    required this.question,
  });

  @override
  State<EditQuestionPage>
  createState() =>
      _EditQuestionPageState();
}

class _EditQuestionPageState
    extends State<EditQuestionPage> {
  final TravelQnaController controller =
  TravelQnaController();

  late final TextEditingController
  questionController;
  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  bool saving = false;

  @override
  void initState() {
    super.initState();

    questionController =
        TextEditingController(
          text:
          widget.question.content,
        );
  }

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
      backgroundColor:
      Colors.white,

      body: SafeArea(
        child:
        SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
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
              // HEADER
              // =====================================================

              _header(),

              const SizedBox(
                height: 24,
              ),

              // =====================================================
              // TIGER
              // =====================================================

              Center(
                child: Image.asset(
                  'assets/images/glossy_tiger_explorer_mascot.png',

                  width: 90,
                  height: 90,
                  fit: BoxFit.contain,
                ),
              ),

              const SizedBox(
                height: 18,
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
                        'When you update the question, Malaysia GO will automatically detect the category or categories again.',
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

                minLines: 7,
                maxLines: 12,
                maxLength: 500,

                keyboardType:
                TextInputType
                    .multiline,

                decoration:
                _inputDecoration()
                    .copyWith(
                  hintText:
                  'Enter your travel question...',
                ),
              ),

              const SizedBox(
                height: 22,
              ),

              // =====================================================
              // UPDATE
              // =====================================================

              SizedBox(
                width:
                double.infinity,

                height: 52,

                child:
                ElevatedButton(
                  onPressed:
                  saving
                      ? null
                      : _save,

                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    primaryBlue,

                    foregroundColor:
                    Colors.white,

                    disabledBackgroundColor:
                    const Color(
                      0xFFB5CEF3,
                    ),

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

                  child: saving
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
                    'Update Question',

                    style:
                    TextStyle(
                      fontSize: 14,
                      fontWeight:
                      FontWeight
                          .w700,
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
            'Edit Question',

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

      fillColor:
      const Color(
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
  // SAVE
  // =========================================================

  Future<void> _save() async {
    if (questionController.text
        .trim()
        .isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content: Text(
            'Question cannot be empty.',
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );

      return;
    }

    setState(() {
      saving = true;
    });

    try {
      await controller
          .updateQuestion(
        questionId:
        widget.question
            .questionId,

        content:
        questionController
            .text,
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
        saving = false;
      });
    }
  }
}