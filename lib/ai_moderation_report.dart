import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_moderation_service.dart';
import 'database/database_link.dart';

class AiModerationReportScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const AiModerationReportScreen({
    super.key,
    required this.user,
  });

  @override
  State<AiModerationReportScreen> createState() =>
      _AiModerationReportScreenState();
}

class _AiModerationReportScreenState
    extends State<AiModerationReportScreen> {
  bool _loading = true;
  bool _runningAi = false;

  List<Map<String, dynamic>> _reports = [];

  UserBehaviourAnalysis? _analysis;

  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  String get userId {
    return widget.user['id']?.toString() ?? '';
  }

  String get userName {
    return widget.user['full_name']?.toString() ??
        'Unknown User';
  }

  Future<void> _loadReports() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await DatabaseLink.client
          .from('ai_moderation')
          .select('*')
          .eq('user_id', userId)
          .order(
        'created_at',
        ascending: false,
      );

      if (!mounted) return;

      setState(() {
        _reports =
        List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _loadPosts() async {
    final response = await DatabaseLink.client
        .from('posts')
        .select('*')
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> _loadComments() async {
    final response = await DatabaseLink.client
        .from('comments')
        .select('*')
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>>
  _loadModerationHistory() async {
    final response = await DatabaseLink.client
        .from('ai_moderation')
        .select(
      '''
          content_id,
          content_type,
          risk_score,
          risk_level,
          detected_categories,
          reason,
          admin_action,
          created_at
          ''',
    )
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    )
        .limit(50);

    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> _loadCheckins() async {
    final response = await DatabaseLink.client
        .from('xp_checkins')
        .select('*')
        .eq('user_id', userId)
        .order(
      'checked_in_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>>
  _loadEventAttendance() async {
    final response = await DatabaseLink.client
        .from('event_attendance')
        .select('*')
        .eq('user_id', userId)
        .order(
      'checked_in_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> _loadTrips() async {
    final response = await DatabaseLink.client
        .from('trips')
        .select('*')
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _runAiModeration() async {
    if (userId.isEmpty) {
      _showMessage('Invalid user ID.');
      return;
    }

    setState(() {
      _runningAi = true;
      _error = null;
      _analysis = null;
    });

    try {
      debugPrint(
        '========== AI USER BEHAVIOUR ANALYSIS ==========',
      );

      debugPrint('User ID: $userId');

      final posts = await _loadPosts();

      debugPrint(
        'Posts: ${posts.length}',
      );

      final comments = await _loadComments();

      debugPrint(
        'Comments: ${comments.length}',
      );

      final moderationHistory =
      await _loadModerationHistory();

      debugPrint(
        'Previous moderation records: '
            '${moderationHistory.length}',
      );

      final checkins = await _loadCheckins();

      debugPrint(
        'XP check-ins: ${checkins.length}',
      );

      final eventAttendance =
      await _loadEventAttendance();

      debugPrint(
        'Event attendance: '
            '${eventAttendance.length}',
      );

      final trips = await _loadTrips();

      debugPrint(
        'Trips: ${trips.length}',
      );

      final profile = {
        'id': widget.user['id'],
        'full_name': widget.user['full_name'],
        'role': widget.user['role'],
        'is_active': widget.user['is_active'],
        'xp': widget.user['xp'],
        'points': widget.user['points'],
        'ai_flag_count':
        widget.user['ai_flag_count'],
        'created_at':
        widget.user['created_at'],
      };

      final service = AiModerationService();

      final analysis =
      await service.analyseUserBehaviour(
        userId: userId,
        profile: profile,
        posts: posts,
        comments: comments,
        moderationHistory: moderationHistory,
        checkins: checkins,
        eventAttendance: eventAttendance,
        trips: trips,
      );

      debugPrint(
        'Overall risk: '
            '${analysis.overallUserRisk}',
      );

      debugPrint(
        'Behaviour score: '
            '${analysis.behaviourScore}',
      );

      debugPrint(
        'Post results: '
            '${analysis.postResults.length}',
      );

      debugPrint(
        'Comment results: '
            '${analysis.commentResults.length}',
      );

      await service.saveAllResults(
        userId: userId,
        analysis: analysis,
      );

      if (!mounted) return;

      setState(() {
        _analysis = analysis;
        _runningAi = false;
      });

      await _loadReports();

      if (!mounted) return;

      _showMessage(
        'AI behaviour analysis completed.',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'AI moderation error: $e',
      );

      debugPrint(
        stackTrace.toString(),
      );

      if (!mounted) return;

      setState(() {
        _runningAi = false;
        _error = e.toString();
      });

      _showMessage(
        'AI moderation failed: $e',
      );
    }
  }

  Future<void> _setAdminAction(
      String reportId,
      String action,
      ) async {
    try {
      final currentUser =
          DatabaseLink.client.auth.currentUser;

      await DatabaseLink.client
          .from('ai_moderation')
          .update({
        'admin_action': action,
        'reviewed_by': currentUser?.id,
        'reviewed_at': DateTime.now().toIso8601String(),
      })
          .eq('id', reportId);

      await _loadReports();

      if (!mounted) return;

      _showMessage(
        'Admin action "$action" recorded.',
      );
    } catch (e) {
      _showMessage(
        'Failed to update admin action: $e',
      );
    }
  }

  Future<void> _deactivateUser() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Deactivate User',
          ),
          content: Text(
            'Are you sure you want to deactivate '
                '$userName?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Deactivate'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': false,
        'updated_at':
        DateTime.now().toIso8601String(),
      })
          .eq('id', userId);

      final currentUser =
          DatabaseLink.client.auth.currentUser;

      final latestReport =
      _reports.isNotEmpty ? _reports.first : null;

      if (latestReport != null) {
        await DatabaseLink.client
            .from('ai_moderation')
            .update({
          'admin_action': 'deactivated',
          'reviewed_by': currentUser?.id,
          'reviewed_at':
          DateTime.now().toIso8601String(),
        })
            .eq(
          'id',
          latestReport['id'].toString(),
        );
      }

      if (!mounted) return;

      _showMessage(
        '$userName has been deactivated.',
      );

      await _loadReports();
    } catch (e) {
      _showMessage(
        'Failed to deactivate user: $e',
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Color _riskColor(String risk) {
    switch (risk.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  Widget _buildBehaviourSummary() {
    if (_analysis == null) {
      return const SizedBox.shrink();
    }

    final analysis = _analysis!;

    final riskColor =
    _riskColor(analysis.overallUserRisk);

    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.psychology,
                  size: 28,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Overall AI Behaviour Assessment',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color:
                    riskColor.withOpacity(0.12),
                    borderRadius:
                    BorderRadius.circular(20),
                  ),
                  child: Text(
                    analysis.overallUserRisk,
                    style: TextStyle(
                      color: riskColor,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Text(
              'Behaviour Score: '
                  '${(analysis.behaviourScore * 100).toStringAsFixed(0)}%',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            LinearProgressIndicator(
              value: analysis.behaviourScore,
            ),

            const SizedBox(height: 18),

            const Text(
              'Behaviour Summary',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              analysis.behaviourSummary.isEmpty
                  ? 'No summary provided.'
                  : analysis.behaviourSummary,
            ),

            const SizedBox(height: 18),

            if (analysis.behaviourCategories
                .isNotEmpty) ...[
              const Text(
                'Detected Behaviour Categories',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: analysis
                    .behaviourCategories
                    .map(
                      (category) => Chip(
                    label: Text(category),
                  ),
                )
                    .toList(),
              ),
              const SizedBox(height: 18),
            ],

            const Text(
              'Recommended Admin Action',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              analysis.recommendedAdminAction
                  .isEmpty
                  ? 'No action recommended.'
                  : analysis
                  .recommendedAdminAction,
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: _statBox(
                    'Posts',
                    analysis.postResults.length
                        .toString(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statBox(
                    'Comments',
                    analysis.commentResults.length
                        .toString(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(
      String title,
      String value,
      ) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        borderRadius:
        BorderRadius.circular(12),
        color: Colors.grey.shade100,
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(title),
        ],
      ),
    );
  }

  Widget _buildReportCard(
      Map<String, dynamic> report,
      ) {
    final risk =
        report['risk_level']?.toString() ?? 'LOW';

    final scoreRaw =
    report['risk_score'];

    double score = 0;

    if (scoreRaw is num) {
      score = scoreRaw.toDouble();
    } else if (scoreRaw is String) {
      score =
          double.tryParse(scoreRaw) ?? 0;
    }

    final categories =
    report['detected_categories'];

    final adminAction =
    report['admin_action']?.toString();

    final contentType =
        report['content_type']?.toString() ??
            'post';

    final contentText =
        report['content_text']?.toString() ??
            '';

    return Card(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  contentType == 'comment'
                      ? Icons.comment
                      : Icons.article,
                ),
                const SizedBox(width: 8),
                Text(
                  contentType.toUpperCase(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _riskColor(risk)
                        .withOpacity(0.12),
                    borderRadius:
                    BorderRadius.circular(15),
                  ),
                  child: Text(
                    risk,
                    style: TextStyle(
                      color: _riskColor(risk),
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Text(
              'Risk Score: '
                  '${(score * 100).toStringAsFixed(0)}%',
            ),

            const SizedBox(height: 12),

            const Text(
              'Content',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            Text(contentText),

            const SizedBox(height: 12),

            if (categories is List &&
                categories.isNotEmpty) ...[
              const Text(
                'Categories',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: categories
                    .map(
                      (category) => Chip(
                    label: Text(
                      category.toString(),
                    ),
                  ),
                )
                    .toList(),
              ),
            ],

            const SizedBox(height: 10),

            Text(
              'Reason: '
                  '${report['reason'] ?? 'No reason provided.'}',
            ),

            const SizedBox(height: 8),

            Text(
              'AI Recommendation: '
                  '${report['ai_recommendation'] ?? 'None'}',
            ),

            if (adminAction != null &&
                adminAction.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Admin Action: $adminAction',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],

            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    _setAdminAction(
                      report['id'].toString(),
                      'approved',
                    );
                  },
                  icon: const Icon(
                    Icons.check,
                  ),
                  label: const Text(
                    'Approve',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    _setAdminAction(
                      report['id'].toString(),
                      'hidden',
                    );
                  },
                  icon: const Icon(
                    Icons.visibility_off,
                  ),
                  label: const Text(
                    'Hide',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    _setAdminAction(
                      report['id'].toString(),
                      'deleted',
                    );
                  },
                  icon: const Icon(
                    Icons.delete,
                  ),
                  label: const Text(
                    'Delete',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AI Moderation Report',
        ),
        actions: [
          IconButton(
            onPressed: _loadReports,
            icon: const Icon(
              Icons.refresh,
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(
        onRefresh: _loadReports,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding:
                const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      child: Icon(
                        Icons.person,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Text(
                            userName,
                            style:
                            const TextStyle(
                              fontSize: 18,
                              fontWeight:
                              FontWeight
                                  .bold,
                            ),
                          ),
                          const SizedBox(
                            height: 4,
                          ),
                          Text(
                            'User ID: $userId',
                            style:
                            const TextStyle(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 15),

            if (_error != null)
              Card(
                color:
                Colors.red.shade50,
                child: Padding(
                  padding:
                  const EdgeInsets.all(
                      15),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color:
                      Colors.red.shade800,
                    ),
                  ),
                ),
              ),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _runningAi
                    ? null
                    : _runAiModeration,
                icon: _runningAi
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(
                  Icons.psychology,
                ),
                label: Text(
                  _runningAi
                      ? 'Analysing User Behaviour...'
                      : 'Run AI Behaviour Analysis',
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                _deactivateUser,
                icon: const Icon(
                  Icons.block,
                ),
                label: const Text(
                  'Deactivate User',
                ),
              ),
            ),

            const SizedBox(height: 20),

            _buildBehaviourSummary(),

            if (_reports.isEmpty &&
                _analysis == null)
              const Card(
                child: Padding(
                  padding:
                  EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'No AI moderation reports yet.',
                    ),
                  ),
                ),
              ),

            if (_reports.isNotEmpty)
              const Padding(
                padding:
                EdgeInsets.only(
                  bottom: 12,
                ),
                child: Text(
                  'Moderation Findings',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),

            ..._reports.map(
              _buildReportCard,
            ),
          ],
        ),
      ),
    );
  }
}