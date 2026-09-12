import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'admin_mini_challenge_review_page.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({
    super.key,
  });

  @override
  State<AdminHomePage> createState() =>
      _AdminHomePageState();
}

class _AdminHomePageState
    extends State<AdminHomePage> {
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

  bool _isLoggingOut = false;

  String _adminName = 'Admin';
  String _adminEmail = '';

  @override
  void initState() {
    super.initState();

    _loadAdminInfo();
  }

  // =========================================================
  // LOAD ADMIN PROFILE
  // =========================================================

  Future<void> _loadAdminInfo() async {
    try {
      final user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        return;
      }

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'full_name, email, role',
      )
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      if (!mounted) {
        return;
      }

      setState(() {
        _adminName =
        profile?['full_name']
            ?.toString()
            .trim()
            .isNotEmpty ==
            true
            ? profile!['full_name']
            .toString()
            : 'Admin';

        _adminEmail =
            profile?['email']
                ?.toString() ??
                user.email ??
                '';
      });
    } catch (e) {
      debugPrint(
        'Unable to load admin profile: $e',
      );
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> _logout() async {
    final bool? confirm =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor:
          Colors.white,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
          ),
          title: const Text(
            'Logout?',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          content: const Text(
            'Are you sure you want to logout from the admin account?',
            style: TextStyle(
              color: greyText,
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
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: greyText,
                ),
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
                deepBlue,
                foregroundColor:
                Colors.white,
              ),
              child:
              const Text(
                'Logout',
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) {
      return;
    }

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await DatabaseLink.client.auth
          .signOut();

      // IMPORTANT:
      // 不需要 Navigator 去 LoginPage。
      //
      // AuthGate 会检测 session == null
      // 然后自动显示 LoginPage。
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior:
            SnackBarBehavior.floating,
            content: Text(
              'Unable to logout: $e',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  // =========================================================
  // COMING SOON
  // =========================================================

  void _showComingSoon(
      String feature,
      ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          duration:
          const Duration(
            milliseconds: 1000,
          ),
          content: Text(
            '$feature coming soon',
          ),
        ),
      );
  }

  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFF7F9FC),
      body: SafeArea(
        child:
        SingleChildScrollView(
          padding:
          const EdgeInsets
              .fromLTRB(
            20,
            18,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,
            children: [
              // =============================================
              // HEADER
              // =============================================

              _buildHeader(),

              const SizedBox(
                height: 26,
              ),

              // =============================================
              // WELCOME CARD
              // =============================================

              _buildWelcomeCard(),

              const SizedBox(
                height: 26,
              ),

              const Text(
                'Dashboard Overview',
                style: TextStyle(
                  color: navy,
                  fontSize: 19,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 14,
              ),

              // =============================================
              // DASHBOARD SUMMARY
              // =============================================

              Row(
                children: [
                  Expanded(
                    child:
                    _buildStatCard(
                      icon: Icons
                          .people_alt_rounded,
                      title: 'Users',
                      value: '--',
                      background:
                      const Color(
                        0xFFEAF3FF,
                      ),
                      iconColor:
                      primaryBlue,
                    ),
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child:
                    _buildStatCard(
                      icon: Icons
                          .article_rounded,
                      title: 'Content',
                      value: '--',
                      background:
                      const Color(
                        0xFFFFF6DD,
                      ),
                      iconColor:
                      yellow,
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 12,
              ),

              Row(
                children: [
                  Expanded(
                    child:
                    _buildStatCard(
                      icon: Icons
                          .forum_rounded,
                      title:
                      'Community',
                      value: '--',
                      background:
                      const Color(
                        0xFFEAF8EE,
                      ),
                      iconColor:
                      const Color(
                        0xFF30A95A,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child:
                    _buildStatCard(
                      icon: Icons
                          .emoji_events_rounded,
                      title: 'Rewards',
                      value: '--',
                      background:
                      const Color(
                        0xFFF4EDFF,
                      ),
                      iconColor:
                      const Color(
                        0xFF8E5BD9,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 28,
              ),

              const Text(
                'Admin Management',
                style: TextStyle(
                  color: navy,
                  fontSize: 19,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 14,
              ),

              // =============================================
              // ADMIN FUNCTIONS
              // =============================================

              // =============================================
              // MINI CHALLENGE REVIEW
              // =============================================

              _buildManagementTile(
                icon:
                Icons.fact_check_rounded,
                title:
                'Mini Challenge Review',
                subtitle:
                'Review user photo submissions',
                iconBackground:
                const Color(
                  0xFFFFF4E3,
                ),
                iconColor:
                const Color(
                  0xFFF09B24,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                      const AdminMiniChallengeReviewPage(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              _buildManagementTile(
                icon:
                Icons.manage_accounts_rounded,
                title:
                'User Management',
                subtitle:
                'View and manage Malaysia GO users',
                iconBackground:
                const Color(
                  0xFFEAF3FF,
                ),
                iconColor:
                primaryBlue,
                onTap: () {
                  _showComingSoon(
                    'User Management',
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              _buildManagementTile(
                icon:
                Icons.place_rounded,
                title:
                'Travel Content',
                subtitle:
                'Manage tourism and destination content',
                iconBackground:
                const Color(
                  0xFFFFF6DD,
                ),
                iconColor:
                const Color(
                  0xFFE6A100,
                ),
                onTap: () {
                  _showComingSoon(
                    'Travel Content',
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              _buildManagementTile(
                icon:
                Icons.forum_rounded,
                title:
                'Community Management',
                subtitle:
                'Review community posts and content',
                iconBackground:
                const Color(
                  0xFFEAF8EE,
                ),
                iconColor:
                const Color(
                  0xFF30A95A,
                ),
                onTap: () {
                  _showComingSoon(
                    'Community Management',
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              _buildManagementTile(
                icon:
                Icons.emoji_events_rounded,
                title:
                'Rewards & Achievements',
                subtitle:
                'Manage rewards and achievement information',
                iconBackground:
                const Color(
                  0xFFF4EDFF,
                ),
                iconColor:
                const Color(
                  0xFF8E5BD9,
                ),
                onTap: () {
                  _showComingSoon(
                    'Rewards & Achievements',
                  );
                },
              ),

              const SizedBox(
                height: 28,
              ),

              // =============================================
              // LOGOUT
              // =============================================

              SizedBox(
                width:
                double.infinity,
                height: 52,
                child:
                OutlinedButton.icon(
                  onPressed:
                  _isLoggingOut
                      ? null
                      : _logout,
                  style:
                  OutlinedButton
                      .styleFrom(
                    foregroundColor:
                    const Color(
                      0xFFD64545,
                    ),
                    side:
                    const BorderSide(
                      color:
                      Color(
                        0xFFF1B8B8,
                      ),
                    ),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        26,
                      ),
                    ),
                  ),
                  icon: _isLoggingOut
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                    CircularProgressIndicator(
                      strokeWidth:
                      2,
                      color:
                      Color(
                        0xFFD64545,
                      ),
                    ),
                  )
                      : const Icon(
                    Icons
                        .logout_rounded,
                  ),
                  label: Text(
                    _isLoggingOut
                        ? 'Logging out...'
                        : 'Logout',
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
                  ),
                ),
              ),

              const SizedBox(
                height: 16,
              ),

              const Center(
                child: Text(
                  'Malaysia GO Admin',
                  style: TextStyle(
                    color:
                    Color(
                      0xFF9AA4B5,
                    ),
                    fontSize: 11,
                    fontWeight:
                    FontWeight
                        .w600,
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
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration:
          BoxDecoration(
            color:
            const Color(
              0xFFEAF3FF,
            ),
            shape: BoxShape.circle,
            border:
            Border.all(
              color:
              const Color(
                0xFFCFE4FF,
              ),
            ),
          ),
          child: const Icon(
            Icons
                .admin_panel_settings_rounded,
            color: deepBlue,
            size: 30,
          ),
        ),

        const SizedBox(
          width: 13,
        ),

        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,
            children: [
              const Text(
                'Malaysia GO',
                style: TextStyle(
                  color: greyText,
                  fontSize: 13,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
              const SizedBox(
                height: 2,
              ),
              Text(
                'Hi, $_adminName 👋',
                maxLines: 1,
                overflow:
                TextOverflow
                    .ellipsis,
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 22,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ],
          ),
        ),

        Container(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 11,
            vertical: 7,
          ),
          decoration:
          BoxDecoration(
            color:
            const Color(
              0xFFEAF3FF,
            ),
            borderRadius:
            BorderRadius
                .circular(
              20,
            ),
          ),
          child: const Row(
            children: [
              Icon(
                Icons
                    .verified_user_rounded,
                color: deepBlue,
                size: 16,
              ),
              SizedBox(
                width: 5,
              ),
              Text(
                'ADMIN',
                style:
                TextStyle(
                  color: deepBlue,
                  fontSize: 10,
                  fontWeight:
                  FontWeight
                      .w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // WELCOME CARD
  // =========================================================

  Widget _buildWelcomeCard() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets
          .all(
        20,
      ),
      decoration:
      BoxDecoration(
        gradient:
        const LinearGradient(
          begin:
          Alignment.topLeft,
          end:
          Alignment.bottomRight,
          colors: [
            Color(
              0xFF064A86,
            ),
            Color(
              0xFF2E7CF6,
            ),
          ],
        ),
        borderRadius:
        BorderRadius
            .circular(
          24,
        ),
        boxShadow: [
          BoxShadow(
            color: deepBlue
                .withValues(
              alpha: 0.20,
            ),
            blurRadius: 18,
            offset:
            const Offset(
              0,
              8,
            ),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                const Text(
                  'Admin Dashboard',
                  style:
                  TextStyle(
                    color:
                    Colors.white,
                    fontSize: 22,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 7,
                ),

                const Text(
                  'Manage Malaysia GO from one place.',
                  style:
                  TextStyle(
                    color:
                    Color(
                      0xFFDDEEFF,
                    ),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),

                if (_adminEmail
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  Text(
                    _adminEmail,
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      color:
                      Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(
            width: 12,
          ),

          Container(
            width: 72,
            height: 72,
            decoration:
            BoxDecoration(
              color: Colors.white
                  .withValues(
                alpha: 0.14,
              ),
              shape:
              BoxShape.circle,
            ),
            child: const Icon(
              Icons
                  .dashboard_customize_rounded,
              color:
              Colors.white,
              size: 36,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // STAT CARD
  // =========================================================

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color background,
    required Color iconColor,
  }) {
    return Container(
      padding:
      const EdgeInsets
          .all(
        16,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius
            .circular(
          20,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFE7EBF1,
          ),
        ),
        boxShadow: const [
          BoxShadow(
            color:
            Color(
              0x0D000000,
            ),
            blurRadius: 10,
            offset:
            Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment
            .start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration:
            BoxDecoration(
              color:
              background,
              borderRadius:
              BorderRadius
                  .circular(
                13,
              ),
            ),
            child: Icon(
              icon,
              color:
              iconColor,
              size: 22,
            ),
          ),

          const SizedBox(
            height: 15,
          ),

          Text(
            value,
            style:
            const TextStyle(
              color: navy,
              fontSize: 22,
              fontWeight:
              FontWeight
                  .w800,
            ),
          ),

          const SizedBox(
            height: 3,
          ),

          Text(
            title,
            style:
            const TextStyle(
              color:
              greyText,
              fontSize: 12,
              fontWeight:
              FontWeight
                  .w600,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MANAGEMENT TILE
  // =========================================================

  Widget _buildManagementTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconBackground,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color:
      Colors.white,
      borderRadius:
      BorderRadius.circular(
        20,
      ),
      child: InkWell(
        onTap:
        onTap,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        child:
        Container(
          padding:
          const EdgeInsets
              .all(
            15,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius
                .circular(
              20,
            ),
            border:
            Border.all(
              color:
              const Color(
                0xFFE7EBF1,
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration:
                BoxDecoration(
                  color:
                  iconBackground,
                  borderRadius:
                  BorderRadius
                      .circular(
                    15,
                  ),
                ),
                child: Icon(
                  icon,
                  color:
                  iconColor,
                  size: 24,
                ),
              ),

              const SizedBox(
                width: 13,
              ),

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
                        color:
                        navy,
                        fontSize:
                        14,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),

                    const SizedBox(
                      height: 4,
                    ),

                    Text(
                      subtitle,
                      style:
                      const TextStyle(
                        color:
                        greyText,
                        fontSize:
                        11.5,
                        height:
                        1.3,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              const Icon(
                Icons
                    .chevron_right_rounded,
                color:
                Color(
                  0xFF9DA7B8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
