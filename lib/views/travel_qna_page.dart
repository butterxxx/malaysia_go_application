import 'package:flutter/material.dart';

import '../controllers/travel_qna_controller.dart';
import '../models/travel_qna_model.dart';
import 'ask_question_page.dart';
import 'question_detail_page.dart';

class TravelQnaPage extends StatefulWidget {
  const TravelQnaPage({
    super.key,
  });

  @override
  State<TravelQnaPage> createState() =>
      _TravelQnaPageState();
}

class _TravelQnaPageState
    extends State<TravelQnaPage> {
  final TravelQnaController controller =
  TravelQnaController();

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  String selectedCategory = 'All';

  bool showMyQuestions = false;

  String searchText = '';

  late Future<List<TravelQuestion>>
  questionsFuture;

  @override
  void initState() {
    super.initState();

    questionsFuture =
        _loadQuestions();
  }

  Future<List<TravelQuestion>>
  _loadQuestions() {
    return controller.getQuestions(
      category:
      selectedCategory,
      onlyMine:
      showMyQuestions,
      search:
      searchText,
    );
  }

  Future<void> _refresh() async {
    final future =
    _loadQuestions();

    setState(() {
      questionsFuture =
          future;
    });

    await future;
  }

  Future<void>
  _openAskQuestion() async {
    final created =
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const AskQuestionPage(),
      ),
    );

    if (!mounted) return;

    if (created == true) {
      await _refresh();
    }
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
        RefreshIndicator(
          color: primaryBlue,
          onRefresh:
          _refresh,

          child:
          CustomScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),

            slivers: [
              SliverToBoxAdapter(
                child:
                _buildHeader(),
              ),

              SliverToBoxAdapter(
                child:
                _buildAskCard(),
              ),

              SliverToBoxAdapter(
                child:
                _buildSearch(),
              ),

              SliverToBoxAdapter(
                child:
                _buildCategories(),
              ),

              SliverToBoxAdapter(
                child:
                _buildQuestionTabs(),
              ),

              const SliverToBoxAdapter(
                child:
                SizedBox(
                  height: 12,
                ),
              ),

              SliverPadding(
                padding:
                const EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  30,
                ),

                sliver:
                _buildQuestionList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 90,

      child: Stack(
        alignment: Alignment.center,

        children: [
          const Text(
            'Travel Q&A',
            style: TextStyle(
              color: navy,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),

          Positioned(
            left: 16,

            child: Container(
              width: 46,
              height: 46,

              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,

                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.07,
                    ),
                    blurRadius: 10,
                    offset: const Offset(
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
                  Icons.arrow_back_rounded,
                  color: deepBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ASK CARD
  // =========================================================

  Widget _buildAskCard() {
    return Container(
      margin:
      const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16,
      ),

      padding:
      const EdgeInsets.fromLTRB(
        18,
        18,
        10,
        12,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF4F8FF,
        ),

        borderRadius:
        BorderRadius.circular(
          24,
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
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                const Text(
                  'Have a travel question?',

                  style:
                  TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                const Text(
                  'Ask fellow travelers and get helpful travel advice.',

                  style:
                  TextStyle(
                    color: grey,
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                ElevatedButton.icon(
                  onPressed:
                  _openAskQuestion,

                  icon:
                  const Icon(
                    Icons.add_rounded,
                    size: 19,
                  ),

                  label:
                  const Text(
                    'Ask a Question',
                  ),

                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    primaryBlue,

                    foregroundColor:
                    Colors.white,

                    elevation:
                    0,

                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Image.asset(
            'assets/images/glossy_tiger_explorer_mascot.png',

            width: 105,
            height: 105,

            fit:
            BoxFit.contain,

            errorBuilder:
                (_, __, ___) =>
            const SizedBox
                .shrink(),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // SEARCH
  // =========================================================

  Widget _buildSearch() {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 16,
      ),

      child: TextField(
        onChanged:
            (value) async {
          searchText =
              value;

          await _refresh();
        },

        decoration:
        InputDecoration(
          hintText:
          'Search travel questions',

          hintStyle:
          const TextStyle(
            color:
            Color(
              0xFF9BA4B8,
            ),
            fontSize: 12,
          ),

          prefixIcon:
          const Icon(
            Icons.search_rounded,
            color:
            primaryBlue,
          ),

          filled: true,

          fillColor:
          const Color(
            0xFFF7F9FC,
          ),

          border:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(
              18,
            ),

            borderSide:
            BorderSide.none,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // CATEGORIES
  // =========================================================

  Widget _buildCategories() {
    return SizedBox(
      height: 62,

      child: ListView.separated(
        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),

        scrollDirection:
        Axis.horizontal,

        itemCount:
        TravelQnaController
            .categories
            .length,

        separatorBuilder:
            (_, __) =>
        const SizedBox(
          width: 7,
        ),

        itemBuilder:
            (
            context,
            index,
            ) {
          final category =
          TravelQnaController
              .categories[index];

          final selected =
              category ==
                  selectedCategory;

          return ChoiceChip(
            label:
            Text(
              category,
            ),

            selected:
            selected,

            onSelected:
                (_) async {
              setState(() {
                selectedCategory =
                    category;
              });

              await _refresh();
            },

            selectedColor:
            const Color(
              0xFFE5F0FF,
            ),

            backgroundColor:
            Colors.white,

            side:
            BorderSide(
              color: selected
                  ? primaryBlue
                  : const Color(
                0xFFE3E8F1,
              ),
            ),

            labelStyle:
            TextStyle(
              color: selected
                  ? primaryBlue
                  : grey,

              fontSize: 11,

              fontWeight: selected
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // ALL / MY QUESTIONS
  // =========================================================

  Widget _buildQuestionTabs() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        4,
        16,
        0,
      ),

      child: Row(
        children: [
          Expanded(
            child:
            _questionTab(
              title:
              'All Questions',
              selected:
              !showMyQuestions,

              onTap:
                  () async {
                setState(() {
                  showMyQuestions =
                  false;
                });

                await _refresh();
              },
            ),
          ),

          Expanded(
            child:
            _questionTab(
              title:
              'My Questions',
              selected:
              showMyQuestions,

              onTap:
                  () async {
                setState(() {
                  showMyQuestions =
                  true;
                });

                await _refresh();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _questionTab({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap:
      onTap,

      child: Column(
        children: [
          Padding(
            padding:
            const EdgeInsets.symmetric(
              vertical: 12,
            ),

            child: Text(
              title,

              style:
              TextStyle(
                color: selected
                    ? primaryBlue
                    : grey,

                fontSize: 12,

                fontWeight: selected
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ),

          Container(
            height: 3,

            decoration:
            BoxDecoration(
              color: selected
                  ? primaryBlue
                  : Colors.transparent,

              borderRadius:
              BorderRadius.circular(
                10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // QUESTION LIST
  // =========================================================

  Widget _buildQuestionList() {
    return FutureBuilder<
        List<TravelQuestion>>(
      future:
      questionsFuture,

      builder:
          (
          context,
          snapshot,
          ) {
        if (snapshot
            .connectionState ==
            ConnectionState
                .waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding:
              EdgeInsets.only(
                top: 50,
              ),

              child: Center(
                child:
                CircularProgressIndicator(
                  color:
                  primaryBlue,
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding:
              const EdgeInsets.only(
                top: 50,
              ),

              child: Center(
                child: Text(
                  '${snapshot.error}',

                  textAlign:
                  TextAlign.center,

                  style:
                  const TextStyle(
                    color:
                    grey,
                  ),
                ),
              ),
            ),
          );
        }

        final questions =
            snapshot.data ??
                [];

        if (questions.isEmpty) {
          return SliverToBoxAdapter(
            child:
            _emptyState(),
          );
        }

        return SliverList.separated(
          itemCount:
          questions.length,

          separatorBuilder:
              (_, __) =>
          const SizedBox(
            height: 12,
          ),

          itemBuilder:
              (
              context,
              index,
              ) {
            return _questionCard(
              questions[index],
            );
          },
        );
      },
    );
  }

  Widget _questionCard(
      TravelQuestion question,
      ) {
    final hasAvatar =
        question.avatarUrl !=
            null &&
            question.avatarUrl!
                .isNotEmpty;

    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,

          MaterialPageRoute(
            builder: (_) =>
                QuestionDetailPage(
                  questionId:
                  question
                      .questionId,
                ),
          ),
        );

        if (!mounted) return;

        await _refresh();
      },

      borderRadius:
      BorderRadius.circular(
        20,
      ),

      child: Container(
        padding:
        const EdgeInsets.all(
          14,
        ),

        decoration:
        BoxDecoration(
          color:
          Colors.white,

          borderRadius:
          BorderRadius.circular(
            20,
          ),

          border:
          Border.all(
            color:
            const Color(
              0xFFE7ECF3,
            ),
          ),

          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x0C000000,
              ),

              blurRadius:
              10,

              offset:
              Offset(
                0,
                3,
              ),
            ),
          ],
        ),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                CircleAvatar(
                  radius:
                  19,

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
                  width: 9,
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      Text(
                        question.fullName ??
                            'Tourist',

                        style:
                        const TextStyle(
                          color:
                          navy,

                          fontSize:
                          12,

                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),

                      const SizedBox(
                        height: 2,
                      ),

                      Text(
                        _timeAgo(
                          question.createdAt,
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

                if (question.status ==
                    'resolved')
                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal:
                      8,
                      vertical:
                      4,
                    ),

                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFE1F7E8,
                      ),

                      borderRadius:
                      BorderRadius.circular(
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
                        FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(
              height: 12,
            ),

            Text(
              question.content,

              maxLines: 3,

              overflow:
              TextOverflow.ellipsis,

              style:
              const TextStyle(
                color: navy,

                fontSize:
                13,

                height:
                1.45,

                fontWeight:
                FontWeight.w600,
              ),
            ),

            const SizedBox(
              height: 12,
            ),

            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children:
                    question.categories
                        .map(
                          (category) =>
                          Container(
                            padding:
                            const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration:
                            BoxDecoration(
                              color:
                              const Color(
                                0xFFEAF3FF,
                              ),
                              borderRadius:
                              BorderRadius.circular(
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
                                FontWeight.w700,
                              ),
                            ),
                          ),
                    )
                        .toList(),
                  ),
                ),

                const SizedBox(
                  width: 10,
                ),

                const Icon(
                  Icons
                      .chat_bubble_outline_rounded,

                  size:
                  16,

                  color:
                  grey,
                ),

                const SizedBox(
                  width: 5,
                ),

                Text(
                  '${question.answerCount} '
                      '${question.answerCount == 1 ? 'Answer' : 'Answers'}',

                  style:
                  const TextStyle(
                    color:
                    grey,

                    fontSize:
                    10,

                    fontWeight:
                    FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  width: 5,
                ),

                const Icon(
                  Icons
                      .chevron_right_rounded,

                  color:
                  navy,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    final String message = showMyQuestions
        ? 'You have not asked any questions yet.'
        : 'No travel questions found.';

    return Padding(
      padding: const EdgeInsets.only(
        top: 72,
      ),

      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // =====================================================
          // Q&A EMPTY ICON
          // =====================================================

          Icon(
            Icons.chat_bubble_rounded,
            size: 58,
            color: const Color(
              0xFFB7C2D6,
            ),
          ),

          const SizedBox(
            height: 18,
          ),

          // =====================================================
          // EMPTY MESSAGE
          // =====================================================

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(
                0xFF7F8BA3,
              ),
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  String _timeAgo(
      DateTime date,
      ) {
    final difference =
    DateTime.now()
        .difference(
      date,
    );

    if (difference.inMinutes <
        1) {
      return 'Just now';
    }

    if (difference.inHours <
        1) {
      return '${difference.inMinutes}m ago';
    }

    if (difference.inDays <
        1) {
      return '${difference.inHours}h ago';
    }

    return '${difference.inDays}d ago';
  }
}