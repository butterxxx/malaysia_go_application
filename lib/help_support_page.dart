import 'package:flutter/material.dart';

class HelpSupportPage extends StatefulWidget {
  const HelpSupportPage({
    super.key,
  });

  @override
  State<HelpSupportPage> createState() =>
      _HelpSupportPageState();
}

class _HelpSupportPageState
    extends State<HelpSupportPage> {
  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color yellow =
  Color(0xFFFFB51B);

  static const Color softBlue =
  Color(0xFFF3F8FF);

  static const Color greyText =
  Color(0xFF7A8499);

  // =========================================================
  // FAQ DATA
  // =========================================================

  final List<Map<String, String>>
  _faqs = [
    {
      'question':
      'How do I earn Travel XP?',
      'answer':
      'You can earn Travel XP by completing eligible activities in Malaysia GO, such as exploring destinations, completing travel activities and participating in supported challenges.',
    },
    {
      'question':
      'Where can I view my Travel XP?',
      'answer':
      'Open My Profile and tap the Travel XP card. You will be able to view your XP progress and Explorer level.',
    },
    {
      'question':
      'What is the Digital Travel Passport?',
      'answer':
      'The Digital Travel Passport allows you to collect travel stamps and keep track of the places and destinations you have explored.',
    },
    {
      'question':
      'How do I view my leaderboard ranking?',
      'answer':
      'Open My Profile and select Leaderboard. Your ranking is calculated based on your current Travel XP compared with other explorers.',
    },
    {
      'question':
      'I forgot my password. What should I do?',
      'answer':
      'Return to the login page and select Forgot Password. Enter the email address associated with your Malaysia GO account and follow the password recovery instructions.',
    },
    {
      'question':
      'How can I update my personal information?',
      'answer':
      'Open My Profile, select Personal Information, update your name and tap Save Changes.',
    },
    {
      'question':
      'How can I change my password?',
      'answer':
      'Open My Profile, select Password & Security, enter your current password and create a new password.',
    },
  ];

  // =========================================================
  // FAQ ITEM
  // =========================================================

  Widget _buildFaqItem({
    required int index,
    required String question,
    required String answer,
  }) {
    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border: Border.all(
          color: const Color(
            0xFFE5EAF1,
          ),
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor:
          Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding:
          const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 3,
          ),
          childrenPadding:
          const EdgeInsets.fromLTRB(
            16,
            0,
            16,
            16,
          ),
          iconColor: deepBlue,
          collapsedIconColor:
          const Color(0xFFA2ACBA),
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              18,
            ),
          ),
          collapsedShape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              18,
            ),
          ),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: softBlue,
              borderRadius:
              BorderRadius.circular(
                12,
              ),
            ),
            child: const Icon(
              Icons.question_mark_rounded,
              color: deepBlue,
              size: 19,
            ),
          ),
          title: Text(
            question,
            style: const TextStyle(
              color: navy,
              fontSize: 13.5,
              fontWeight:
              FontWeight.w700,
            ),
          ),
          children: [
            Align(
              alignment:
              Alignment.centerLeft,
              child: Text(
                answer,
                style: const TextStyle(
                  color: greyText,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SUPPORT OPTION
  // =========================================================

  Widget _buildSupportOption({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(18),
        child: Container(
          padding:
          const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color: const Color(
                0xFFE5EAF1,
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 23,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                    const SizedBox(
                      height: 3,
                    ),
                    Text(
                      subtitle,
                      style:
                      const TextStyle(
                        color: greyText,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons
                    .chevron_right_rounded,
                color:
                Color(0xFFA2ACBA),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message,
      ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          margin:
          const EdgeInsets.all(18),
          backgroundColor: deepBlue,
          content: Text(message),
        ),
      );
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
      const Color(0xFFF7F9FC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
            20,
            14,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              // TOP BAR
              Row(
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
                        Navigator.pop(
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
                      'Help & Support',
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
              ),

              const SizedBox(height: 28),

              // HEADER
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient:
                  const LinearGradient(
                    begin:
                    Alignment.topLeft,
                    end:
                    Alignment.bottomRight,
                    colors: [
                      Color(0xFF064A86),
                      Color(0xFF2E7CF6),
                    ],
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    22,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration:
                      BoxDecoration(
                        color: Colors.white
                            .withValues(
                          alpha: 0.15,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          16,
                        ),
                      ),
                      child: const Icon(
                        Icons
                            .support_agent_rounded,
                        color: yellow,
                        size: 30,
                      ),
                    ),
                    const SizedBox(
                      width: 15,
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Text(
                            'How can we help?',
                            style: TextStyle(
                              color:
                              Colors.white,
                              fontSize: 18,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Find answers to common questions about Malaysia GO.',
                            style: TextStyle(
                              color:
                              Color(0xFFDCEBFF),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // QUICK SUPPORT
              const Text(
                'Support',
                style: TextStyle(
                  color: navy,
                  fontSize: 18,
                  fontWeight:
                  FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 14),

              _buildSupportOption(
                icon:
                Icons
                    .menu_book_outlined,
                iconBg: softBlue,
                iconColor: deepBlue,
                title: 'Frequently Asked Questions',
                subtitle:
                'Find quick answers to common questions',
                onTap: () {
                  Scrollable.ensureVisible(
                    GlobalObjectKey(
                      'faqSection',
                    ).currentContext!,
                    duration:
                    const Duration(
                      milliseconds: 400,
                    ),
                  );
                },
              ),

              const SizedBox(height: 10),

              _buildSupportOption(
                icon:
                Icons
                    .report_problem_outlined,
                iconBg:
                const Color(0xFFFFF5D9),
                iconColor:
                const Color(0xFFD08A00),
                title: 'Report a Problem',
                subtitle:
                'Let us know if something is not working',
                onTap: () {
                  _showMessage(
                    'Please contact Malaysia GO support to report an issue.',
                  );
                },
              ),

              const SizedBox(height: 10),

              _buildSupportOption(
                icon:
                Icons
                    .mail_outline_rounded,
                iconBg:
                const Color(0xFFEAF3FF),
                iconColor: primaryBlue,
                title: 'Contact Support',
                subtitle:
                'Get assistance with your account or app',
                onTap: () {
                  _showMessage(
                    'Support contact information will be available soon.',
                  );
                },
              ),

              const SizedBox(height: 28),

              // FAQ
              Container(
                key: const GlobalObjectKey(
                  'faqSection',
                ),
                child: const Text(
                  'Frequently Asked Questions',
                  style: TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              ...List.generate(
                _faqs.length,
                    (index) {
                  final faq =
                  _faqs[index];

                  return _buildFaqItem(
                    index: index,
                    question:
                    faq['question']!,
                    answer:
                    faq['answer']!,
                  );
                },
              ),

              const SizedBox(height: 18),

              // FOOTER SUPPORT CARD
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(
                    20,
                  ),
                  border: Border.all(
                    color: const Color(
                      0xFFE5EAF1,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration:
                      BoxDecoration(
                        color: softBlue,
                        borderRadius:
                        BorderRadius.circular(
                          16,
                        ),
                      ),
                      child: const Icon(
                        Icons
                            .support_agent_rounded,
                        color: deepBlue,
                        size: 28,
                      ),
                    ),
                    const SizedBox(
                      height: 12,
                    ),
                    const Text(
                      'Still need help?',
                      style: TextStyle(
                        color: navy,
                        fontSize: 16,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    const SizedBox(
                      height: 6,
                    ),
                    const Text(
                      'If you cannot find the answer you need, contact the Malaysia GO support team.',
                      textAlign:
                      TextAlign.center,
                      style: TextStyle(
                        color: greyText,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(
                      height: 16,
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child:
                      OutlinedButton.icon(
                        onPressed: () {
                          _showMessage(
                            'Support contact information will be available soon.',
                          );
                        },
                        icon: const Icon(
                          Icons
                              .mail_outline_rounded,
                          size: 19,
                        ),
                        label: const Text(
                          'Contact Support',
                          style: TextStyle(
                            fontWeight:
                            FontWeight.w800,
                          ),
                        ),
                        style: OutlinedButton
                            .styleFrom(
                          foregroundColor:
                          deepBlue,
                          side:
                          const BorderSide(
                            color:
                            Color(0xFFB9D8F5),
                          ),
                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              const Center(
                child: Text(
                  'Malaysia GO',
                  style: TextStyle(
                    color:
                    Color(0xFFA0A9B8),
                    fontSize: 11,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}