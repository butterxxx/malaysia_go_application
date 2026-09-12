import 'package:flutter/material.dart';
import '../../database/database_link.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);

  bool _isLoading = true;
  List<Map<String, dynamic>> _users = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final response = await DatabaseLink.client
          .from('profiles')
          .select('*')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _users = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Error loading users: $e');
      }
    }
  }

  Future<void> _updateRole(
      String userId,
      String currentRole,
      ) async {
    final newRole = currentRole == 'admin' ? 'user' : 'admin';

    try {
      await DatabaseLink.client
          .from('profiles')
          .update({
        'role': newRole,
        'updated_at': DateTime.now().toIso8601String(),
      })
          .eq('id', userId);

      if (mounted) {
        _showSnackBar('User role updated to $newRole');
        await _fetchUsers();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to update role: $e');
      }
    }
  }

  Future<void> _deleteUser(String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deactivate User'),
        content: const Text(
          'Are you sure you want to deactivate this account?\n\n'
              'The account will become inactive, but the user profile, '
              'XP, and travel history will be retained.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final result = await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': false,
        'updated_at': DateTime.now().toIso8601String(),
      })
          .eq('id', userId)
          .select();

      debugPrint('DEACTIVATE RESULT: $result');

      if (result.isEmpty) {
        if (mounted) {
          _showSnackBar(
            'User was not updated. Check Supabase RLS policies.',
          );
        }
        return;
      }

      if (mounted) {
        _showSnackBar('User account deactivated.');
        await _fetchUsers();
      }
    } catch (e) {
      debugPrint('DEACTIVATE ERROR: $e');

      if (mounted) {
        _showSnackBar('Failed to deactivate user: $e');
      }
    }
  }

  Future<void> _reactivateUser(String userId) async {
    try {
      final result = await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': true,
        'updated_at': DateTime.now().toIso8601String(),
      })
          .eq('id', userId)
          .select();

      debugPrint('REACTIVATE RESULT: $result');

      if (result.isEmpty) {
        if (mounted) {
          _showSnackBar(
            'User was not updated. Check Supabase RLS policies.',
          );
        }
        return;
      }

      if (mounted) {
        _showSnackBar('User account reactivated.');
        await _fetchUsers();
      }
    } catch (e) {
      debugPrint('REACTIVATE ERROR: $e');

      if (mounted) {
        _showSnackBar('Failed to reactivate user: $e');
      }
    }
  }

  void _viewTravelHistory(Map<String, dynamic> user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (ctx) => _UserTravelHistorySheet(
        user: user,
      ),
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredUsers = _users.where((u) {
      final name = (u['full_name'] ?? '')
          .toString()
          .toLowerCase();

      final email = (u['email'] ?? '')
          .toString()
          .toLowerCase();

      final query = _searchQuery.toLowerCase();

      return name.contains(query) || email.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text(
          'User Management',
          style: TextStyle(
            color: navy,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(
          color: navy,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search users by name or email...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: greyText,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFFE7EBF1),
                  ),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : RefreshIndicator(
              onRefresh: _fetchUsers,
              child: filteredUsers.isEmpty
                  ? ListView(
                children: const [
                  SizedBox(
                    height: 250,
                    child: Center(
                      child: Text(
                        'No users found.',
                      ),
                    ),
                  ),
                ],
              )
                  : ListView.builder(
                itemCount: filteredUsers.length,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemBuilder: (context, index) {
                  final user = filteredUsers[index];

                  final isAdmin =
                      user['role'] == 'admin';

                  final isActive =
                      user['is_active'] ?? true;

                  final fullName =
                  (user['full_name'] ??
                      'Unnamed User')
                      .toString();

                  final email =
                  (user['email'] ??
                      'No Email')
                      .toString();

                  final xp = user['xp'] ?? 0;

                  return Card(
                    margin: const EdgeInsets.only(
                      bottom: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(16),
                    ),
                    elevation: 1,
                    child: ListTile(
                      contentPadding:
                      const EdgeInsets.all(12),
                      leading: CircleAvatar(
                        backgroundColor: !isActive
                            ? Colors.red.shade100
                            : isAdmin
                            ? primaryBlue
                            : const Color(
                          0xFFEAF3FF,
                        ),
                        child: Text(
                          fullName.isNotEmpty
                              ? fullName[0]
                              .toUpperCase()
                              : 'U',
                          style: TextStyle(
                            color: !isActive
                                ? Colors.red
                                : isAdmin
                                ? Colors.white
                                : primaryBlue,
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              fullName,
                              style: const TextStyle(
                                fontWeight:
                                FontWeight.bold,
                                color: navy,
                              ),
                            ),
                          ),
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: !isActive
                                  ? Colors.red.shade50
                                  : isAdmin
                                  ? const Color(
                                0xFFEAF3FF,
                              )
                                  : Colors.grey
                                  .shade200,
                              borderRadius:
                              BorderRadius.circular(
                                8,
                              ),
                            ),
                            child: Text(
                              !isActive
                                  ? 'INACTIVE'
                                  : isAdmin
                                  ? 'ADMIN'
                                  : 'USER',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight:
                                FontWeight.bold,
                                color: !isActive
                                    ? Colors.red
                                    : isAdmin
                                    ? primaryBlue
                                    : greyText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding:
                        const EdgeInsets.only(
                          top: 4,
                        ),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              email,
                              style:
                              const TextStyle(
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'XP Points: $xp',
                              style:
                              const TextStyle(
                                fontSize: 11,
                                color: primaryBlue,
                                fontWeight:
                                FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      trailing:
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'role') {
                            _updateRole(
                              user['id'],
                              user['role'] ?? 'user',
                            );
                          }

                          if (value == 'history') {
                            _viewTravelHistory(user);
                          }

                          if (value == 'delete' &&
                              isActive) {
                            _deleteUser(user['id']);
                          }

                          if (value == 'reactivate') {
                            _reactivateUser(
                              user['id'],
                            );
                          }
                        },
                        itemBuilder: (ctx) => [
                          PopupMenuItem(
                            value: 'role',
                            child: Text(
                              isAdmin
                                  ? 'Demote to User'
                                  : 'Promote to Admin',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'history',
                            child: Text(
                              'View Travel History',
                            ),
                          ),
                          PopupMenuItem(
                            value: isActive
                                ? 'delete'
                                : 'reactivate',
                            child: Text(
                              isActive
                                  ? 'Deactivate User'
                                  : 'Reactivate User',
                              style: TextStyle(
                                color: isActive
                                    ? Colors.red
                                    : Colors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserTravelHistorySheet extends StatefulWidget {
  final Map<String, dynamic> user;

  const _UserTravelHistorySheet({
    required this.user,
  });

  @override
  State<_UserTravelHistorySheet> createState() =>
      _UserTravelHistorySheetState();
}

class _UserTravelHistorySheetState
    extends State<_UserTravelHistorySheet> {
  bool _loading = true;

  List<Map<String, dynamic>> _trips = [];
  List<Map<String, dynamic>> _checkins = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final userId = widget.user['id'];

      final tripsRes = await DatabaseLink.client
          .from('trips')
          .select('*')
          .eq('user_id', userId);

      final checkinsRes = await DatabaseLink.client
          .from('trip_checkins')
          .select('*')
          .eq('user_id', userId);

      if (mounted) {
        setState(() {
          _trips =
          List<Map<String, dynamic>>.from(tripsRes);

          _checkins =
          List<Map<String, dynamic>>.from(checkinsRes);

          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('TRAVEL HISTORY ERROR: $e');

      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Travel Passport History - '
                '${widget.user['full_name'] ?? 'User'}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF102257),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _loading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : ListView(
              children: [
                const Text(
                  'Planned & Completed Trips',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (_trips.isEmpty)
                  const Text(
                    'No trips recorded.',
                    style: TextStyle(
                      color: Colors.grey,
                    ),
                  ),
                ..._trips.map(
                      (t) => Card(
                    child: ListTile(
                      title: Text(
                        t['trip_name'] ?? 'Trip',
                      ),
                      subtitle: Text(
                        '${t['destination_city'] ?? 'Unknown'}'
                            ' • Status: '
                            '${t['status'] ?? 'Unknown'}',
                      ),
                      trailing: Text(
                        '${t['duration_days'] ?? 0} Days',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Verified Check-ins',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (_checkins.isEmpty)
                  const Text(
                    'No check-ins recorded.',
                    style: TextStyle(
                      color: Colors.grey,
                    ),
                  ),
                ..._checkins.map(
                      (c) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.verified,
                        color: Colors.green,
                      ),
                      title: Text(
                        'Check-in ID: ${_shortenId(c['id'])}',
                      ),
                      subtitle: Text(
                        'Checked in at: '
                            '${c['checked_in_at'] ?? 'Unknown'}',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _shortenId(dynamic id) {
    if (id == null) {
      return 'Unknown';
    }

    final value = id.toString();

    if (value.length <= 8) {
      return value;
    }

    return '${value.substring(0, 8)}...';
  }
}