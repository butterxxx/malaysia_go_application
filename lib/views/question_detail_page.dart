import 'package:flutter/material.dart';

import '../controllers/travel_qna_controller.dart';
import '../models/travel_qna_model.dart';
import 'edit_question_page.dart';

class QuestionDetailPage
    extends StatefulWidget {
  final String questionId;

  const QuestionDetailPage({
    super.key,
    required this.questionId,
  });

  @override
  State<QuestionDetailPage>
  createState() =>
      _QuestionDetailPageState();
}

class _QuestionDetailPageState
    extends State<QuestionDetailPage> {
  final TravelQnaController controller =
  TravelQnaController();

  final TextEditingController
  answerController =
  TextEditingController();

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  late Future<TravelQuestion>
  questionFuture;

  late Future<List<TravelAnswer>>
  answersFuture;

  late Future<TravelAiAnswer?>
  aiAnswerFuture;

  bool submitting = false;

  @override
  void initState() {
    super.initState();

    _reload();
  }

  @override
  void dispose() {
    answerController.dispose();

    super.dispose();
  }

  // =========================================================
  // RELOAD
  // =========================================================

  void _reload() {
    questionFuture =
        controller.getQuestionById(
          widget.questionId,
        );

    answersFuture =
        controller.getAnswers(
          widget.questionId,
        );

    aiAnswerFuture =
        controller.getAiAnswer(
          widget.questionId,
        );
  }

  Future<void> _refresh() async {
    setState(() {
      _reload();
    });

    await Future.wait([
      questionFuture,
      answersFuture,
      aiAnswerFuture,
    ]);
  }

  Future<void> _editAnswer(
      TravelAnswer answer,
      ) async {
    final TextEditingController editController =
    TextEditingController(
      text: answer.content,
    );

    final bool? updated =
    await showDialog<bool>(
      context: context,

      builder: (
          BuildContext dialogContext,
          ) {
        bool saving = false;

        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
            return AlertDialog(
              backgroundColor: Colors.white,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  22,
                ),
              ),

              title: const Text(
                'Edit Answer',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w800,
                ),
              ),

              content: TextField(
                controller: editController,

                minLines: 4,
                maxLines: 8,
                maxLength: 1000,

                keyboardType:
                TextInputType.multiline,

                decoration: InputDecoration(
                  hintText:
                  'Edit your answer...',

                  filled: true,

                  fillColor: const Color(
                    0xFFF8FAFD,
                  ),

                  border: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),

                    borderSide:
                    const BorderSide(
                      color: Color(
                        0xFFE5EAF2,
                      ),
                    ),
                  ),

                  enabledBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),

                    borderSide:
                    const BorderSide(
                      color: Color(
                        0xFFE5EAF2,
                      ),
                    ),
                  ),

                  focusedBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),

                    borderSide:
                    const BorderSide(
                      color: primaryBlue,
                    ),
                  ),
                ),
              ),

              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () {
                    Navigator.pop(
                      dialogContext,
                      false,
                    );
                  },

                  child: const Text(
                    'Cancel',
                  ),
                ),

                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                    final String newContent =
                    editController
                        .text
                        .trim();

                    if (newContent.isEmpty) {
                      ScaffoldMessenger.of(
                        dialogContext,
                      ).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Answer cannot be empty.',
                          ),
                        ),
                      );

                      return;
                    }

                    setDialogState(
                          () {
                        saving = true;
                      },
                    );

                    try {
                      await controller
                          .updateAnswer(
                        answerId:
                        answer.answerId,

                        content:
                        newContent,
                      );

                      if (!dialogContext
                          .mounted) {
                        return;
                      }

                      Navigator.pop(
                        dialogContext,
                        true,
                      );
                    } catch (e) {
                      if (!dialogContext
                          .mounted) {
                        return;
                      }

                      setDialogState(
                            () {
                          saving = false;
                        },
                      );

                      ScaffoldMessenger.of(
                        dialogContext,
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
                        ),
                      );
                    }
                  },

                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    primaryBlue,

                    foregroundColor:
                    Colors.white,
                  ),

                  child: saving
                      ? const SizedBox(
                    width: 17,
                    height: 17,

                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Text(
                    'Update',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    // =========================================================
    // IMPORTANT:
    // Do NOT dispose immediately after Navigator.pop().
    // Wait until the dialog widget has been removed.
    // =========================================================

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) {
        editController.dispose();
      },
    );

    if (updated == true) {
      await _refresh();
    }
  }

  Future<void> _confirmDeleteAnswer(
      String answerId,
      ) async {
    final bool? confirmed =
    await showDialog<bool>(
      context: context,

      builder: (
          BuildContext dialogContext,
          ) {
        return AlertDialog(
          backgroundColor:
          Colors.white,

          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              22,
            ),
          ),

          title:
          const Text(
            'Delete Answer?',

            style:
            TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),

          content:
          const Text(
            'Are you sure you want to delete this answer?',

            style:
            TextStyle(
              color: grey,
              height: 1.4,
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child:
              const Text(
                'Cancel',
              ),
            ),

            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFFD64545,
                ),

                foregroundColor:
                Colors.white,
              ),

              child:
              const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await controller
          .deleteAnswer(
        answerId,
      );

      await _refresh();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            e.toString(),
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,

      body: SafeArea(
        child:
        RefreshIndicator(
          color:
          primaryBlue,

          onRefresh:
          _refresh,

          child:
          SingleChildScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),

            padding:
            const EdgeInsets.fromLTRB(
              16,
              14,
              16,
              28,
            ),

            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,

              children: [
                // =================================================
                // HEADER
                // =================================================

                _header(),

                const SizedBox(
                  height: 18,
                ),

                // =================================================
                // QUESTION
                // =================================================

                FutureBuilder<
                    TravelQuestion>(
                  future:
                  questionFuture,

                  builder:
                      (
                      context,
                      snapshot,
                      ) {
                    if (snapshot
                        .connectionState ==
                        ConnectionState
                            .waiting) {
                      return const Center(
                        child:
                        Padding(
                          padding:
                          EdgeInsets.all(
                            30,
                          ),
                          child:
                          CircularProgressIndicator(
                            color:
                            primaryBlue,
                          ),
                        ),
                      );
                    }

                    if (snapshot
                        .hasError) {
                      return Center(
                        child: Text(
                          '${snapshot.error}',
                          style:
                          const TextStyle(
                            color:
                            grey,
                          ),
                        ),
                      );
                    }

                    if (!snapshot
                        .hasData) {
                      return const SizedBox
                          .shrink();
                    }

                    return _questionSection(
                      snapshot.data!,
                    );
                  },
                ),

                const SizedBox(
                  height: 20,
                ),

                // =================================================
                // AI GENERATED ANSWER
                // =================================================

                FutureBuilder<TravelAiAnswer?>(
                  future: aiAnswerFuture,

                  builder: (
                      context,
                      snapshot,
                      ) {
                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          child: CircularProgressIndicator(
                            color: primaryBlue,
                          ),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return const SizedBox.shrink();
                    }

                    final TravelAiAnswer? aiAnswer =
                        snapshot.data;

                    if (aiAnswer == null) {
                      return const SizedBox.shrink();
                    }

                    return _aiAnswerCard(
                      aiAnswer,
                    );
                  },
                ),

                const SizedBox(
                  height: 20,
                ),

                // =================================================
                // HUMAN ANSWERS
                // =================================================

                FutureBuilder<
                    List<TravelAnswer>>(
                  future:
                  answersFuture,

                  builder:
                      (
                      context,
                      snapshot,
                      ) {
                    if (snapshot
                        .connectionState ==
                        ConnectionState
                            .waiting) {
                      return const Center(
                        child:
                        CircularProgressIndicator(
                          color:
                          primaryBlue,
                        ),
                      );
                    }

                    if (snapshot
                        .hasError) {
                      return Center(
                        child: Text(
                          '${snapshot.error}',
                          style:
                          const TextStyle(
                            color:
                            grey,
                          ),
                        ),
                      );
                    }

                    final answers =
                        snapshot.data ??
                            [];

                    return Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,

                      children: [
                        Text(
                          '${answers.length} '
                              '${answers.length == 1 ? 'Answer' : 'Answers'}',

                          style:
                          const TextStyle(
                            color:
                            navy,

                            fontSize:
                            17,

                            fontWeight:
                            FontWeight
                                .w800,
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        if (answers
                            .isEmpty)
                          _noAnswers(),

                        ...answers.map(
                          _answerCard,
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(
                  height: 22,
                ),

                // =================================================
                // ANSWER AREA
                // OWNER CANNOT ANSWER OWN QUESTION
                // =================================================

                FutureBuilder<
                    TravelQuestion>(
                  future:
                  questionFuture,

                  builder:
                      (
                      context,
                      snapshot,
                      ) {
                    if (!snapshot
                        .hasData) {
                      return const SizedBox
                          .shrink();
                    }

                    final question =
                    snapshot.data!;

                    final bool isOwner =
                        controller
                            .currentUserId ==
                            question.userId;

                    final bool isResolved =
                        question.status == 'resolved';

                    if (isOwner) {
                      return _ownerQuestionNotice();
                    }

                    if (isResolved) {
                      return _resolvedQuestionNotice();
                    }

                    return _answerInput();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // SAME AS PROFILE PAGE
  // =========================================================

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,

          decoration:
          BoxDecoration(
            color:
            Colors.white,

            shape:
            BoxShape.circle,

            boxShadow: [
              BoxShadow(
                color:
                Colors.black
                    .withValues(
                  alpha:
                  0.07,
                ),

                blurRadius:
                10,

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

            icon:
            const Icon(
              Icons
                  .arrow_back_rounded,

              color:
              deepBlue,
            ),
          ),
        ),

        const Expanded(
          child: Text(
            'Question',

            textAlign:
            TextAlign.center,

            style:
            TextStyle(
              color:
              navy,

              fontSize:
              21,

              fontWeight:
              FontWeight
                  .w800,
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
  // QUESTION SECTION
  // =========================================================

  Widget _questionSection(
      TravelQuestion question,
      ) {
    final bool mine =
        controller.currentUserId ==
            question.userId;

    final bool hasAvatar =
        question.avatarUrl !=
            null &&
            question.avatarUrl!
                .isNotEmpty;

    return Container(
      padding:
      const EdgeInsets.all(
        16,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF8FAFE,
        ),

        borderRadius:
        BorderRadius.circular(
          22,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFE5EBF4,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,

        children: [
          Row(
            children: [
              CircleAvatar(
                radius:
                21,

                backgroundColor:
                const Color(
                  0xFFEAF3FF,
                ),

                backgroundImage:
                hasAvatar
                    ? NetworkImage(
                  question
                      .avatarUrl!,
                )
                    : const AssetImage(
                  'assets/images/glossy_tiger_explorer_mascot.png',
                ) as ImageProvider,
              ),

              const SizedBox(
                width:
                10,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,

                  children: [
                    Text(
                      question.fullName ??
                          'Tourist',

                      style:
                      const TextStyle(
                        color:
                        navy,

                        fontSize:
                        13,

                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),

                    const SizedBox(
                      height: 2,
                    ),

                    Text(
                      _formatFullDate(
                        question
                            .createdAt,
                      ),

                      style:
                      const TextStyle(
                        color:
                        grey,

                        fontSize:
                        9,
                      ),
                    ),
                  ],
                ),
              ),

              // =================================================
              // OWNER ACTION MENU
              // =================================================

              if (mine)
                PopupMenuButton<String>(
                  icon:
                  const Icon(
                    Icons
                        .more_horiz_rounded,

                    color:
                    navy,
                  ),

                  onSelected:
                      (value) async {
                    if (value ==
                        'edit') {
                      final changed =
                      await Navigator
                          .push<bool>(
                        context,

                        MaterialPageRoute(
                          builder: (_) =>
                              EditQuestionPage(
                                question:
                                question,
                              ),
                        ),
                      );

                      if (!mounted) {
                        return;
                      }

                      if (changed ==
                          true) {
                        await _refresh();
                      }
                    }

                    if (value ==
                        'resolve') {
                      await controller
                          .updateQuestionStatus(
                        questionId:
                        question
                            .questionId,

                        status:
                        question.status ==
                            'resolved'
                            ? 'open'
                            : 'resolved',
                      );

                      await _refresh();
                    }

                    if (value ==
                        'delete') {
                      await _confirmDelete(
                        question
                            .questionId,
                      );
                    }
                  },

                  itemBuilder:
                      (_) => [
                    // ===============================================
                    // EDIT ONLY WHEN QUESTION IS NOT RESOLVED
                    // ===============================================

                    if (question.status !=
                        'resolved')
                      const PopupMenuItem<
                          String>(
                        value:
                        'edit',

                        child:
                        Row(
                          children: [
                            Icon(
                              Icons
                                  .edit_outlined,
                              size:
                              19,
                            ),

                            SizedBox(
                              width:
                              9,
                            ),

                            Text(
                              'Edit Question',
                            ),
                          ],
                        ),
                      ),

                    // ===============================================
                    // RESOLVE / REOPEN
                    // ===============================================

                    PopupMenuItem<
                        String>(
                      value:
                      'resolve',

                      child:
                      Row(
                        children: [
                          Icon(
                            question.status ==
                                'resolved'
                                ? Icons
                                .lock_open_rounded
                                : Icons
                                .check_circle_outline_rounded,

                            size:
                            19,
                          ),

                          const SizedBox(
                            width:
                            9,
                          ),

                          Text(
                            question.status ==
                                'resolved'
                                ? 'Reopen Question'
                                : 'Mark as Resolved',
                          ),
                        ],
                      ),
                    ),

                    // ===============================================
                    // DELETE
                    // ===============================================

                    const PopupMenuItem<
                        String>(
                      value:
                      'delete',

                      child:
                      Row(
                        children: [
                          Icon(
                            Icons
                                .delete_outline_rounded,

                            color:
                            Colors.red,

                            size:
                            19,
                          ),

                          SizedBox(
                            width:
                            9,
                          ),

                          Text(
                            'Delete Question',

                            style:
                            TextStyle(
                              color:
                              Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(
            height:
            14,
          ),

          Text(
            question.content,

            style:
            const TextStyle(
              color:
              navy,

              fontSize:
              15,

              height:
              1.5,

              fontWeight:
              FontWeight
                  .w600,
            ),
          ),

          const SizedBox(
            height:
            14,
          ),

          Wrap(
            spacing:
            8,

            runSpacing:
            7,

            children: [
              ...question.category
                  .split(',')
                  .map(
                    (category) =>
                    category.trim(),
              )
                  .where(
                    (category) =>
                category.isNotEmpty,
              )
                  .map(
                    (category) =>
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal:
                        9,

                        vertical:
                        5,
                      ),

                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFE7F1FF,
                        ),

                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),

                      child: Text(
                        category,

                        style:
                        const TextStyle(
                          color:
                          primaryBlue,

                          fontSize:
                          9,

                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
              ),

              if (question.status ==
                  'resolved')
                Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal:
                    9,

                    vertical:
                    5,
                  ),

                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFE2F7E8,
                    ),

                    borderRadius:
                    BorderRadius
                        .circular(
                      10,
                    ),
                  ),

                  child:
                  const Text(
                    'Resolved',

                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF2DA45D,
                      ),

                      fontSize:
                      9,

                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // AI GENERATED ANSWER CARD
  // =========================================================

  Widget _aiAnswerCard(
      TravelAiAnswer aiAnswer,
      ) {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.all(
        16,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF4F8FF,
        ),

        borderRadius:
        BorderRadius.circular(
          20,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFDCE8FB,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,

                decoration:
                const BoxDecoration(
                  color:
                  Color(
                    0xFFE4F0FF,
                  ),

                  shape:
                  BoxShape.circle,
                ),

                child:
                const Icon(
                  Icons.auto_awesome_rounded,

                  color:
                  primaryBlue,

                  size: 20,
                ),
              ),

              const SizedBox(
                width: 10,
              ),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Malaysia GO AI',

                      style:
                      TextStyle(
                        color:
                        navy,

                        fontSize: 13,

                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),

                    SizedBox(
                      height: 2,
                    ),

                    Text(
                      'AI-generated travel guidance',

                      style:
                      TextStyle(
                        color:
                        grey,

                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 13,
          ),

          Text(
            aiAnswer.content,

            style:
            const TextStyle(
              color:
              Color(
                0xFF293555,
              ),

              fontSize: 12.5,

              height: 1.55,
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          const Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              Icon(
                Icons.info_outline_rounded,

                color: grey,

                size: 13,
              ),

              SizedBox(
                width: 5,
              ),

              Expanded(
                child: Text(
                  'AI-generated information may not always be accurate. '
                      'Please verify time-sensitive travel details.',

                  style:
                  TextStyle(
                    color: grey,

                    fontSize: 9,

                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // HUMAN ANSWER CARD
  // =========================================================

  Widget _answerCard(
      TravelAnswer answer,
      ) {
    final bool hasAvatar =
        answer.avatarUrl != null &&
            answer.avatarUrl!.isNotEmpty;

    final bool isMine =
        controller.currentUserId ==
            answer.userId;

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),

      padding:
      const EdgeInsets.all(
        14,
      ),

      decoration:
      BoxDecoration(
        color: Colors.white,

        borderRadius:
        BorderRadius.circular(
          18,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFE7ECF3,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,

                backgroundColor:
                const Color(
                  0xFFEAF3FF,
                ),

                backgroundImage:
                hasAvatar
                    ? NetworkImage(
                  answer.avatarUrl!,
                )
                    : const AssetImage(
                  'assets/images/glossy_tiger_explorer_mascot.png',
                ) as ImageProvider,
              ),

              const SizedBox(
                width: 8,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    Text(
                      answer.fullName ??
                          'Tourist',

                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 11,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),

                    const SizedBox(
                      height: 2,
                    ),

                    Text(
                      _formatFullDate(
                        answer.createdAt,
                      ),

                      style:
                      const TextStyle(
                        color: grey,
                        fontSize: 8.5,
                      ),
                    ),
                  ],
                ),
              ),

              // =================================================
              // OWN ANSWER MENU
              // =================================================

              if (isMine)
                PopupMenuButton<String>(
                  icon:
                  const Icon(
                    Icons.more_horiz_rounded,
                    color: navy,
                    size: 20,
                  ),

                  onSelected:
                      (value) async {
                    if (value == 'edit') {
                      await _editAnswer(
                        answer,
                      );
                    }

                    if (value == 'delete') {
                      await _confirmDeleteAnswer(
                        answer.answerId,
                      );
                    }
                  },

                  itemBuilder:
                      (_) => const [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 18,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Text(
                            'Edit Answer',
                          ),
                        ],
                      ),
                    ),

                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons
                                .delete_outline_rounded,
                            color: Colors.red,
                            size: 18,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Text(
                            'Delete Answer',
                            style:
                            TextStyle(
                              color:
                              Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(
            height: 10,
          ),

          Text(
            answer.content,

            style:
            const TextStyle(
              color:
              Color(
                0xFF293555,
              ),

              fontSize: 12,
              height: 1.5,
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          InkWell(
            onTap: () async {
              await controller
                  .toggleHelpful(
                answer.answerId,
              );

              await _refresh();
            },

            borderRadius:
            BorderRadius.circular(
              10,
            ),

            child: Padding(
              padding:
              const EdgeInsets.symmetric(
                vertical: 4,
                horizontal: 2,
              ),

              child: Row(
                mainAxisSize:
                MainAxisSize.min,

                children: [
                  Icon(
                    answer.isHelpfulByMe
                        ? Icons.favorite_rounded
                        : Icons
                        .favorite_border_rounded,

                    color:
                    answer.isHelpfulByMe
                        ? const Color(
                      0xFFFF4B65,
                    )
                        : grey,

                    size: 17,
                  ),

                  const SizedBox(
                    width: 5,
                  ),

                  Text(
                    'Helpful ${answer.helpfulCount}',

                    style:
                    TextStyle(
                      color:
                      answer.isHelpfulByMe
                          ? const Color(
                        0xFFFF4B65,
                      )
                          : grey,

                      fontSize: 10,
                      fontWeight:
                      FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NO ANSWERS
  // =========================================================

  Widget _noAnswers() {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.all(
        22,
      ),

      child: Column(
        children: [
          Image.asset(
            'assets/images/glossy_tiger_explorer_mascot.png',

            width:
            70,

            height:
            70,

            fit:
            BoxFit.contain,
          ),

          const SizedBox(
            height:
            8,
          ),

          const Text(
            'No answers yet.\nBe the first to help!',

            textAlign:
            TextAlign.center,

            style:
            TextStyle(
              color:
              grey,

              fontSize:
              11,

              height:
              1.4,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // OWNER NOTICE
  // =========================================================

  Widget _ownerQuestionNotice() {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.all(
        15,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF4F8FF,
        ),

        borderRadius:
        BorderRadius.circular(
          18,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFDCE8FB,
          ),
        ),
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Container(
            width:
            40,

            height:
            40,

            decoration:
            const BoxDecoration(
              color:
              Color(
                0xFFE4F0FF,
              ),

              shape:
              BoxShape.circle,
            ),

            child:
            const Icon(
              Icons
                  .info_outline_rounded,

              color:
              primaryBlue,

              size:
              21,
            ),
          ),

          const SizedBox(
            width:
            12,
          ),

          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,

              children: [
                Text(
                  'This is your question',

                  style:
                  TextStyle(
                    color:
                    navy,

                    fontSize:
                    12.5,

                    fontWeight:
                    FontWeight
                        .w700,
                  ),
                ),

                SizedBox(
                  height:
                  4,
                ),

                Text(
                  'Other travelers can answer your question. '
                      'You can manage it or mark it as resolved after receiving helpful answers.',

                  style:
                  TextStyle(
                    color:
                    grey,

                    fontSize:
                    10.5,

                    height:
                    1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // RESOLVED NOTICE
  // =========================================================

  Widget _resolvedQuestionNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F8F3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD5EBDD),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF2DA45D),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This question has been resolved and is no longer accepting new answers.',
              style: TextStyle(
                color: Color(0xFF52665A),
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ANSWER INPUT
  // =========================================================

  Widget _answerInput() {
    return Container(
      padding:
      const EdgeInsets.all(
        14,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF8FAFD,
        ),

        borderRadius:
        BorderRadius.circular(
          20,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFE6EBF3,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          const Text(
            'Share your answer',

            style:
            TextStyle(
              color:
              navy,

              fontSize:
              14,

              fontWeight:
              FontWeight
                  .w700,
            ),
          ),

          const SizedBox(
            height:
            9,
          ),

          TextField(
            controller:
            answerController,

            minLines:
            3,

            maxLines:
            7,

            maxLength:
            1000,

            keyboardType:
            TextInputType
                .multiline,

            decoration:
            InputDecoration(
              hintText:
              'Share your travel advice or experience...',

              hintStyle:
              const TextStyle(
                color:
                Color(
                  0xFF9BA4B8,
                ),

                fontSize:
                11.5,
              ),

              filled:
              true,

              fillColor:
              Colors.white,

              border:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  15,
                ),

                borderSide:
                const BorderSide(
                  color:
                  Color(
                    0xFFE5EAF2,
                  ),
                ),
              ),

              enabledBorder:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  15,
                ),

                borderSide:
                const BorderSide(
                  color:
                  Color(
                    0xFFE5EAF2,
                  ),
                ),
              ),

              focusedBorder:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  15,
                ),

                borderSide:
                const BorderSide(
                  color:
                  primaryBlue,
                ),
              ),
            ),
          ),

          const SizedBox(
            height:
            10,
          ),

          Align(
            alignment:
            Alignment
                .centerRight,

            child:
            ElevatedButton(
              onPressed:
              submitting
                  ? null
                  : _submitAnswer,

              style:
              ElevatedButton
                  .styleFrom(
                backgroundColor:
                primaryBlue,

                foregroundColor:
                Colors.white,

                elevation:
                0,

                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius
                      .circular(
                    14,
                  ),
                ),
              ),

              child:
              submitting
                  ? const SizedBox(
                width:
                17,

                height:
                17,

                child:
                CircularProgressIndicator(
                  strokeWidth:
                  2,

                  color:
                  Colors.white,
                ),
              )
                  : const Text(
                'Submit Answer',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // SUBMIT ANSWER
  // =========================================================

  Future<void> _submitAnswer() async {
    setState(() {
      submitting =
      true;
    });

    try {
      await controller
          .createAnswer(
        questionId:
        widget.questionId,

        content:
        answerController.text,
      );

      answerController.clear();

      await _refresh();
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
        submitting =
        false;
      });
    }
  }

  // =========================================================
  // DELETE
  // =========================================================

  Future<void> _confirmDelete(
      String questionId,
      ) async {
    final bool? confirmed =
    await showDialog<bool>(
      context:
      context,

      builder:
          (
          BuildContext
          dialogContext,
          ) {
        return AlertDialog(
          backgroundColor:
          Colors.white,

          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius
                .circular(
              22,
            ),
          ),

          title:
          const Text(
            'Delete Question?',

            style:
            TextStyle(
              color:
              navy,

              fontWeight:
              FontWeight
                  .w800,
            ),
          ),

          content:
          const Text(
            'This question will be removed from Travel Q&A, but its database record and existing answers will be kept.',

            style:
            TextStyle(
              color:
              grey,

              height:
              1.4,
            ),
          ),

          actions: [
            TextButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child:
              const Text(
                'Cancel',
              ),
            ),

            ElevatedButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              style:
              ElevatedButton
                  .styleFrom(
                backgroundColor:
                const Color(
                  0xFFD64545,
                ),

                foregroundColor:
                Colors.white,
              ),

              child:
              const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await controller
          .deleteQuestion(
        questionId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        const SnackBar(
          content: Text(
            'Question deleted successfully.',
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );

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
          SnackBarBehavior.floating,
        ),
      );
    }
  }

  // =========================================================
  // TIME
  // =========================================================

  String _formatFullDate(
      DateTime date,
      ) {
    final local = date.toLocal();

    String twoDigits(int value) =>
        value.toString().padLeft(2, '0');

    return '${local.year}-'
        '${twoDigits(local.month)}-'
        '${twoDigits(local.day)} '
        '${twoDigits(local.hour)}:'
        '${twoDigits(local.minute)}';
  }
}