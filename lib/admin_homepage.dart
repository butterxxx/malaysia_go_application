import 'package:flutter/material.dart';
import 'user_management.dart';
import 'database/database_link.dart';
import 'redeemption_management.dart';
import 'community_management.dart';
import 'views/travel_content_management.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'reports_menu_screen.dart';
import 'admin_mini_challenge_hub_page.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({
    super.key,
  });

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color yellow = Color(0xFFFFB51B);
  static const Color greyText = Color(0xFF7A8499);

  bool _isLoggingOut = false;

  String _adminName = 'Admin';
  String _adminEmail = '';

  int _userCount = 0;
  int _contentCount = 0;
  int _communityCount = 0;
  int _rewardsCount = 0;

  bool _isLoadingStats = true;

  @override
  void initState() {
    super.initState();

    _loadAdminInfo();
    _loadDashboardStats();
  }

  // =========================================================
  // LOAD ADMIN PROFILE
  // =========================================================

  Future<void> _loadAdminInfo() async {
    try {
      final user = DatabaseLink.client.auth.currentUser;

      if (user == null) {
        return;
      }

      final profile = await DatabaseLink.client
          .from('profiles')
          .select('full_name, email, role')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) {
        return;
      }

      setState(() {
        final fullName = profile?['full_name']?.toString().trim();

        _adminName =
        fullName != null && fullName.isNotEmpty
            ? fullName
            : 'Admin';

        _adminEmail =
            profile?['email']?.toString() ??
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
  // LOAD DASHBOARD STATISTICS
  // =========================================================

  Future<void> _loadDashboardStats() async {
    try {
      final results = await Future.wait([
        DatabaseLink.client
            .from('profiles')
            .select('id')
            .count(CountOption.exact),

        DatabaseLink.client
            .from('places')
            .select('id')
            .count(CountOption.exact),

        DatabaseLink.client
            .from('events')
            .select('id')
            .count(CountOption.exact),

        DatabaseLink.client
            .from('posts')
            .select('id')
            .count(CountOption.exact),

        DatabaseLink.client
            .from('vouchers')
            .select('id')
            .eq('is_active', true)
            .count(CountOption.exact),

        DatabaseLink.client
            .from('postcards')
            .select('id')
            .count(CountOption.exact),

        DatabaseLink.client
            .from('badges')
            .select('id')
            .count(CountOption.exact),
      ]);

      if (!mounted) {
        return;
      }

      final userCount =
          (results[0] as PostgrestResponse).count ?? 0;

      final placesCount =
          (results[1] as PostgrestResponse).count ?? 0;

      final eventsCount =
          (results[2] as PostgrestResponse).count ?? 0;

      final postsCount =
          (results[3] as PostgrestResponse).count ?? 0;

      final activeVouchersCount =
          (results[4] as PostgrestResponse).count ?? 0;

      final postcardsCount =
          (results[5] as PostgrestResponse).count ?? 0;

      final badgesCount =
          (results[6] as PostgrestResponse).count ?? 0;

      setState(() {
        _userCount = userCount;

        _contentCount =
            placesCount + eventsCount;

        _communityCount = postsCount;

        _rewardsCount =
            activeVouchersCount +
                postcardsCount +
                badgesCount;

        _isLoadingStats = false;
      });
    } catch (e) {
      debugPrint(
        'Unable to load dashboard statistics: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingStats = false;
      });
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> _logout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Logout?',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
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
              style: ElevatedButton.styleFrom(
                backgroundColor: deepBlue,
                foregroundColor: Colors.white,
              ),
              child: const Text(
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
      await DatabaseLink.client.auth.signOut();

      // AuthGate should detect the null session
      // and automatically show LoginPage.
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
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
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            20,
            18,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // =================================================
              // HEADER
              // =================================================

              _buildHeader(),

              const SizedBox(
                height: 26,
              ),

              // =================================================
              // WELCOME CARD
              // =================================================

              _buildWelcomeCard(),

              const SizedBox(
                height: 26,
              ),

              const Text(
                'Dashboard Overview',
                style: TextStyle(
                  color: navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 14,
              ),

              // =================================================
              // DASHBOARD SUMMARY
              // =================================================

              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.people_alt_rounded,
                      title: 'Users',
                      value: _isLoadingStats
                          ? '...'
                          : _userCount.toString(),
                      background: const Color(0xFFEAF3FF),
                      iconColor: primaryBlue,
                    ),
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.article_rounded,
                      title: 'Content',
                      value: _isLoadingStats
                          ? '...'
                          : _contentCount.toString(),
                      background: const Color(0xFFFFF6DD),
                      iconColor: yellow,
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
                    child: _buildStatCard(
                      icon: Icons.forum_rounded,
                      title: 'Community',
                      value: _isLoadingStats
                          ? '...'
                          : _communityCount.toString(),
                      background: const Color(0xFFEAF8EE),
                      iconColor: const Color(0xFF30A95A),
                    ),
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.emoji_events_rounded,
                      title: 'Rewards',
                      value: _isLoadingStats
                          ? '...'
                          : _rewardsCount.toString(),
                      background: const Color(0xFFF4EDFF),
                      iconColor: const Color(0xFF8E5BD9),
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 28,
              ),

              // =================================================
              // ADMIN MANAGEMENT
              // =================================================

              const Text(
                'Admin Management',
                style: TextStyle(
                  color: navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 14,
              ),

              // =================================================
              // MINI CHALLENGE
              // =================================================

              _buildManagementTile(
                icon: Icons.photo_camera_back_rounded,
                title: 'Mini Challenge',
                subtitle:
                'Manage challenges and review user submissions',
                iconBackground: const Color(0xFFFFF4E3),
                iconColor: const Color(0xFFF09B24),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const AdminMiniChallengeHubPage(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // USER MANAGEMENT
              // =================================================

              _buildManagementTile(
                icon: Icons.people_alt_rounded,
                title: 'User Management',
                subtitle:
                'Manage user accounts and travel activity',
                iconBackground: const Color(0xFFEAF3FF),
                iconColor: primaryBlue,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const UserManagementScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // TRAVEL CONTENT
              // =================================================

              _buildManagementTile(
                icon: Icons.place_rounded,
                title: 'Travel Content',
                subtitle:
                'Manage tourism and destination content',
                iconBackground: const Color(0xFFFFF6DD),
                iconColor: const Color(0xFFE6A100),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const TravelContentMenuScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // COMMUNITY MANAGEMENT
              // =================================================

              _buildManagementTile(
                icon: Icons.forum_rounded,
                title: 'Community Management',
                subtitle:
                'Review community posts and content',
                iconBackground: const Color(0xFFEAF8EE),
                iconColor: const Color(0xFF30A95A),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const CommunityManagementMenuScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // REWARDS & ACHIEVEMENTS
              // =================================================

              _buildManagementTile(
                icon: Icons.emoji_events_rounded,
                title: 'Rewards & Achievements',
                subtitle:
                'Manage rewards and achievement information',
                iconBackground: const Color(0xFFF4EDFF),
                iconColor: const Color(0xFF8E5BD9),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const RewardsAchievementsMenuScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // REPORTS
              // =================================================

              _buildManagementTile(
                icon: Icons.bar_chart_rounded,
                title: 'Reports',
                subtitle:
                'Generate and export PDF / Excel / CSV reports',
                iconBackground: const Color(0xFFEAF3FF),
                iconColor: primaryBlue,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                      const ReportsMenuScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(
                height: 28,
              ),

              // =================================================
              // LOGOUT
              // =================================================

              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed:
                  _isLoggingOut ? null : _logout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFD64545),
                    side: const BorderSide(
                      color: Color(0xFFF1B8B8),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  icon: _isLoggingOut
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFD64545),
                    ),
                  )
                      : const Icon(
                    Icons.logout_rounded,
                  ),
                  label: Text(
                    _isLoggingOut
                        ? 'Logging out...'
                        : 'Logout',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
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
                    color: Color(0xFF9AA4B5),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFCFE4FF),
            ),
          ),
          child: const Icon(
            Icons.admin_panel_settings_rounded,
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
            CrossAxisAlignment.start,
            children: [
              const Text(
                'Malaysia GO',
                style: TextStyle(
                  color: greyText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(
                height: 2,
              ),
              Text(
                'Hi, $_adminName 👋',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.verified_user_rounded,
                color: deepBlue,
                size: 16,
              ),
              SizedBox(
                width: 5,
              ),
              Text(
                'ADMIN',
                style: TextStyle(
                  color: deepBlue,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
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
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF064A86),
            Color(0xFF2E7CF6),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: deepBlue.withValues(
              alpha: 0.20,
            ),
            blurRadius: 18,
            offset: const Offset(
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
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'Admin Dashboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 7,
                ),

                const Text(
                  'Manage Malaysia GO from one place.',
                  style: TextStyle(
                    color: Color(0xFFDDEEFF),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),

                if (_adminEmail.isNotEmpty) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  Text(
                    _adminEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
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
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.14,
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.dashboard_customize_rounded,
              color: Colors.white,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE7EBF1),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 10,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 22,
            ),
          ),

          const SizedBox(
            height: 15,
          ),

          Text(
            value,
            style: const TextStyle(
              color: navy,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 3,
          ),

          Text(
            title,
            style: const TextStyle(
              color: greyText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE7EBF1),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 24,
                ),
              ),

              const SizedBox(
                width: 13,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(
                      height: 4,
                    ),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: greyText,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9DA7B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}