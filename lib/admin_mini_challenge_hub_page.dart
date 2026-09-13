import 'package:flutter/material.dart';

import 'admin_mini_challenge_manage_page.dart';
import 'admin_mini_challenge_review_page.dart';

class AdminMiniChallengeHubPage extends StatelessWidget {
  const AdminMiniChallengeHubPage({
    super.key,
  });

  static const Color _navy = Color(0xFF102257);
  static const Color _blue = Color(0xFF2E7CF6);
  static const Color _grey = Color(0xFF7A8499);
  static const Color _background = Color(0xFFF7F9FC);
  static const Color _border = Color(0xFFE5EAF2);

  Future<void> _openManage(
      BuildContext context,
      ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const AdminMiniChallengeManagePage(),
      ),
    );
  }

  Future<void> _openReview(
      BuildContext context,
      ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const AdminMiniChallengeReviewPage(),
      ),
    );
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        centerTitle: true,
        titleSpacing: 0,
        title: const Text(
          'Mini Challenge',
          style: TextStyle(
            fontFamily: 'Poppins',
            color: _navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics:
          const BouncingScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            20,
            18,
            30,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _buildIntroCard(),
              const SizedBox(height: 22),

              const Text(
                'Admin Actions',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: _navy,
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Manage the current challenge or review user submissions.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: _grey,
                  fontSize: 11.5,
                  height: 1.45,
                  fontWeight:
                  FontWeight.w500,
                ),
              ),

              const SizedBox(height: 16),

              _AdminHubCard(
                icon:
                Icons.edit_note_rounded,
                iconColor:
                const Color(
                  0xFF2E7CF6,
                ),
                iconBackground:
                const Color(
                  0xFFEAF3FF,
                ),
                title:
                'Manage Challenge',
                subtitle:
                'Add a new challenge, update the current challenge photo, details, points and badge.',
                badgeText:
                'Challenge Setup',
                badgeColor:
                const Color(
                  0xFF2E7CF6,
                ),
                onTap: () {
                  _openManage(context);
                },
              ),

              const SizedBox(height: 14),

              _AdminHubCard(
                icon:
                Icons.fact_check_rounded,
                iconColor:
                const Color(
                  0xFF20A451,
                ),
                iconBackground:
                const Color(
                  0xFFEAF8EF,
                ),
                title:
                'Review Submissions',
                subtitle:
                'Review pending uploads, approve successful attempts and reject incorrect submissions.',
                badgeText:
                'User Reviews',
                badgeColor:
                const Color(
                  0xFF20A451,
                ),
                onTap: () {
                  _openReview(context);
                },
              ),

              const SizedBox(height: 22),

              _buildRuleCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        18,
        18,
        18,
        18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(24),
        border: Border.all(
          color: _border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(
              0x0D000000,
            ),
            blurRadius: 12,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFEAF3FF,
              ),
              borderRadius:
              BorderRadius.circular(
                18,
              ),
            ),
            child: const Icon(
              Icons
                  .photo_camera_back_rounded,
              color: _blue,
              size: 29,
            ),
          ),

          const SizedBox(width: 14),

          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'Mini Challenge Control',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    color: _navy,
                    fontSize: 15,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Publish the active building-detail challenge and manage user attempts from one place.',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    color: _grey,
                    fontSize: 11.2,
                    height: 1.45,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleCard() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        16,
        15,
        16,
        15,
      ),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFFFFAEC,
        ),
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color:
          const Color(
            0xFFF2D88C,
          ),
        ),
      ),
      child: const Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .info_outline_rounded,
            color: Color(
              0xFFC58A00,
            ),
            size: 21,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Only the active challenge is shown to users. '
                  'A user can only successfully unlock the same challenge once.',
              style: TextStyle(
                fontFamily:
                'Poppins',
                color: Color(
                  0xFF8A6500,
                ),
                fontSize: 10.8,
                height: 1.45,
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminHubCard
    extends StatelessWidget {
  const _AdminHubCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;

  final String title;
  final String subtitle;

  final String badgeText;
  final Color badgeColor;

  final VoidCallback onTap;

  static const Color _navy =
  Color(0xFF102257);

  static const Color _grey =
  Color(0xFF7A8499);

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color: Colors.white,
      borderRadius:
      BorderRadius.circular(24),
      clipBehavior:
      Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding:
          const EdgeInsets.fromLTRB(
            16,
            16,
            14,
            16,
          ),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
            border: Border.all(
              color:
              const Color(
                0xFFE5EAF2,
              ),
            ),
            boxShadow: const [
              BoxShadow(
                color:
                Color(
                  0x0D000000,
                ),
                blurRadius: 11,
                offset:
                Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment.center,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration:
                BoxDecoration(
                  color:
                  iconBackground,
                  borderRadius:
                  BorderRadius
                      .circular(
                    17,
                  ),
                ),
                child: Icon(
                  icon,
                  color:
                  iconColor,
                  size: 28,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      title,
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        _navy,
                        fontSize:
                        14.2,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),

                    const SizedBox(
                      height: 5,
                    ),

                    Text(
                      subtitle,
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        _grey,
                        fontSize:
                        10.7,
                        height:
                        1.4,
                        fontWeight:
                        FontWeight
                            .w500,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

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
                        badgeColor
                            .withOpacity(
                          0.10,
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          999,
                        ),
                      ),
                      child: Text(
                        badgeText,
                        style:
                        TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          badgeColor,
                          fontSize:
                          9.5,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              Container(
                width: 34,
                height: 34,
                decoration:
                const BoxDecoration(
                  color:
                  Color(
                    0xFFF1F5FB,
                  ),
                  shape:
                  BoxShape.circle,
                ),
                child: const Icon(
                  Icons
                      .chevron_right_rounded,
                  color:
                  Color(
                    0xFF2E7CF6,
                  ),
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
