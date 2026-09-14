import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/database_link.dart';
import 'ai_moderation_service.dart';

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
  static const Color navy = Color(0xFF102257);
  static const Color primaryBlue = Color(0xFF2E7CF6);
  static const Color greyText = Color(0xFF7A8499);

  bool _loading = true;
  bool _analysing = false;

  List<Map<String, dynamic>> _reports = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      final userId =
      widget.user['id']?.toString();

      if (userId == null || userId.isEmpty) {
        throw Exception(
          'User ID is missing.',
        );
      }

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
        List<Map<String, dynamic>>.from(
          response,
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to load AI moderation reports: $e',
          ),
        ),
      );
    }
  }

  Future<void> _runAiModeration() async {
    final userId =
    widget.user['id']?.toString();

    if (userId == null || userId.isEmpty) {
      _showMessage('User ID is missing.');
      return;
    }

    setState(() {
      _analysing = true;
    });

    try {
      final posts = await _loadUserPosts(
        userId,
      );

      if (posts.isEmpty) {
        _showMessage(
          'No analysable community content was found for this user.',
        );

        if (mounted) {
          setState(() {
            _analysing = false;
          });
        }

        return;
      }

      int analysedCount = 0;

      for (final post in posts) {
        final text = _extractText(post);

        if (text.trim().isEmpty) {
          continue;
        }

        final contentId =
        post['id']?.toString();

        await AiModerationService()
            .analyseAndSave(
          userId: userId,
          contentId: contentId,
          contentType: 'post',
          contentText: text,
        );

        analysedCount++;
      }

      await _loadReports();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$analysedCount post(s) analysed by AI.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'AI moderation failed: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _analysing = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _loadUserPosts(
      String userId,
      ) async {
    try {
      final response = await DatabaseLink.client
          .from('posts')
          .select('*')
          .eq('user_id', userId)
          .order(
        'created_at',
        ascending: false,
      );

      return List<Map<String, dynamic>>.from(
        response,
      );
    } catch (_) {
      return [];
    }
  }

  String _extractText(
      Map<String, dynamic> post,
      ) {
    const possibleFields = [
      'content',
      'caption',
      'text',
      'body',
      'description',
      'message',
      'title',
    ];

    for (final field in possibleFields) {
      final value = post[field];

      if (value != null &&
          value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return '';
  }

  Future<void> _keepActive() async {
    await _setAdminAction(
      action: 'kept_active',
    );
  }

  Future<void> _deactivateUser() async {
    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Deactivate User?',
          ),
          content: const Text(
            'The AI report is only a recommendation. '
                'Are you sure you want to deactivate this account?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Deactivate',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      final currentUser =
          Supabase.instance.client.auth.currentUser;

      await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': false,
        'updated_at':
        DateTime.now().toIso8601String(),
      }).eq(
        'id',
        widget.user['id'],
      );

      await _setAdminAction(
        action: 'deactivated',
        reviewedBy: currentUser?.id,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'User account deactivated.',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to deactivate user: $e',
          ),
        ),
      );
    }
  }

  Future<void> _setAdminAction({
    required String action,
    String? reviewedBy,
  }) async {
    try {
      final currentUser =
          Supabase.instance.client.auth.currentUser;

      final adminId =
          reviewedBy ?? currentUser?.id;

      final userId =
      widget.user['id']?.toString();

      if (userId == null) return;

      final latest = await DatabaseLink.client
          .from('ai_moderation')
          .select('id')
          .eq('user_id', userId)
          .order(
        'created_at',
        ascending: false,
      )
          .limit(1);

      if (latest.isEmpty) {
        _showMessage(
          'There is no AI moderation report to review.',
        );
        return;
      }

      await DatabaseLink.client
          .from('ai_moderation')
          .update({
        'admin_action': action,
        'reviewed_by': adminId,
        'reviewed_at':
        DateTime.now().toIso8601String(),
      }).eq(
        'id',
        latest.first['id'],
      );

      await _loadReports();
    } catch (e) {
      _showMessage(
        'Failed to save admin action: $e',
      );
    }
  }

  void _showMessage(
      String message,
      ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Color _riskColor(
      String level,
      ) {
    switch (level.toUpperCase()) {
      case 'HIGH':
        return Colors.red;
      case 'MEDIUM':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  String _formatScore(
      dynamic value,
      ) {
    double score = 0;

    if (value is num) {
      score = value.toDouble();
    } else {
      score =
          double.tryParse(
            value?.toString() ?? '',
          ) ??
              0;
    }

    if (score <= 1) {
      score *= 100;
    }

    return '${score.toStringAsFixed(0)}%';
  }

  String _formatDate(
      dynamic value,
      ) {
    if (value == null) {
      return '-';
    }

    final date = DateTime.tryParse(
      value.toString(),
    );

    if (date == null) {
      return value.toString();
    }

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    final name =
        widget.user['full_name']?.toString() ??
            'Unknown User';

    final email =
        widget.user['email']?.toString() ??
            '-';

    final active =
        widget.user['is_active'] != false;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AI Moderation Report',
        ),
        backgroundColor: navy,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(
        onRefresh: _loadReports,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildUserHeader(
              name,
              email,
              active,
            ),

            const SizedBox(height: 20),

            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _analysing
                    ? null
                    : _runAiModeration,
                icon: _analysing
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(
                  Icons.auto_awesome,
                ),
                label: Text(
                  _analysing
                      ? 'Analysing Content...'
                      : 'Run AI Moderation',
                ),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  primaryBlue,
                  foregroundColor:
                  Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Moderation Results',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 12),

            if (_reports.isEmpty)
              _buildEmptyState()
            else
              ..._reports.map(
                _buildReportCard,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserHeader(
      String name,
      String email,
      bool active,
      ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor:
            primaryBlue.withOpacity(0.12),
            child: Text(
              name.isNotEmpty
                  ? name[0].toUpperCase()
                  : '?',
              style: const TextStyle(
                color: primaryBlue,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  email,
                  style: const TextStyle(
                    color: greyText,
                  ),
                ),

                const SizedBox(height: 8),

                Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.green
                        .withOpacity(0.1)
                        : Colors.red
                        .withOpacity(0.1),
                    borderRadius:
                    BorderRadius.circular(20),
                  ),
                  child: Text(
                    active
                        ? 'ACTIVE'
                        : 'INACTIVE',
                    style: TextStyle(
                      color: active
                          ? Colors.green
                          : Colors.red,
                      fontSize: 11,
                      fontWeight:
                      FontWeight.bold,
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

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius:
        BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.auto_awesome_outlined,
            size: 50,
            color: greyText,
          ),
          SizedBox(height: 12),
          Text(
            'No AI moderation reports yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: navy,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Run AI Moderation to analyse this user\'s community content.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: greyText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(
      Map<String, dynamic> report,
      ) {
    final level =
        report['risk_level']?.toString() ??
            'LOW';

    final riskColor =
    _riskColor(level);

    final categories =
    report['detected_categories'];

    List<String> categoryList = [];

    if (categories is List) {
      categoryList = categories
          .map((e) => e.toString())
          .toList();
    }

    final action =
    report['admin_action']?.toString();

    return Card(
      margin:
      const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius:
        BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${report['content_type'] ?? 'Content'} #${report['content_id'] ?? '-'}',
                    style: const TextStyle(
                      fontWeight:
                      FontWeight.bold,
                      color: navy,
                    ),
                  ),
                ),

                Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                    riskColor.withOpacity(
                      0.1,
                    ),
                    borderRadius:
                    BorderRadius.circular(20),
                  ),
                  child: Text(
                    level,
                    style: TextStyle(
                      color: riskColor,
                      fontWeight:
                      FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                const Text(
                  'Moderation Score',
                  style: TextStyle(
                    color: greyText,
                  ),
                ),

                const Spacer(),

                Text(
                  _formatScore(
                    report['risk_score'],
                  ),
                  style: TextStyle(
                    color: riskColor,
                    fontWeight:
                    FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Text(
              'Content',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 6),

            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius:
                BorderRadius.circular(10),
              ),
              child: Text(
                report['content_text']
                    ?.toString() ??
                    '-',
                style: const TextStyle(
                  color: Colors.black87,
                ),
              ),
            ),

            const SizedBox(height: 14),

            const Text(
              'Detected Issues',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 6),

            if (categoryList.isEmpty)
              const Text(
                'No specific issue detected.',
                style: TextStyle(
                  color: greyText,
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: categoryList
                    .map(
                      (category) =>
                      Chip(
                        label: Text(
                          category,
                        ),
                      ),
                )
                    .toList(),
              ),

            const SizedBox(height: 14),

            const Text(
              'AI Reason',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              report['reason']?.toString() ??
                  '-',
              style: const TextStyle(
                color: greyText,
              ),
            ),

            const SizedBox(height: 14),

            const Text(
              'AI Recommendation',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              report['ai_recommendation']
                  ?.toString() ??
                  '-',
              style: const TextStyle(
                color: greyText,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              'Analysed: ${_formatDate(report['created_at'])}',
              style: const TextStyle(
                color: greyText,
                fontSize: 12,
              ),
            ),

            if (action != null &&
                action.isNotEmpty) ...[
              const Divider(height: 24),

              Row(
                children: [
                  const Icon(
                    Icons.admin_panel_settings,
                    size: 18,
                    color: primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Admin Action: $action',
                    style: const TextStyle(
                      fontWeight:
                      FontWeight.bold,
                      color: primaryBlue,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}