import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'XP_Progression.dart';
import 'database/database_link.dart';
import 'leaderboard.dart';
import 'passport_gallery_page.dart';
import 'personal_information_page.dart';
import 'password_security_page.dart';
import 'help_support_page.dart';
import 'controllers/favourtoe_places_page.dart';
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({
    super.key,
  });

  @override
  State<UserProfilePage> createState() =>
      _UserProfilePageState();
}

class _UserProfilePageState
    extends State<UserProfilePage> {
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

  bool _isLoading = true;
  bool _isLoggingOut = false;

  String _fullName = 'Explorer';
  String _email = '';
  String _role = 'user';
  String? _avatarUrl;
  int _xp = 0;

  Widget _buildQuickActionTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5EAF1)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: greyText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFA2ACBA),
              ),
            ],
          ),
        ),
      ),
    );
  }
  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  // =========================================================
  // LOAD PROFILE
  // =========================================================

  Future<void> _loadProfile() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final User? user =
          DatabaseLink.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        return;
      }

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'id, full_name, email, role, avatar_url, xp',
      )
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      if (!mounted) return;

      if (profile == null) {
        setState(() {
          _fullName = 'Explorer';
          _email = user.email ?? '';
          _role = 'user';
          _avatarUrl = null;
          _xp = 0;
          _isLoading = false;
        });

        return;
      }

      final dynamic xpValue =
      profile['xp'];

      setState(() {
        _fullName =
        profile['full_name']
            ?.toString()
            .trim()
            .isNotEmpty ==
            true
            ? profile['full_name']
            .toString()
            : 'Explorer';

        _email =
            profile['email']
                ?.toString() ??
                user.email ??
                '';

        _role =
            (profile['role']
                ?.toString() ??
                'user')
                .trim()
                .toLowerCase();

        _avatarUrl =
            profile['avatar_url']
                ?.toString();

        _xp = xpValue is int
            ? xpValue
            : int.tryParse(
          xpValue?.toString() ??
              '0',
        ) ??
            0;

        _isLoading = false;
      });
    } on PostgrestException catch (e) {
      debugPrint(
        'Profile database error: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Unable to load profile.',
      );
    } catch (e) {
      debugPrint(
        'Profile error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Something went wrong.',
      );
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> _logout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.logout_rounded,
                color: Color(0xFFD64545),
              ),
              SizedBox(width: 10),
              Text(
                'Logout',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: const Text(
            'Are you sure you want to logout from Malaysia GO?',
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
                backgroundColor: const Color(
                  0xFFD64545,
                ),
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

    if (!mounted) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      // ==========================================
      // END SUPABASE SESSION
      // ==========================================

      await DatabaseLink.client.auth.signOut();

      debugPrint(
        'SESSION AFTER LOGOUT: '
            '${DatabaseLink.client.auth.currentSession}',
      );

      if (!mounted) return;

      // ==========================================
      // REMOVE PROFILE PAGE FROM NAVIGATION STACK
      // ==========================================
      //
      // AuthGate 已经在最底层。
      // signOut 后 AuthGate 会变成 LoginPage。
      // 所以这里只需要把 push 上来的页面全部 pop 掉。
      //
      // 不要再 push 一个新的 LoginPage。

      Navigator.of(context).popUntil(
            (route) => route.isFirst,
      );
    } on AuthException catch (e) {
      debugPrint(
        'Logout AuthException: ${e.message}',
      );

      if (!mounted) return;

      _showMessage(
        'Unable to logout: ${e.message}',
      );
    } catch (e) {
      debugPrint(
        'Logout error: $e',
      );

      if (!mounted) return;

      _showMessage(
        'Unable to logout. Please try again.',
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
          const EdgeInsets.all(
            18,
          ),
          content:
          Text(message),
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
      const Color(
        0xFFF7F9FC,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
          child:
          CircularProgressIndicator(
            color:
            deepBlue,
          ),
        )
            : RefreshIndicator(
          color: deepBlue,
          onRefresh:
          _loadProfile,
          child:
          SingleChildScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),
            padding:
            const EdgeInsets
                .fromLTRB(
              20,
              14,
              20,
              32,
            ),
            child: Column(
              children: [
                // =====================================
                // TOP BAR
                // =====================================

                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration:
                      BoxDecoration(
                        color:
                        Colors
                            .white,
                        shape:
                        BoxShape
                            .circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors
                                .black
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
                      child:
                      IconButton(
                        onPressed:
                            () {
                          Navigator
                              .maybePop(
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
                        'My Profile',
                        textAlign:
                        TextAlign
                            .center,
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
                ),

                const SizedBox(
                  height: 28,
                ),

                // =====================================
                // PROFILE IMAGE
                // =====================================

                Container(
                  width: 112,
                  height: 112,
                  padding:
                  const EdgeInsets
                      .all(4),
                  decoration:
                  BoxDecoration(
                    shape:
                    BoxShape
                        .circle,
                    color:
                    Colors.white,
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFFB9E3FF,
                      ),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: deepBlue
                            .withValues(
                          alpha:
                          0.12,
                        ),
                        blurRadius:
                        18,
                        offset:
                        const Offset(
                          0,
                          7,
                        ),
                      ),
                    ],
                  ),
                  child:
                  ClipOval(
                    child:
                    _buildAvatar(),
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                // =====================================
                // NAME
                // =====================================

                Text(
                  _fullName,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    navy,
                    fontSize:
                    24,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  _email,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    greyText,
                    fontSize:
                    13,
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // =====================================
                // ROLE BADGE
                // =====================================

                Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal:
                    14,
                    vertical: 7,
                  ),
                  decoration:
                  BoxDecoration(
                    color: _role ==
                        'admin'
                        ? const Color(
                      0xFFEAF3FF,
                    )
                        : const Color(
                      0xFFFFF5D9,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      20,
                    ),
                  ),
                  child: Row(
                    mainAxisSize:
                    MainAxisSize
                        .min,
                    children: [
                      Icon(
                        _role ==
                            'admin'
                            ? Icons
                            .admin_panel_settings_rounded
                            : Icons
                            .explore_rounded,
                        color: _role ==
                            'admin'
                            ? deepBlue
                            : const Color(
                          0xFFD08A00,
                        ),
                        size: 17,
                      ),
                      const SizedBox(
                        width: 6,
                      ),
                      Text(
                        _role ==
                            'admin'
                            ? 'ADMIN'
                            : 'EXPLORER',
                        style:
                        TextStyle(
                          color: _role ==
                              'admin'
                              ? deepBlue
                              : const Color(
                            0xFFD08A00,
                          ),
                          fontSize:
                          11,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 28,
                ),

                // =====================================
                // XP CARD
                // =====================================

                InkWell(
                  onTap: () async {
                    debugPrint('Travel XP card clicked');

                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const XpProgressionPage(),
                      ),
                    );

                    if (mounted) {
                      _loadProfile();
                    }
                  },
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF064A86),
                          Color(0xFF2E7CF6),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.emoji_events_rounded,
                            color: yellow,
                            size: 29,
                          ),
                        ),

                        const SizedBox(width: 14),

                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Travel XP',
                                style: TextStyle(
                                  color: Color(0xFFDCEBFF),
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Malaysia GO Explorer',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [

                            const SizedBox(height: 4),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // leaderboard &
                const SizedBox(height: 12),


// LEADERBOARD CARD (Royal Purple Gradient)
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const LeaderboardPage()),
                    );
                  },
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF4C1D95), // Deep Violet
                          Color(0xFF7C3AED), // Vibrant Purple
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6D28D9).withOpacity(0.25),
                          blurRadius: 15,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.leaderboard_rounded,
                            color: Color(0xFFFFB800), // Gold Icon
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Leaderboard',
                                style: TextStyle(
                                  color: Color(0xFFDDD6FE),
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Top Explorers & Rank',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

// DIGITAL TRAVEL PASSPORT CARD (Emerald Green Gradient)
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const PassportGalleryPage()),
                    );
                  },
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF047857), // Forest Green
                          Color(0xFF10B981), // Vibrant Emerald
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withOpacity(0.25),
                          blurRadius: 15,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.badge_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Travel Passport',
                                style: TextStyle(
                                  color: Color(0xFFA7F3D0),
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Stamps & Travel Map',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ),
                // =====================================
                // ACCOUNT SECTION
                // =====================================

                const SizedBox(
                  height: 20, // <-- Reduce or increase this number to change top vertical height
                ),

                const Align(
                  alignment:
                  Alignment
                      .centerLeft,
                  child: Text(
                    'Account',
                    style:
                    TextStyle(
                      color:
                      navy,
                      fontSize:
                      18,
                      fontWeight:
                      FontWeight
                          .w800,
                      letterSpacing: 1.0
                    ),
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                _buildAccountTile(
                  icon:
                  Icons
                      .person_outline_rounded,
                  title:
                  'Personal Information',
                  subtitle:
                  'View your account details',
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                        const PersonalInformationPage(),
                      ),
                    );

                    if (mounted) {
                      _loadProfile();
                    }
                  },
                ),

                const SizedBox(
                  height: 10,
                ),

                _buildAccountTile(
                  icon:
                  Icons
                      .lock_outline_rounded,
                  title:
                  'Password & Security',
                  subtitle:
                  'Manage account security',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                        const PasswordSecurityPage(),
                      ),
                    );
                  },
                ),

                const SizedBox(
                  height: 10,
                ),

                _buildAccountTile(
                  icon:
                  Icons
                      .help_outline_rounded,
                  title:
                  'Help & Support',
                  subtitle:
                  'Get help with Malaysia GO',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                        const HelpSupportPage(),
                      ),
                    );
                  },
                ),

                const SizedBox(
                  height: 30,
                ),

                // =====================================
                // LOGOUT BUTTON
                // =====================================

                SizedBox(
                  width:
                  double.infinity,
                  height: 54,
                  child:
                  OutlinedButton
                      .icon(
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
                          0xFFF0BBBB,
                        ),
                        width:
                        1.2,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          27,
                        ),
                      ),
                    ),
                    icon:
                    _isLoggingOut
                        ? const SizedBox(
                      width:
                      20,
                      height:
                      20,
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
                        fontSize:
                        15,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                const SizedBox(height: 12),

// FAVOURITE PLACES CARD (Rose Gradient)
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const FavoritePlacesPage()),
                    );
                  },
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF9D174D), // Deep Rose
                          Color(0xFFE0245E), // Vibrant Rose
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFBE185D).withOpacity(0.25),
                          blurRadius: 15,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Favourites',
                                style: TextStyle(
                                  color: Color(0xFFFBCFE8),
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Saved Places',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ),
                const Text(
                  'Malaysia GO',
                  style:
                  TextStyle(
                    color:
                    Color(
                      0xFFA0A9B8,
                    ),
                    fontSize:
                    11,
                    fontWeight:
                    FontWeight
                        .w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // AVATAR
  // =========================================================

  Widget _buildAvatar() {
    if (_avatarUrl != null &&
        _avatarUrl!.trim().isNotEmpty) {
      return Image.network(
        _avatarUrl!,
        width:
        double.infinity,
        height:
        double.infinity,
        fit:
        BoxFit.cover,
        errorBuilder:
            (
            context,
            error,
            stackTrace,
            ) {
          return _defaultAvatar();
        },
      );
    }

    return _defaultAvatar();
  }

  Widget _defaultAvatar() {
    return Container(
      color:
      softBlue,
      child:
      Image.asset(
        'assets/images/glossy_tiger_explorer_mascot.png',
        fit:
        BoxFit.cover,
        errorBuilder:
            (
            context,
            error,
            stackTrace,
            ) {
          return const Icon(
            Icons.person_rounded,
            color:
            deepBlue,
            size: 54,
          );
        },
      ),
    );
  }

  // =========================================================
  // ACCOUNT TILE
  // =========================================================

  Widget _buildAccountTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color:
      Colors.white,
      borderRadius:
      BorderRadius.circular(
        18,
      ),
      child:
      InkWell(
        onTap:
        onTap,
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        child:
        Container(
          padding:
          const EdgeInsets
              .all(
            14,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius
                .circular(
              18,
            ),
            border:
            Border.all(
              color:
              const Color(
                0xFFE5EAF1,
              ),
            ),
          ),
          child:
          Row(
            children: [
              Container(
                width:
                46,
                height:
                46,
                decoration:
                BoxDecoration(
                  color:
                  softBlue,
                  borderRadius:
                  BorderRadius
                      .circular(
                    14,
                  ),
                ),
                child:
                Icon(
                  icon,
                  color:
                  deepBlue,
                ),
              ),

              const SizedBox(
                width:
                13,
              ),

              Expanded(
                child:
                Column(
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
                            .w700,
                      ),
                    ),
                    const SizedBox(
                      height:
                      3,
                    ),
                    Text(
                      subtitle,
                      style:
                      const TextStyle(
                        color:
                        greyText,
                        fontSize:
                        11.5,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons
                    .chevron_right_rounded,
                color:
                Color(
                  0xFFA2ACBA,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}