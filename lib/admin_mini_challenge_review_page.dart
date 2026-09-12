import 'package:flutter/material.dart';

import 'database/database_link.dart';

class AdminMiniChallengeReviewPage
    extends StatefulWidget {
  const AdminMiniChallengeReviewPage({
    super.key,
  });

  @override
  State<AdminMiniChallengeReviewPage>
  createState() =>
      _AdminMiniChallengeReviewPageState();
}

class _AdminMiniChallengeReviewPageState
    extends State<AdminMiniChallengeReviewPage> {
  static const Color navy =
  Color(0xFF102257);

  static const Color greyText =
  Color(0xFF7A8499);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const String _bucket =
      'mini-challenge-submissions';

  bool _isLoading = true;
  bool _isRefreshing = false;

  String? _errorMessage;

  String _selectedFilter = 'pending';

  List<Map<String, dynamic>>
  _submissions = [];

  static const List<String> _filters = [
    'all',
    'pending',
    'approved',
    'rejected',
  ];

  @override
  void initState() {
    super.initState();

    _loadSubmissions();
  }

  Future<void> _loadSubmissions({
    bool refresh = false,
  }) async {
    if (refresh) {
      setState(() {
        _isRefreshing = true;
      });
    } else {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final raw =
      await DatabaseLink.client.rpc(
        'admin_list_mini_challenge_submissions',
        params: {
          'p_status':
          _selectedFilter == 'all'
              ? null
              : _selectedFilter,
        },
      );

      final submissions =
      List<Map<String, dynamic>>
          .from(
        raw as List,
      );

      for (final submission
      in submissions) {
        final imagePath =
            submission['image_path']
                ?.toString() ??
                '';

        if (imagePath.isNotEmpty) {
          try {
            submission['signed_url'] =
            await DatabaseLink.client
                .storage
                .from(_bucket)
                .createSignedUrl(
              imagePath,
              60 * 60,
            );
          } catch (_) {
            submission['signed_url'] =
            null;
          }
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _submissions = submissions;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage =
        'Unable to load submissions: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _changeFilter(
      String filter,
      ) async {
    if (_selectedFilter == filter) {
      return;
    }

    setState(() {
      _selectedFilter = filter;
      _isLoading = true;
      _errorMessage = null;
    });

    await _loadSubmissions();
  }

  Future<void> _approve(
      Map<String, dynamic> submission,
      ) async {
    final id =
        submission['id']
            ?.toString() ??
            '';

    if (id.isEmpty) {
      return;
    }

    final bool? confirmed =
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
              22,
            ),
          ),
          title: const Text(
            'Approve submission?',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          content: Text(
            'Approve this Mini Challenge and award '
                '${submission['points'] ?? 10} points?',
            style: const TextStyle(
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
              style:
              ElevatedButton
                  .styleFrom(
                backgroundColor:
                const Color(
                  0xFF20A451,
                ),
                foregroundColor:
                Colors.white,
              ),
              child: const Text(
                'Approve',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _reviewSubmission(
      submissionId: id,
      decision: 'approved',
    );
  }

  Future<void> _reject(
      Map<String, dynamic> submission,
      ) async {
    final id =
        submission['id']
            ?.toString() ??
            '';

    if (id.isEmpty) {
      return;
    }

    final controller =
    TextEditingController();

    final String? reason =
    await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor:
          Colors.white,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              22,
            ),
          ),
          title: const Text(
            'Reject submission',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            decoration:
            InputDecoration(
              hintText:
              'Reason for rejection',
              filled: true,
              fillColor:
              const Color(
                0xFFF7F9FC,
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
                  Color(
                    0xFFE1E6EE,
                  ),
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
                  Color(
                    0xFFE1E6EE,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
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
                  controller.text
                      .trim(),
                );
              },
              style:
              ElevatedButton
                  .styleFrom(
                backgroundColor:
                const Color(
                  0xFFD64545,
                ),
                foregroundColor:
                Colors.white,
              ),
              child: const Text(
                'Reject',
              ),
            ),
          ],
        );
      },
    );

    if (reason == null) {
      return;
    }

    await _reviewSubmission(
      submissionId: id,
      decision: 'rejected',
      reason: reason,
    );
  }

  Future<void> _reviewSubmission({
    required String submissionId,
    required String decision,
    String? reason,
  }) async {
    try {
      await DatabaseLink.client.rpc(
        'review_mini_challenge_submission',
        params: {
          'p_submission_id':
          submissionId,
          'p_decision':
          decision,
          'p_rejection_reason':
          reason,
        },
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior:
            SnackBarBehavior
                .floating,
            content: Text(
              decision ==
                  'approved'
                  ? 'Submission approved. Points awarded.'
                  : 'Submission rejected.',
            ),
          ),
        );

      await _loadSubmissions(
        refresh: true,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior:
            SnackBarBehavior
                .floating,
            content: Text(
              'Unable to review submission: $e',
            ),
          ),
        );
    }
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      const Color(
        0xFFF7F9FC,
      ),
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        foregroundColor: navy,
        elevation: 0,
        surfaceTintColor:
        Colors.transparent,
        centerTitle: true,
        titleSpacing: 0,
        title: const Text(
          'Challenge Review',
          style: TextStyle(
            fontSize: 20,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed:
            _isRefreshing
                ? null
                : () {
              _loadSubmissions(
                refresh: true,
              );
            },
            icon:
            _isRefreshing
                ? const SizedBox(
              width: 20,
              height: 20,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
                : const Icon(
              Icons
                  .refresh_rounded,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          _buildFilterBar(),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding:
      const EdgeInsets.fromLTRB(
        16,
        8,
        16,
        14,
      ),
      child: SingleChildScrollView(
        scrollDirection:
        Axis.horizontal,
        physics:
        const BouncingScrollPhysics(),
        child: Row(
          children: _filters
              .map(
                (filter) =>
                Padding(
                  padding:
                  const EdgeInsets
                      .only(
                    right: 9,
                  ),
                  child:
                  _buildFilterChip(
                    filter,
                  ),
                ),
          )
              .toList(),
        ),
      ),
    );
  }

  Widget _buildFilterChip(
      String filter,
      ) {
    final bool selected =
        _selectedFilter == filter;

    final Color baseColor =
    _filterColor(filter);

    final String label =
        filter[0].toUpperCase() +
            filter.substring(1);

    return Material(
      color:
      selected
          ? baseColor
          : baseColor
          .withValues(
        alpha: 0.09,
      ),
      borderRadius:
      BorderRadius.circular(
        999,
      ),
      child: InkWell(
        onTap: () {
          _changeFilter(
            filter,
          );
        },
        borderRadius:
        BorderRadius.circular(
          999,
        ),
        child: Container(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 15,
            vertical: 9,
          ),
          decoration:
          BoxDecoration(
            borderRadius:
            BorderRadius
                .circular(
              999,
            ),
            border: Border.all(
              color:
              selected
                  ? baseColor
                  : baseColor
                  .withValues(
                alpha:
                0.25,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color:
              selected
                  ? Colors.white
                  : baseColor,
              fontSize: 12,
              fontWeight:
              FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Color _filterColor(
      String filter,
      ) {
    switch (filter) {
      case 'pending':
        return const Color(
          0xFFD99400,
        );

      case 'approved':
        return const Color(
          0xFF20A451,
        );

      case 'rejected':
        return const Color(
          0xFFD64545,
        );

      default:
        return primaryBlue;
    }
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child:
        CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding:
          const EdgeInsets.all(
            24,
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              const Icon(
                Icons
                    .error_outline_rounded,
                color:
                Color(
                  0xFFD64545,
                ),
                size: 42,
              ),
              const SizedBox(
                height: 12,
              ),
              Text(
                _errorMessage!,
                textAlign:
                TextAlign.center,
              ),
              const SizedBox(
                height: 14,
              ),
              ElevatedButton(
                onPressed:
                _loadSubmissions,
                child: const Text(
                  'Retry',
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_submissions.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: () =>
          _loadSubmissions(
            refresh: true,
          ),
      child:
      ListView.separated(
        padding:
        const EdgeInsets
            .fromLTRB(
          16,
          16,
          16,
          28,
        ),
        itemCount:
        _submissions.length,
        separatorBuilder:
            (_, __) =>
        const SizedBox(
          height: 14,
        ),
        itemBuilder:
            (context, index) {
          final submission =
          _submissions[index];

          return _SubmissionCard(
            submission:
            submission,
            onApprove: () {
              _approve(
                submission,
              );
            },
            onReject: () {
              _reject(
                submission,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    String title;
    String subtitle;

    switch (_selectedFilter) {
      case 'approved':
        title =
        'No approved submissions';
        subtitle =
        'Approved Mini Challenges will appear here.';
        break;

      case 'rejected':
        title =
        'No rejected submissions';
        subtitle =
        'Rejected Mini Challenges will appear here.';
        break;

      case 'all':
        title = 'No submissions yet';
        subtitle =
        'Mini Challenge uploads will appear here.';
        break;

      default:
        title =
        'No pending submissions';
        subtitle =
        'New Mini Challenge uploads will appear here.';
    }

    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(
          24,
        ),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Icon(
              _selectedFilter ==
                  'pending'
                  ? Icons
                  .task_alt_rounded
                  : Icons
                  .inbox_rounded,
              color:
              const Color(
                0xFF30A95A,
              ),
              size: 52,
            ),
            const SizedBox(
              height: 12,
            ),
            Text(
              title,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color: navy,
                fontSize: 18,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            const SizedBox(
              height: 5,
            ),
            Text(
              subtitle,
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

class _SubmissionCard
    extends StatelessWidget {
  const _SubmissionCard({
    required this.submission,
    required this.onApprove,
    required this.onReject,
  });

  final Map<String, dynamic>
  submission;

  final VoidCallback onApprove;
  final VoidCallback onReject;

  static const Color navy =
  Color(0xFF102257);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  Widget build(
      BuildContext context,
      ) {
    final String userName =
    submission['full_name']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? submission['full_name']
        .toString()
        : 'User';

    final String email =
        submission['email']
            ?.toString() ??
            '';

    final String imageUrl =
        submission['signed_url']
            ?.toString() ??
            '';

    final String challengeId =
        submission['challenge_id']
            ?.toString() ??
            '';

    final String status =
        submission['status']
            ?.toString()
            .toLowerCase() ??
            'pending';

    final int points =
    submission['points'] is int
        ? submission['points']
    as int
        : 10;

    final String rejectionReason =
        submission['rejection_reason']
            ?.toString()
            .trim() ??
            '';

    final bool isPending =
        status == 'pending';

    final Color statusColor =
    _statusColor(
      status,
    );

    return Container(
      padding:
      const EdgeInsets.all(
        15,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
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
          Row(
            children: [
              const CircleAvatar(
                backgroundColor:
                Color(
                  0xFFEAF3FF,
                ),
                child: Icon(
                  Icons
                      .person_rounded,
                  color:
                  Color(
                    0xFF2E7CF6,
                  ),
                ),
              ),
              const SizedBox(
                width: 10,
              ),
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
                        color: navy,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                    if (email.isNotEmpty)
                      Text(
                        email,
                        maxLines: 1,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          color:
                          greyText,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration:
                BoxDecoration(
                  color:
                  statusColor
                      .withValues(
                    alpha:
                    0.12,
                  ),
                  borderRadius:
                  BorderRadius
                      .circular(
                    999,
                  ),
                ),
                child: Text(
                  status
                      .toUpperCase(),
                  style: TextStyle(
                    color:
                    statusColor,
                    fontSize: 10,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 14,
          ),
          GestureDetector(
            onTap:
            imageUrl.isEmpty
                ? null
                : () {
              _showFullImage(
                context,
                imageUrl,
              );
            },
            child: ClipRRect(
              borderRadius:
              BorderRadius.circular(
                18,
              ),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child:
                imageUrl.isEmpty
                    ? _imagePlaceholder()
                    : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      imageUrl,
                      fit:
                      BoxFit.cover,
                      loadingBuilder:
                          (
                          context,
                          child,
                          progress,
                          ) {
                        if (progress ==
                            null) {
                          return child;
                        }

                        return _imagePlaceholder(
                          loading:
                          true,
                        );
                      },
                      errorBuilder:
                          (
                          _,
                          __,
                          ___,
                          ) {
                        return _imagePlaceholder();
                      },
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child:
                      Container(
                        padding:
                        const EdgeInsets
                            .all(
                          8,
                        ),
                        decoration:
                        BoxDecoration(
                          color:
                          Colors.black
                              .withValues(
                            alpha:
                            0.52,
                          ),
                          shape:
                          BoxShape.circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .fullscreen_rounded,
                          color:
                          Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 12,
          ),
          Text(
            challengeId,
            style:
            const TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
            ),
          ),
          const SizedBox(
            height: 4,
          ),
          Text(
            status ==
                'approved'
                ? 'Awarded: +$points points'
                : 'Reward: +$points points',
            style:
            TextStyle(
              color:
              status ==
                  'approved'
                  ? const Color(
                0xFF20A451,
              )
                  : const Color(
                0xFF30A95A,
              ),
              fontSize: 12,
              fontWeight:
              FontWeight.w700,
            ),
          ),
          if (status ==
              'rejected' &&
              rejectionReason
                  .isNotEmpty) ...[
            const SizedBox(
              height: 12,
            ),
            Container(
              width:
              double.infinity,
              padding:
              const EdgeInsets
                  .all(
                12,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFFFF3F3,
                ),
                borderRadius:
                BorderRadius
                    .circular(
                  14,
                ),
              ),
              child: Text(
                'Reason: $rejectionReason',
                style:
                const TextStyle(
                  color:
                  Color(
                    0xFFB33A3A,
                  ),
                  fontSize: 11.5,
                  height: 1.4,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(
              height: 14,
            ),
            Row(
              children: [
                Expanded(
                  child:
                  OutlinedButton
                      .icon(
                    onPressed:
                    onReject,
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
                      minimumSize:
                      const Size
                          .fromHeight(
                        46,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          16,
                        ),
                      ),
                    ),
                    icon:
                    const Icon(
                      Icons
                          .close_rounded,
                    ),
                    label:
                    const Text(
                      'Reject',
                    ),
                  ),
                ),
                const SizedBox(
                  width: 10,
                ),
                Expanded(
                  child:
                  ElevatedButton
                      .icon(
                    onPressed:
                    onApprove,
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      const Color(
                        0xFF20A451,
                      ),
                      foregroundColor:
                      Colors.white,
                      elevation: 0,
                      minimumSize:
                      const Size
                          .fromHeight(
                        46,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          16,
                        ),
                      ),
                    ),
                    icon:
                    const Icon(
                      Icons
                          .check_rounded,
                    ),
                    label:
                    const Text(
                      'Approve',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showFullImage(
      BuildContext context,
      String imageUrl,
      ) {
    showDialog<void>(
      context: context,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.94,
      ),
      builder: (dialogContext) {
        return Dialog(
          insetPadding:
          EdgeInsets.zero,
          backgroundColor:
          Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child:
                InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child:
                    Image.network(
                      imageUrl,
                      fit:
                      BoxFit.contain,
                      loadingBuilder:
                          (
                          context,
                          child,
                          progress,
                          ) {
                        if (progress ==
                            null) {
                          return child;
                        }

                        return const Center(
                          child:
                          CircularProgressIndicator(
                            color:
                            Colors.white,
                          ),
                        );
                      },
                      errorBuilder:
                          (
                          _,
                          __,
                          ___,
                          ) {
                        return const Center(
                          child:
                          Column(
                            mainAxisSize:
                            MainAxisSize
                                .min,
                            children: [
                              Icon(
                                Icons
                                    .broken_image_outlined,
                                color:
                                Colors.white70,
                                size: 48,
                              ),
                              SizedBox(
                                height: 10,
                              ),
                              Text(
                                'Unable to load image',
                                style:
                                TextStyle(
                                  color:
                                  Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 18,
                right: 18,
                child:
                SafeArea(
                  child:
                  Material(
                    color:
                    Colors.black
                        .withValues(
                      alpha: 0.45,
                    ),
                    shape:
                    const CircleBorder(),
                    child:
                    IconButton(
                      onPressed: () {
                        Navigator.pop(
                          dialogContext,
                        );
                      },
                      icon:
                      const Icon(
                        Icons
                            .close_rounded,
                        color:
                        Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _imagePlaceholder({
    bool loading = false,
  }) {
    return Container(
      color:
      const Color(
        0xFFF0F3F7,
      ),
      alignment:
      Alignment.center,
      child:
      loading
          ? const CircularProgressIndicator()
          : const Icon(
        Icons
            .broken_image_outlined,
        color: greyText,
        size: 38,
      ),
    );
  }

  Color _statusColor(
      String status,
      ) {
    switch (status) {
      case 'approved':
        return const Color(
          0xFF20A451,
        );

      case 'rejected':
        return const Color(
          0xFFD64545,
        );

      default:
        return const Color(
          0xFFD99400,
        );
    }
  }
}
