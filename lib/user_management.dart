import 'package:flutter/material.dart';

import '../../database/database_link.dart';
import 'ai_moderation_report.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState
    extends State<UserManagementScreen> {
  // ============================================================
  // MALAYSIA GO COLOURS
  // ============================================================

  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);

  static const Color background = Color(0xFFF6F7FB);
  static const Color border = Color(0xFFE7EAF0);
  static const Color greyText = Color(0xFF7A8499);
  static const Color lightBlue = Color(0xFFEAF3FF);
  static const Color lightYellow = Color(0xFFFFF6DD);

  bool _isLoading = true;

  List<Map<String, dynamic>> _users = [];

  String _searchQuery = '';

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  // ============================================================
  // FETCH ALL USERS
  // ============================================================

  Future<void> _fetchUsers() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await DatabaseLink.client
          .from('profiles')
          .select(
        'id, full_name, email, role, xp, is_active, '
            'created_at, updated_at',
      )
          .order(
        'created_at',
        ascending: false,
      );

      debugPrint(
        'USER MANAGEMENT: Loaded ${response.length} profiles',
      );

      if (!mounted) return;

      setState(() {
        _users =
        List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'USER MANAGEMENT FETCH ERROR: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showSnackBar(
        'Failed to load users: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // CURRENT LOGGED-IN USER
  // ============================================================

  String? get _currentUserId {
    return DatabaseLink.client.auth.currentUser?.id;
  }

  // ============================================================
  // FILTER USERS
  // ============================================================

  List<Map<String, dynamic>> get _filteredUsers {
    final query =
    _searchQuery.trim().toLowerCase();

    if (query.isEmpty) {
      return _users;
    }

    return _users.where((user) {
      final name =
          user['full_name']
              ?.toString()
              .toLowerCase() ??
              '';

      final email =
          user['email']
              ?.toString()
              .toLowerCase() ??
              '';

      final role =
          user['role']
              ?.toString()
              .toLowerCase() ??
              '';

      return name.contains(query) ||
          email.contains(query) ||
          role.contains(query);
    }).toList();
  }

  // ============================================================
  // DEACTIVATE USER
  // ============================================================

  Future<void> _deactivateUser(
      Map<String, dynamic> user,
      ) async {
    final userId =
    user['id']?.toString();

    if (userId == null || userId.isEmpty) {
      _showSnackBar(
        'Invalid user ID.',
        isError: true,
      );
      return;
    }

    // Prevent admin from deactivating themselves.
    if (userId == _currentUserId) {
      _showSnackBar(
        'You cannot deactivate your own admin account.',
        isError: true,
      );
      return;
    }

    final userName =
    user['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? user['full_name'].toString()
        : 'this user';

    final confirm =
    await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Deactivate User',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: navy,
            ),
          ),
          content: Text(
            'Are you sure you want to deactivate '
                '$userName?\n\n'
                'The account will become inactive, but '
                'the user profile, XP, travel history, '
                'posts, comments and other records will '
                'be retained.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  ctx,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(
                  ctx,
                  true,
                );
              },
              child: const Text(
                'Deactivate',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final result =
      await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': false,
        'updated_at':
        DateTime.now()
            .toIso8601String(),
      })
          .eq(
        'id',
        userId,
      )
          .select();

      debugPrint(
        'DEACTIVATE RESULT: $result',
      );

      if (result.isEmpty) {
        if (!mounted) return;

        _showSnackBar(
          'User was not updated. '
              'Please check your Supabase RLS policies.',
          isError: true,
        );
        return;
      }

      if (!mounted) return;

      _showSnackBar(
        'User account deactivated.',
      );

      await _fetchUsers();
    } catch (e) {
      debugPrint(
        'DEACTIVATE ERROR: $e',
      );

      if (!mounted) return;

      _showSnackBar(
        'Failed to deactivate user: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // REACTIVATE USER
  // ============================================================

  Future<void> _reactivateUser(
      Map<String, dynamic> user,
      ) async {
    final userId =
    user['id']?.toString();

    if (userId == null || userId.isEmpty) {
      _showSnackBar(
        'Invalid user ID.',
        isError: true,
      );
      return;
    }

    final userName =
    user['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? user['full_name'].toString()
        : 'this user';

    final confirm =
    await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Reactivate User',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: navy,
            ),
          ),
          content: Text(
            'Reactivate $userName?\n\n'
                'The user will be allowed to access '
                'the application again. Existing data '
                'will remain unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  ctx,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(
                  ctx,
                  true,
                );
              },
              child: const Text(
                'Reactivate',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final result =
      await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': true,
        'updated_at':
        DateTime.now()
            .toIso8601String(),
      })
          .eq(
        'id',
        userId,
      )
          .select();

      debugPrint(
        'REACTIVATE RESULT: $result',
      );

      if (result.isEmpty) {
        if (!mounted) return;

        _showSnackBar(
          'User was not updated. '
              'Please check your Supabase RLS policies.',
          isError: true,
        );
        return;
      }

      if (!mounted) return;

      _showSnackBar(
        'User account reactivated.',
      );

      await _fetchUsers();
    } catch (e) {
      debugPrint(
        'REACTIVATE ERROR: $e',
      );

      if (!mounted) return;

      _showSnackBar(
        'Failed to reactivate user: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // AI MODERATION REPORT
  // ============================================================

  Future<void> _openAiModerationReport(
      Map<String, dynamic> user,
      ) async {
    final result =
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AiModerationReportScreen(
              user: user,
            ),
      ),
    );

    if (result == true) {
      await _fetchUsers();
    }
  }

  // ============================================================
  // TRAVEL HISTORY
  // ============================================================

  void _viewTravelHistory(
      Map<String, dynamic> user,
      ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (ctx) {
        return _UserTravelHistorySheet(
          user: user,
        );
      },
    );
  }

  // ============================================================
  // USER DETAILS
  // ============================================================

  void _showUserDetails(
      Map<String, dynamic> user,
      ) {
    final name =
    user['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? user['full_name'].toString()
        : 'Unnamed User';

    final email =
        user['email']?.toString() ??
            '-';

    final role =
        user['role']?.toString() ??
            '-';

    final xp =
        user['xp']?.toString() ??
            '0';

    final isActive =
        user['is_active'] == true;

    final createdAt =
        user['created_at']?.toString() ??
            '-';

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'User Details',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: navy,
            ),
          ),
          content:
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                _detailRow(
                  'Name',
                  name,
                ),
                _detailRow(
                  'Email',
                  email,
                ),
                _detailRow(
                  'Role',
                  role.toUpperCase(),
                ),
                _detailRow(
                  'XP',
                  xp,
                ),
                _detailRow(
                  'Status',
                  isActive
                      ? 'Active'
                      : 'Inactive',
                ),
                _detailRow(
                  'Created',
                  _formatDate(
                    createdAt,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text(
                'Close',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(
      String label,
      String value,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 12,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 75,
            child: Text(
              label,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.w700,
                color: greyText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.w600,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(
      String value,
      ) {
    try {
      final date =
      DateTime.parse(value);

      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year}';
    } catch (_) {
      return value;
    }
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showSnackBar(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError
              ? Colors.red
              : deepBlue,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  // ============================================================
  // USER CARD
  // ============================================================

  Widget _buildUserCard(
      Map<String, dynamic> user,
      ) {
    final userId =
    user['id']?.toString();

    final fullName =
    user['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? user['full_name'].toString()
        : 'Unnamed User';

    final email =
        user['email']?.toString() ??
            'No email';

    final role =
        user['role']
            ?.toString()
            .trim()
            .toLowerCase() ??
            'user';

    final xp =
        user['xp'] ?? 0;

    final isAdmin =
        role == 'admin';

    final isActive =
        user['is_active'] == true;

    final isCurrentUser =
        userId != null &&
            userId == _currentUserId;

    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),
      decoration:
      BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(16),
        border: Border.all(
          color: border,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withValues(
              alpha: 0.03,
            ),
            blurRadius: 8,
            offset:
            const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding:
        const EdgeInsets.all(15),
        child: Row(
          children: [
            // ==================================================
            // AVATAR
            // ==================================================

            Container(
              width: 52,
              height: 52,
              decoration:
              BoxDecoration(
                color: !isActive
                    ? Colors
                    .grey
                    .shade200
                    : isAdmin
                    ? primaryBlue
                    : lightBlue,
                shape:
                BoxShape.circle,
              ),
              child: Icon(
                isAdmin
                    ? Icons
                    .admin_panel_settings_rounded
                    : Icons
                    .person_rounded,
                color: !isActive
                    ? greyText
                    : isAdmin
                    ? Colors.white
                    : primaryBlue,
                size: 27,
              ),
            ),

            const SizedBox(
              width: 14,
            ),

            // ==================================================
            // DETAILS
            // ==================================================

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            fontSize: 15,
                            fontWeight:
                            FontWeight.w800,
                            color: navy,
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: 7,
                      ),
                      _buildStatusBadge(
                        isActive,
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 4,
                  ),

                  Text(
                    email,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      fontSize: 12,
                      color: greyText,
                    ),
                  ),

                  const SizedBox(
                    height: 7,
                  ),

                  Row(
                    children: [
                      _buildRoleBadge(
                        role,
                        isAdmin,
                      ),
                      const SizedBox(
                        width: 7,
                      ),
                      _buildXpBadge(
                        xp,
                      ),
                    ],
                  ),

                  if (isCurrentUser)
                    const Padding(
                      padding:
                      EdgeInsets.only(
                        top: 6,
                      ),
                      child: Text(
                        'Current account',
                        style:
                        TextStyle(
                          fontSize: 10,
                          fontWeight:
                          FontWeight.w700,
                          color:
                          primaryBlue,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ==================================================
            // MENU
            // ==================================================

            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: greyText,
              ),
              onSelected:
                  (value) {
                switch (value) {
                  case 'view':
                    _showUserDetails(
                      user,
                    );
                    break;

                  case 'history':
                    _viewTravelHistory(
                      user,
                    );
                    break;

                  case 'ai_moderation':
                    _openAiModerationReport(
                      user,
                    );
                    break;

                  case 'deactivate':
                    _deactivateUser(
                      user,
                    );
                    break;

                  case 'reactivate':
                    _reactivateUser(
                      user,
                    );
                    break;
                }
              },
              itemBuilder:
                  (context) {
                final items =
                <PopupMenuEntry<
                    String>>[
                  const PopupMenuItem<
                      String>(
                    value: 'view',
                    child: Row(
                      children: [
                        Icon(
                          Icons
                              .visibility_outlined,
                          size: 20,
                        ),
                        SizedBox(
                          width: 10,
                        ),
                        Text(
                          'View Details',
                        ),
                      ],
                    ),
                  ),

                  const PopupMenuItem<
                      String>(
                    value: 'history',
                    child: Row(
                      children: [
                        Icon(
                          Icons
                              .travel_explore_outlined,
                          size: 20,
                        ),
                        SizedBox(
                          width: 10,
                        ),
                        Text(
                          'View Travel History',
                        ),
                      ],
                    ),
                  ),

                  const PopupMenuItem<
                      String>(
                    value:
                    'ai_moderation',
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 20,
                          color:
                          primaryBlue,
                        ),
                        SizedBox(
                          width: 10,
                        ),
                        Text(
                          'AI Moderation Report',
                        ),
                      ],
                    ),
                  ),
                ];

                // ==================================================
                // ACCOUNT STATUS ACTION
                // ==================================================

                // Admin cannot modify their
                // own account.
                if (!isCurrentUser) {
                  if (isActive) {
                    items.add(
                      const PopupMenuItem<
                          String>(
                        value:
                        'deactivate',
                        child: Row(
                          children: [
                            Icon(
                              Icons
                                  .person_off_outlined,
                              size: 20,
                              color:
                              Colors.red,
                            ),
                            SizedBox(
                              width: 10,
                            ),
                            Text(
                              'Deactivate User',
                              style:
                              TextStyle(
                                color:
                                Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  } else {
                    items.add(
                      const PopupMenuItem<
                          String>(
                        value:
                        'reactivate',
                        child: Row(
                          children: [
                            Icon(
                              Icons
                                  .person_add_alt_1_outlined,
                              size: 20,
                              color:
                              primaryBlue,
                            ),
                            SizedBox(
                              width: 10,
                            ),
                            Text(
                              'Reactivate User',
                              style:
                              TextStyle(
                                color:
                                primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                }

                return items;
              },
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // STATUS BADGE
  // ============================================================

  Widget _buildStatusBadge(
      bool isActive,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration:
      BoxDecoration(
        color: isActive
            ? const Color(
          0xFFE8F7EE,
        )
            : const Color(
          0xFFFFEAEA,
        ),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Text(
        isActive
            ? 'ACTIVE'
            : 'INACTIVE',
        style: TextStyle(
          fontSize: 9,
          fontWeight:
          FontWeight.w800,
          color: isActive
              ? const Color(
            0xFF218739,
          )
              : Colors.red,
        ),
      ),
    );
  }

  // ============================================================
  // ROLE BADGE
  // ============================================================

  Widget _buildRoleBadge(
      String role,
      bool isAdmin,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration:
      BoxDecoration(
        color: isAdmin
            ? lightYellow
            : lightBlue,
        borderRadius:
        BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            isAdmin
                ? Icons
                .admin_panel_settings_rounded
                : Icons
                .person_outline_rounded,
            size: 12,
            color: isAdmin
                ? const Color(
              0xFF9A6A00,
            )
                : primaryBlue,
          ),
          const SizedBox(
            width: 4,
          ),
          Text(
            isAdmin
                ? 'ADMIN'
                : 'USER',
            style: TextStyle(
              fontSize: 9,
              fontWeight:
              FontWeight.w800,
              color: isAdmin
                  ? const Color(
                0xFF9A6A00,
              )
                  : primaryBlue,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // XP BADGE
  // ============================================================

  Widget _buildXpBadge(
      dynamic xp,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.grey.shade100,
        borderRadius:
        BorderRadius.circular(8),
      ),
      child: Text(
        '$xp XP',
        style:
        const TextStyle(
          fontSize: 9,
          fontWeight:
          FontWeight.w800,
          color: navy,
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final users =
        _filteredUsers;

    final totalUsers =
        _users.length;

    final normalUsers =
        _users.where((user) {
          final role =
              user['role']
                  ?.toString()
                  .trim()
                  .toLowerCase() ??
                  'user';

          return role != 'admin';
        }).length;

    final adminUsers =
        _users.where((user) {
          final role =
              user['role']
                  ?.toString()
                  .trim()
                  .toLowerCase() ??
                  '';

          return role == 'admin';
        }).length;

    return Scaffold(
      backgroundColor:
      background,

      // ========================================================
      // APP BAR + BACK ARROW
      // ========================================================

      appBar: AppBar(
        backgroundColor:
        Colors.white,
        elevation: 0.5,
        leading:
        IconButton(
          icon:
          const Icon(
            Icons
                .arrow_back_rounded,
            color: navy,
          ),
          onPressed: () {
            Navigator.pop(
              context,
            );
          },
        ),
        title:
        const Text(
          'User Management',
          style:
          TextStyle(
            color: navy,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),

      // ========================================================
      // BODY
      // ========================================================

      body: SafeArea(
        child:
        RefreshIndicator(
          onRefresh:
          _fetchUsers,
          color:
          primaryBlue,
          child:
          CustomScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),
            slivers: [
              // ==================================================
              // HEADER
              // ==================================================

              SliverToBoxAdapter(
                child:
                Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    10,
                  ),
                  child:
                  Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Manage Users',
                        style:
                        TextStyle(
                          fontSize:
                          22,
                          fontWeight:
                          FontWeight.w900,
                          color:
                          navy,
                        ),
                      ),

                      const SizedBox(
                        height: 5,
                      ),

                      const Text(
                        'Manage user accounts, travel history and account status.',
                        style:
                        TextStyle(
                          fontSize:
                          13,
                          color:
                          greyText,
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      // ========================================
                      // SEARCH
                      // ========================================

                      TextField(
                        onChanged:
                            (value) {
                          setState(() {
                            _searchQuery =
                                value;
                          });
                        },
                        decoration:
                        InputDecoration(
                          hintText:
                          'Search name, email or role...',
                          prefixIcon:
                          const Icon(
                            Icons
                                .search_rounded,
                            color:
                            greyText,
                          ),
                          filled:
                          true,
                          fillColor:
                          Colors.white,
                          contentPadding:
                          const EdgeInsets
                              .symmetric(
                            horizontal:
                            16,
                            vertical:
                            14,
                          ),
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              14,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              border,
                            ),
                          ),
                          enabledBorder:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              14,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              border,
                            ),
                          ),
                          focusedBorder:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              14,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              primaryBlue,
                              width:
                              1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      // ========================================
                      // STATISTICS
                      // ========================================

                      Row(
                        children: [
                          Expanded(
                            child:
                            _buildStatCard(
                              title:
                              'Total',
                              value:
                              totalUsers
                                  .toString(),
                              icon:
                              Icons
                                  .people_alt_outlined,
                              backgroundColor:
                              lightBlue,
                              iconColor:
                              primaryBlue,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          Expanded(
                            child:
                            _buildStatCard(
                              title:
                              'Users',
                              value:
                              normalUsers
                                  .toString(),
                              icon:
                              Icons
                                  .person_outline_rounded,
                              backgroundColor:
                              lightBlue,
                              iconColor:
                              primaryBlue,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          Expanded(
                            child:
                            _buildStatCard(
                              title:
                              'Admins',
                              value:
                              adminUsers
                                  .toString(),
                              icon:
                              Icons
                                  .admin_panel_settings_outlined,
                              backgroundColor:
                              lightYellow,
                              iconColor:
                              const Color(
                                0xFF9A6A00,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // ==================================================
              // LOADING
              // ==================================================

              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody:
                  false,
                  child:
                  Center(
                    child:
                    CircularProgressIndicator(
                      color:
                      primaryBlue,
                    ),
                  ),
                )

              // ==================================================
              // EMPTY
              // ==================================================

              else if (users.isEmpty)
                SliverFillRemaining(
                  hasScrollBody:
                  false,
                  child:
                  _buildEmptyState(),
                )

              // ==================================================
              // USER LIST
              // ==================================================

              else
                SliverPadding(
                  padding:
                  const EdgeInsets
                      .fromLTRB(
                    20,
                    8,
                    20,
                    30,
                  ),
                  sliver:
                  SliverList(
                    delegate:
                    SliverChildBuilderDelegate(
                          (context,
                          index) {
                        return _buildUserCard(
                          users[
                          index],
                        );
                      },
                      childCount:
                      users.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STAT CARD
  // ============================================================

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color backgroundColor,
    required Color iconColor,
  }) {
    return Container(
      padding:
      const EdgeInsets.all(12),
      decoration:
      BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(14),
        border: Border.all(
          color: border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration:
            BoxDecoration(
              color:
              backgroundColor,
              borderRadius:
              BorderRadius.circular(
                9,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: iconColor,
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          Text(
            value,
            style:
            const TextStyle(
              fontSize: 19,
              fontWeight:
              FontWeight.w900,
              color: navy,
            ),
          ),

          const SizedBox(
            height: 1,
          ),

          Text(
            title,
            style:
            const TextStyle(
              fontSize: 10,
              fontWeight:
              FontWeight.w600,
              color: greyText,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration:
              BoxDecoration(
                color: lightBlue,
                borderRadius:
                BorderRadius.circular(
                  20,
                ),
              ),
              child:
              const Icon(
                Icons
                    .people_outline_rounded,
                size: 36,
                color:
                primaryBlue,
              ),
            ),

            const SizedBox(
              height: 16,
            ),

            Text(
              _searchQuery.isEmpty
                  ? 'No users found'
                  : 'No matching users',
              style:
              const TextStyle(
                fontSize: 18,
                fontWeight:
                FontWeight.w800,
                color: navy,
              ),
            ),

            const SizedBox(
              height: 6,
            ),

            Text(
              _searchQuery.isEmpty
                  ? 'There are no profiles available.'
                  : 'Try a different name, email or role.',
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color: greyText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TRAVEL HISTORY SHEET
// ============================================================================

class _UserTravelHistorySheet
    extends StatefulWidget {
  final Map<String, dynamic> user;

  const _UserTravelHistorySheet({
    required this.user,
  });

  @override
  State<_UserTravelHistorySheet>
  createState() =>
      _UserTravelHistorySheetState();
}

class _UserTravelHistorySheetState
    extends State<
        _UserTravelHistorySheet> {
  bool _loading = true;

  List<Map<String, dynamic>>
  _trips = [];

  List<Map<String, dynamic>>
  _checkins = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  // ============================================================
  // LOAD HISTORY
  // ============================================================

  Future<void> _loadHistory() async {
    try {
      final userId =
      widget.user['id'];

      final tripsRes =
      await DatabaseLink.client
          .from('trips')
          .select('*')
          .eq(
        'user_id',
        userId,
      );

      final checkinsRes =
      await DatabaseLink.client
          .from('trip_checkins')
          .select('*')
          .eq(
        'user_id',
        userId,
      );

      if (!mounted) return;

      setState(() {
        _trips =
        List<
            Map<String,
                dynamic>>.from(
          tripsRes,
        );

        _checkins =
        List<
            Map<String,
                dynamic>>.from(
          checkinsRes,
        );

        _loading = false;
      });
    } catch (e) {
      debugPrint(
        'TRAVEL HISTORY ERROR: $e',
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to load travel history: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // BUILD HISTORY SHEET
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final userName =
    widget.user['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? widget.user['full_name']
        .toString()
        : 'User';

    return Container(
      height:
      MediaQuery.of(context)
          .size
          .height *
          0.75,
      padding:
      const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          // ======================================================
          // TITLE
          // ======================================================

          const Text(
            'Travel Passport History',
            style:
            TextStyle(
              fontSize: 18,
              fontWeight:
              FontWeight.w800,
              color:
              _UserManagementScreenState
                  .navy,
            ),
          ),

          const SizedBox(
            height: 4,
          ),

          Text(
            userName,
            style:
            const TextStyle(
              fontSize: 13,
              color:
              _UserManagementScreenState
                  .greyText,
            ),
          ),

          const SizedBox(
            height: 16,
          ),

          // ======================================================
          // CONTENT
          // ======================================================

          Expanded(
            child: _loading
                ? const Center(
              child:
              CircularProgressIndicator(
                color:
                _UserManagementScreenState
                    .primaryBlue,
              ),
            )
                : ListView(
              children: [
                // ==========================================
                // TRIPS
                // ==========================================

                const Text(
                  'Planned & Completed Trips',
                  style:
                  TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    color:
                    _UserManagementScreenState
                        .navy,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                if (_trips.isEmpty)
                  const Text(
                    'No trips recorded.',
                    style:
                    TextStyle(
                      color:
                      Colors.grey,
                    ),
                  ),

                ..._trips.map(
                      (trip) {
                    return Card(
                      margin:
                      const EdgeInsets
                          .only(
                        bottom:
                        8,
                      ),
                      child:
                      ListTile(
                        leading:
                        const Icon(
                          Icons
                              .luggage_outlined,
                          color:
                          _UserManagementScreenState
                              .primaryBlue,
                        ),
                        title:
                        Text(
                          trip['trip_name']
                              ?.toString() ??
                              'Trip',
                          style:
                          const TextStyle(
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                        subtitle:
                        Text(
                          '${trip['destination_city'] ?? 'Unknown'}'
                              ' • Status: '
                              '${trip['status'] ?? 'Unknown'}',
                        ),
                        trailing:
                        Text(
                          '${trip['duration_days'] ?? 0} Days',
                          style:
                          const TextStyle(
                            fontWeight:
                            FontWeight.w700,
                            color:
                            _UserManagementScreenState
                                .navy,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==========================================
                // CHECK-INS
                // ==========================================

                const Text(
                  'Verified Check-ins',
                  style:
                  TextStyle(
                    fontWeight:
                    FontWeight.w800,
                    color:
                    _UserManagementScreenState
                        .navy,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                if (_checkins.isEmpty)
                  const Text(
                    'No check-ins recorded.',
                    style:
                    TextStyle(
                      color:
                      Colors.grey,
                    ),
                  ),

                ..._checkins.map(
                      (checkin) {
                    return Card(
                      margin:
                      const EdgeInsets
                          .only(
                        bottom:
                        8,
                      ),
                      child:
                      ListTile(
                        leading:
                        const Icon(
                          Icons
                              .verified_rounded,
                          color:
                          Colors.green,
                        ),
                        title:
                        Text(
                          'Check-in ID: '
                              '${_shortenId(checkin['id'])}',
                          style:
                          const TextStyle(
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                        subtitle:
                        Text(
                          'Checked in at: '
                              '${checkin['checked_in_at'] ?? 'Unknown'}',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SHORTEN ID
  // ============================================================

  String _shortenId(
      dynamic id,
      ) {
    if (id == null) {
      return 'Unknown';
    }

    final value =
    id.toString();

    if (value.length <= 8) {
      return value;
    }

    return '${value.substring(0, 8)}...';
  }
}