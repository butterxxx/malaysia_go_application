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

  Map<String, dynamic>? _latestProfile;

  String get userId =>
      widget.user['id']?.toString() ?? '';

  String get userName =>
      _latestProfile?['full_name']?.toString() ??
          widget.user['full_name']?.toString() ??
          'Unknown User';

  String get userEmail =>
      _latestProfile?['email']?.toString() ??
          widget.user['email']?.toString() ??
          '';

  bool get isUserActive =>
      _latestProfile?['is_active'] != false;

  @override
  void initState() {
    super.initState();
    _initialLoad();
  }

  // ============================================================
  // INITIAL LOAD
  // ============================================================

  Future<void> _initialLoad() async {
    await _loadLatestProfile();
    await _loadReports();

    if (!mounted) return;

    await _runAiModeration();
  }

  // ============================================================
  // LOAD LATEST PROFILE
  // ============================================================

  Future<void> _loadLatestProfile() async {
    if (userId.isEmpty) return;

    try {
      final response = await DatabaseLink.client
          .from('profiles')
          .select('*')
          .eq('id', userId)
          .single();

      if (!mounted) return;

      setState(() {
        _latestProfile =
        Map<String, dynamic>.from(response);
      });
    } catch (_) {
      // Keep using widget.user as fallback.
    }
  }

  // ============================================================
  // LOAD SAVED AI REPORTS
  //
  // IMPORTANT:
  // ai_moderation is an audit/history table.
  //
  // Multiple AI runs can create multiple records for the same
  // post/comment.
  //
  // The screen therefore displays only the latest report for
  // each content_id + content_type.
  // ============================================================

  Future<void> _loadReports() async {
    if (userId.isEmpty) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'User ID is missing.';
      });

      return;
    }

    try {
      final response = await DatabaseLink.client
          .from('ai_moderation')
          .select('''
            id,
            user_id,
            content_id,
            content_type,
            content_text,
            risk_score,
            risk_level,
            detected_categories,
            reason,
            ai_recommendation,
            admin_action,
            reviewed_by,
            reviewed_at,
            created_at
          ''')
          .eq('user_id', userId)
          .order(
        'created_at',
        ascending: false,
      );

      final allReports =
      List<Map<String, dynamic>>.from(response);

      // ========================================================
      // KEEP ONLY THE LATEST REPORT FOR EACH CONTENT ITEM
      // ========================================================

      final Map<String, Map<String, dynamic>>
      latestReports = {};

      for (final report in allReports) {
        final contentId =
            report['content_id']?.toString() ?? '';

        final contentType =
            report['content_type']?.toString() ?? '';

        if (contentId.isEmpty) {
          continue;
        }

        final key =
            '$contentType:$contentId';

        // Because the query is ordered newest first,
        // the first report we encounter is the latest.
        latestReports.putIfAbsent(
          key,
              () => report,
        );
      }

      final visibleReports =
      latestReports.values.toList();

      if (!mounted) return;

      setState(() {
        _reports = visibleReports;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Failed to load AI reports: $e';
      });
    }
  }

  // ============================================================
  // LOAD LATEST POSTS
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadPosts() async {
    final response = await DatabaseLink.client
        .from('posts')
        .select('*')
        .eq('user_id', userId)
        .eq('is_deleted', false)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // ============================================================
  // LOAD LATEST COMMENTS
  //
  // IMPORTANT:
  // Current comments table only contains:
  //
  // id
  // post_id
  // user_id
  // content
  // created_at
  // updated_at
  //
  // No status/is_deleted/deleted_at.
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadComments() async {
    final response = await DatabaseLink.client
        .from('comments')
        .select('''
          id,
          post_id,
          user_id,
          content,
          created_at,
          updated_at
        ''')
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // ============================================================
  // LOAD MODERATION HISTORY
  // ============================================================

  Future<List<Map<String, dynamic>>>
  _loadModerationHistory() async {
    final response = await DatabaseLink.client
        .from('ai_moderation')
        .select('''
          id,
          content_id,
          content_type,
          risk_score,
          risk_level,
          detected_categories,
          reason,
          ai_recommendation,
          admin_action,
          reviewed_by,
          reviewed_at,
          created_at
        ''')
        .eq('user_id', userId)
        .order(
      'created_at',
      ascending: false,
    )
        .limit(100);

    return List<Map<String, dynamic>>.from(response);
  }

  // ============================================================
  // LOAD CHECKINS
  // ============================================================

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

  // ============================================================
  // LOAD EVENT ATTENDANCE
  // ============================================================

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

  // ============================================================
  // LOAD TRIPS
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadTrips() async {
    final response = await DatabaseLink.client
        .from('trips')
        .select('*')
        .eq('user_id', userId)
        .eq('is_deleted', false)
        .order(
      'created_at',
      ascending: false,
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // ============================================================
  // RUN AI USING LATEST DATABASE
  // ============================================================

  Future<void> _runAiModeration() async {
    if (_runningAi) return;

    if (userId.isEmpty) {
      if (!mounted) return;

      setState(() {
        _error = 'User ID is missing.';
        _loading = false;
      });

      return;
    }

    if (!mounted) return;

    setState(() {
      _runningAi = true;
      _loading = true;
      _error = null;
    });

    try {
      // ========================================================
      // ALWAYS FETCH LATEST PROFILE
      // ========================================================

      final profileResponse = await DatabaseLink.client
          .from('profiles')
          .select('*')
          .eq('id', userId)
          .single();

      final profile =
      Map<String, dynamic>.from(profileResponse);

      if (mounted) {
        setState(() {
          _latestProfile = profile;
        });
      }

      // ========================================================
      // GET LATEST DATABASE DATA
      // ========================================================

      final posts = await _loadPosts();

      final comments = await _loadComments();

      final moderationHistory =
      await _loadModerationHistory();

      final checkins = await _loadCheckins();

      final eventAttendance =
      await _loadEventAttendance();

      final trips = await _loadTrips();

      // ========================================================
      // RUN GEMINI
      // ========================================================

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

      // ========================================================
      // SAVE AI RESULTS TO ai_moderation
      // ========================================================

      await service.saveAllResults(
        userId: userId,
        analysis: analysis,
      );

      if (!mounted) return;

      setState(() {
        _analysis = analysis;
        _runningAi = false;
        _loading = false;
        _error = null;
      });

      // ========================================================
      // LOAD SAVED REPORTS AGAIN
      // ========================================================

      await _loadReports();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'AI analysis updated using the latest database data.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _runningAi = false;
        _loading = false;
        _error = 'AI analysis failed: $e';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(
            'AI analysis failed: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // ADMIN MODERATION ACTION
  //
  // There is NO approve button.
  //
  // Existing community content is already published.
  //
  // POST:
  //   hidden  -> posts.status = hidden
  //   deleted -> soft delete
  //
  // COMMENT:
  //   hidden  -> record decision in ai_moderation
  //   deleted -> physically delete comment
  //
  // No database schema changes.
  // ============================================================

  Future<void> _setAdminAction(
      String reportId,
      String action,
      ) async {
    try {
      final currentUser =
          DatabaseLink.client.auth.currentUser;

      if (currentUser == null) {
        throw Exception(
          'You must be logged in.',
        );
      }

      // ========================================================
      // GET LATEST MODERATION REPORT
      // ========================================================

      final report = await DatabaseLink.client
          .from('ai_moderation')
          .select(
        'id, content_id, content_type',
      )
          .eq('id', reportId)
          .single();

      final contentId =
      report['content_id']?.toString();

      final contentType =
      report['content_type']?.toString();

      if (contentId == null ||
          contentId.isEmpty) {
        throw Exception(
          'This moderation report does not contain a content ID.',
        );
      }

      if (contentType == 'post') {
        // ======================================================
        // POST
        // ======================================================

        if (action == 'hidden') {
          await DatabaseLink.client
              .from('posts')
              .update({
            'status': 'hidden',
            'updated_at':
            DateTime.now().toIso8601String(),
          })
              .eq('id', contentId);
        } else if (action == 'deleted') {
          await DatabaseLink.client
              .from('posts')
              .update({
            'status': 'deleted',
            'is_deleted': true,
            'deleted_at':
            DateTime.now().toIso8601String(),
            'updated_at':
            DateTime.now().toIso8601String(),
          })
              .eq('id', contentId);
        } else {
          throw Exception(
            'Unsupported post action: $action',
          );
        }
      } else if (contentType == 'comment') {
        // ======================================================
        // COMMENT
        //
        // Current comments table has no status column.
        // ======================================================

        if (action == 'hidden') {
          // ----------------------------------------------------
          // We cannot update comments.status because it does
          // not exist.
          //
          // Instead, record the moderation decision in the
          // existing ai_moderation table.
          //
          // Your Community comment query should later check
          // the latest moderation action and exclude comments
          // whose latest action is "hidden".
          // ----------------------------------------------------
        } else if (action == 'deleted') {
          // ----------------------------------------------------
          // Physically delete the comment.
          // ----------------------------------------------------

          await DatabaseLink.client
              .from('comments')
              .delete()
              .eq('id', contentId);
        } else {
          throw Exception(
            'Unsupported comment action: $action',
          );
        }
      } else {
        throw Exception(
          'Unsupported content type: $contentType',
        );
      }

      // ========================================================
      // SAVE ADMIN DECISION
      // ========================================================

      await DatabaseLink.client
          .from('ai_moderation')
          .update({
        'admin_action': action,
        'reviewed_by': currentUser.id,
        'reviewed_at':
        DateTime.now().toIso8601String(),
      })
          .eq('id', reportId);

      // ========================================================
      // REFRESH FROM DATABASE
      // ========================================================

      await _loadLatestProfile();
      await _loadReports();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${contentType == 'comment' ? 'Comment' : 'Post'} '
                '${_actionLabel(action)} successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(
            'Failed to ${_actionLabel(action)}: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // ACTION LABEL
  // ============================================================

  String _actionLabel(String action) {
    switch (action) {
      case 'hidden':
        return 'hidden';

      case 'deleted':
        return 'deleted';

      case 'deactivated':
        return 'deactivated';

      default:
        return action;
    }
  }

  // ============================================================
  // DEACTIVATE USER
  // ============================================================

  Future<void> _deactivateUser() async {
    try {
      final currentUser =
          DatabaseLink.client.auth.currentUser;

      await DatabaseLink.client
          .from('profiles')
          .update({
        'is_active': false,
        'updated_at':
        DateTime.now().toIso8601String(),
      })
          .eq('id', userId);

      // Record the action against the latest report
      // if a report exists.
      if (_reports.isNotEmpty) {
        final reportId =
        _reports.first['id']?.toString();

        if (reportId != null &&
            currentUser != null) {
          await DatabaseLink.client
              .from('ai_moderation')
              .update({
            'admin_action': 'deactivated',
            'reviewed_by': currentUser.id,
            'reviewed_at':
            DateTime.now().toIso8601String(),
          })
              .eq('id', reportId);
        }
      }

      await _loadLatestProfile();
      await _loadReports();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$userName has been deactivated.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(
            'Failed to deactivate user: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // RISK COLOR
  // ============================================================

  Color _riskColor(String? risk) {
    switch (risk?.toUpperCase()) {
      case 'HIGH':
        return Colors.red;

      case 'MEDIUM':
        return Colors.orange;

      case 'LOW':
      default:
        return Colors.green;
    }
  }

  // ============================================================
  // FORMAT SCORE
  // ============================================================

  String _formatScore(dynamic value) {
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

    return score.toStringAsFixed(2);
  }

  // ============================================================
  // FORMAT CATEGORIES
  // ============================================================

  String _formatCategories(dynamic value) {
    if (value is List) {
      if (value.isEmpty) {
        return 'None';
      }

      return value
          .map(
            (item) => item.toString(),
      )
          .join(', ');
    }

    return value?.toString() ?? 'None';
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AI Moderation Report',
        ),
        backgroundColor:
        const Color(0xFF064A86),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Run latest AI analysis',
            icon: _runningAi
                ? const SizedBox(
              width: 20,
              height: 20,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
                : const Icon(
              Icons.refresh,
            ),
            onPressed:
            _runningAi
                ? null
                : _runAiModeration,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    if (_loading && _reports.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null && _reports.isEmpty) {
      return _buildErrorState();
    }

    return RefreshIndicator(
      onRefresh: _runAiModeration,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildUserHeader(),

          const SizedBox(height: 16),

          if (_runningAi)
            _buildRunningBanner(),

          if (_analysis != null) ...[
            const SizedBox(height: 16),
            _buildBehaviourSummary(),
          ],

          const SizedBox(height: 20),

          _buildSectionTitle(
            'Moderation Reports',
          ),

          const SizedBox(height: 10),

          if (_reports.isEmpty)
            _buildEmptyReports()
          else
            ..._reports.map(
              _buildReportCard,
            ),

          const SizedBox(height: 30),

          _buildDeactivateButton(),
        ],
      ),
    );
  }

  // ============================================================
  // USER HEADER
  // ============================================================

  Widget _buildUserHeader() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor:
              const Color(0xFF064A86),
              child: Text(
                userName.isNotEmpty
                    ? userName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: Colors.white,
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
                    userName,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    userEmail,
                    style: TextStyle(
                      color:
                      Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    'User ID: $userId',
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color:
                      Colors.grey.shade500,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Icon(
                        isUserActive
                            ? Icons.check_circle
                            : Icons.block,
                        size: 15,
                        color: isUserActive
                            ? Colors.green
                            : Colors.red,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isUserActive
                            ? 'Active'
                            : 'Inactive',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                          FontWeight.w600,
                          color: isUserActive
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // RUNNING BANNER
  // ============================================================

  Widget _buildRunningBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius:
        BorderRadius.circular(12),
        border: Border.all(
          color: Colors.blue.shade100,
        ),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child:
            CircularProgressIndicator(
              strokeWidth: 2,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Analysing the latest posts, comments and user activity...',
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BEHAVIOUR SUMMARY
  // ============================================================

  Widget _buildBehaviourSummary() {
    final analysis = _analysis!;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            const Text(
              'Overall Behaviour Analysis',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildSummaryItem(
                    'Risk',
                    analysis
                        .overallUserRisk,
                    _riskColor(
                      analysis
                          .overallUserRisk,
                    ),
                  ),
                ),
                Expanded(
                  child: _buildSummaryItem(
                    'Score',
                    analysis
                        .behaviourScore
                        .toStringAsFixed(
                      2,
                    ),
                    Colors.blue,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            const Text(
              'Summary',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              analysis.behaviourSummary
                  .trim()
                  .isEmpty
                  ? 'No summary provided.'
                  : analysis.behaviourSummary,
            ),

            const SizedBox(height: 14),

            const Text(
              'Categories',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              analysis
                  .behaviourCategories
                  .isEmpty
                  ? 'None'
                  : analysis
                  .behaviourCategories
                  .join(', '),
            ),

            const SizedBox(height: 14),

            const Text(
              'AI Recommendation',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              analysis
                  .recommendedAdminAction
                  .trim()
                  .isEmpty
                  ? 'No recommendation.'
                  : analysis
                  .recommendedAdminAction,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SUMMARY ITEM
  // ============================================================

  Widget _buildSummaryItem(
      String title,
      String value,
      Color color,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
      String title,
      ) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // ============================================================
  // EMPTY
  // ============================================================

  Widget _buildEmptyReports() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 50,
              color: Colors.green.shade600,
            ),

            const SizedBox(height: 12),

            const Text(
              'No moderation reports found.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Run AI analysis to analyse the latest community activity.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // REPORT CARD
  // ============================================================

  Widget _buildReportCard(
      Map<String, dynamic> report,
      ) {
    final risk =
        report['risk_level']?.toString() ??
            'LOW';

    final contentType =
        report['content_type']?.toString() ??
            'content';

    final contentText =
        report['content_text']?.toString() ??
            '';

    final reason =
        report['reason']?.toString() ??
            '';

    final recommendation =
        report['ai_recommendation']
            ?.toString() ??
            '';

    final adminAction =
    report['admin_action']
        ?.toString();

    final categories =
    _formatCategories(
      report['detected_categories'],
    );

    final isComment =
        contentType.toLowerCase() ==
            'comment';

    return Card(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            // ====================================================
            // HEADER
            // ====================================================

            Row(
              children: [
                Expanded(
                  child: Text(
                    contentType
                        .toUpperCase(),
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),

                Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration:
                  BoxDecoration(
                    color: _riskColor(
                      risk,
                    ).withOpacity(
                      0.12,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      20,
                    ),
                  ),
                  child: Text(
                    risk,
                    style: TextStyle(
                      color:
                      _riskColor(
                        risk,
                      ),
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // ====================================================
            // CONTENT
            // ====================================================

            const Text(
              'Content',
              style: TextStyle(
                fontWeight:
                FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.all(
                12,
              ),
              decoration:
              BoxDecoration(
                color:
                Colors.grey.shade100,
                borderRadius:
                BorderRadius.circular(
                  8,
                ),
              ),
              child: Text(
                contentText.isEmpty
                    ? '(No content)'
                    : contentText,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Risk Score: ${_formatScore(report['risk_score'])}',
            ),

            const SizedBox(height: 6),

            Text(
              'Categories: $categories',
            ),

            // ====================================================
            // REASON
            // ====================================================

            if (reason.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Reason',
                style: TextStyle(
                  fontWeight:
                  FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(reason),
            ],

            // ====================================================
            // AI RECOMMENDATION
            // ====================================================

            if (recommendation
                .isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'AI Recommendation',
                style: TextStyle(
                  fontWeight:
                  FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                recommendation,
              ),
            ],

            // ====================================================
            // ADMIN ACTION
            // ====================================================

            if (adminAction != null &&
                adminAction.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(
                  10,
                ),
                decoration:
                BoxDecoration(
                  color:
                  Colors.green.shade50,
                  borderRadius:
                  BorderRadius.circular(
                    8,
                  ),
                ),
                child: Text(
                  'Admin Action: $adminAction',
                  style: TextStyle(
                    color:
                    Colors.green.shade800,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),

            // ====================================================
            // ACTION BUTTONS
            //
            // NO APPROVE BUTTON.
            // ====================================================

            Row(
              children: [
                Expanded(
                  child:
                  OutlinedButton.icon(
                    onPressed:
                        () =>
                        _confirmModerationAction(
                          report,
                          'hidden',
                        ),
                    icon: const Icon(
                      Icons
                          .visibility_off,
                    ),
                    label: const Text(
                      'Hide',
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child:
                  OutlinedButton.icon(
                    style:
                    OutlinedButton
                        .styleFrom(
                      foregroundColor:
                      Colors.red,
                    ),
                    onPressed:
                        () =>
                        _confirmModerationAction(
                          report,
                          'deleted',
                        ),
                    icon: const Icon(
                      Icons
                          .delete_outline,
                    ),
                    label: const Text(
                      'Delete',
                    ),
                  ),
                ),
              ],
            ),

            // ====================================================
            // COMMENT LIMITATION
            // ====================================================

            if (isComment &&
                actionIsHidden(
                  adminAction,
                )) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                const EdgeInsets.all(
                  10,
                ),
                decoration:
                BoxDecoration(
                  color:
                  Colors.orange.shade50,
                  borderRadius:
                  BorderRadius.circular(
                    8,
                  ),
                ),
                child: Row(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color:
                      Colors.orange
                          .shade800,
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Expanded(
                      child: Text(
                        'This comment is marked as hidden by moderation. The comments table has no status field, so the Community screen must filter this moderation decision.',
                        style:
                        TextStyle(
                          fontSize: 12,
                          color:
                          Colors.orange
                              .shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CHECK HIDDEN ACTION
  // ============================================================

  bool actionIsHidden(
      String? action,
      ) {
    return action == 'hidden';
  }

  // ============================================================
  // CONFIRM MODERATION ACTION
  // ============================================================

  Future<void> _confirmModerationAction(
      Map<String, dynamic> report,
      String action,
      ) async {
    final contentType =
    report['content_type']
        ?.toString();

    final isComment =
        contentType == 'comment';

    String message;

    if (action == 'deleted' &&
        isComment) {
      message =
      'This will permanently delete the comment from the comments table. This action cannot be undone.';
    } else if (action == 'hidden' &&
        isComment) {
      message =
      'This will mark the comment as hidden in the AI moderation record. The comments table itself has no status field.';
    } else if (action == 'hidden' &&
        contentType == 'post') {
      message =
      'This will change the post status to hidden. The post will remain in the database.';
    } else if (action == 'deleted' &&
        contentType == 'post') {
      message =
      'This will soft-delete the post using the existing posts table fields.';
    } else {
      message =
      'Are you sure you want to ${_actionLabel(action)} this content?';
    }

    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            '${_actionLabel(action).toUpperCase()} Content',
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    context,
                    false,
                  ),
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              style:
              action == 'deleted'
                  ? ElevatedButton
                  .styleFrom(
                backgroundColor:
                Colors.red,
                foregroundColor:
                Colors.white,
              )
                  : null,
              onPressed: () =>
                  Navigator.pop(
                    context,
                    true,
                  ),
              child: Text(
                _actionLabel(action)
                    .toUpperCase(),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _setAdminAction(
      report['id'].toString(),
      action,
    );
  }

  // ============================================================
  // DEACTIVATE BUTTON
  // ============================================================

  Widget _buildDeactivateButton() {
    if (!isUserActive) {
      return Container(
        padding:
        const EdgeInsets.all(14),
        decoration:
        BoxDecoration(
          color:
          Colors.grey.shade100,
          borderRadius:
          BorderRadius.circular(
            10,
          ),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.block,
              color: Colors.grey,
            ),
            SizedBox(width: 10),
            Text(
              'This user is already inactive.',
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style:
        ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          foregroundColor: Colors.white,
          padding:
          const EdgeInsets.symmetric(
            vertical: 14,
          ),
        ),
        onPressed:
        _confirmDeactivateUser,
        icon: const Icon(
          Icons.person_off,
        ),
        label: const Text(
          'Deactivate User',
        ),
      ),
    );
  }

  // ============================================================
  // CONFIRM DEACTIVATE
  // ============================================================

  Future<void>
  _confirmDeactivateUser() async {
    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Deactivate User',
          ),
          content: Text(
            'Are you sure you want to deactivate $userName?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    context,
                    false,
                  ),
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                Colors.red,
                foregroundColor:
                Colors.white,
              ),
              onPressed: () =>
                  Navigator.pop(
                    context,
                    true,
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

    await _deactivateUser();
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 60,
              color: Colors.red,
            ),

            const SizedBox(height: 16),

            const Text(
              'Unable to load AI moderation report.',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight:
                FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _error ??
                  'Unknown error.',
              textAlign:
              TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed:
              _runAiModeration,
              icon: const Icon(
                Icons.refresh,
              ),
              label: const Text(
                'Try Again',
              ),
            ),
          ],
        ),
      ),
    );
  }
}