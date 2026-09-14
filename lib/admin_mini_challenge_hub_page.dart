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
      padding: const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD8E7FF),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: _blue,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mini Challenge Admin',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: _navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Choose an action below to manage challenges or review submissions.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: _grey,
                    fontSize: 10.8,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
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
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            14,
            16,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: iconColor.withValues(alpha: 0.22),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: iconColor.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        color: _navy,
                        fontSize: 14.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        color: _grey,
                        fontSize: 10.7,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          color: badgeColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: iconColor.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: iconColor,
                  size: 23,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
