import 'dart:async';

import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class UserNotificationListener extends StatefulWidget {
  const UserNotificationListener({super.key, required this.child});

  final Widget child;

  @override
  State<UserNotificationListener> createState() =>
      _UserNotificationListenerState();
}

class _UserNotificationListenerState extends State<UserNotificationListener>
    with WidgetsBindingObserver {
  static const String _referenceBucket = 'mini-challenge-reference';

  RealtimeChannel? _channel;

  final List<Map<String, dynamic>> _queue = [];
  final Set<String> _queuedOrShownIds = <String>{};

  bool _isShowing = false;
  bool _disposed = false;

  String? get _currentUserId => DatabaseLink.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startNotificationListener();
    });
  }

  @override
  void didUpdateWidget(covariant UserNotificationListener oldWidget) {
    super.didUpdateWidget(oldWidget);

    final String? currentUserId = _currentUserId;

    if (currentUserId == null) {
      _stopRealtime();
      _queue.clear();
      _queuedOrShownIds.clear();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUnreadNotifications();
    }
  }

  // ============================================================
  // START
  // ============================================================

  Future<void> _startNotificationListener() async {
    final String? userId = _currentUserId;

    if (userId == null) {
      return;
    }

    await _stopRealtime();

    if (!mounted || _disposed) {
      return;
    }

    _channel = DatabaseLink.client
        .channel('user_notifications_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'user_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload payload) {
            final Map<String, dynamic> row = Map<String, dynamic>.from(
              payload.newRecord,
            );

            _enqueueNotification(row);
          },
        )
        .subscribe();

    // Important:
    // If approval happened while the user was logged out or the app
    // was closed, unread rows are loaded here after login / app start.
    await _loadUnreadNotifications();
  }

  // ============================================================
  // LOAD UNREAD
  // ============================================================

  Future<void> _loadUnreadNotifications() async {
    final String? userId = _currentUserId;

    if (userId == null || !mounted || _disposed) {
      return;
    }

    try {
      final List<dynamic> raw = await DatabaseLink.client
          .from('user_notifications')
          .select(
            'id, user_id, type, title, message, points, '
            'challenge_id, submission_id, is_read, created_at',
          )
          .eq('user_id', userId)
          .eq('is_read', false)
          .order('created_at', ascending: true);

      for (final dynamic item in raw) {
        if (item is Map) {
          _enqueueNotification(Map<String, dynamic>.from(item));
        }
      }
    } catch (e) {
      debugPrint('LOAD USER NOTIFICATIONS ERROR: $e');
    }
  }

  // ============================================================
  // QUEUE
  // ============================================================

  void _enqueueNotification(Map<String, dynamic> notification) {
    if (!mounted || _disposed) {
      return;
    }

    final String id = notification['id']?.toString().trim() ?? '';

    if (id.isEmpty || _queuedOrShownIds.contains(id)) {
      return;
    }

    _queuedOrShownIds.add(id);

    _queue.add(notification);

    _showNextNotification();
  }

  Future<void> _showNextNotification() async {
    if (_isShowing || _queue.isEmpty || !mounted || _disposed) {
      return;
    }

    _isShowing = true;

    final Map<String, dynamic> notification = _queue.removeAt(0);

    try {
      await _showNotificationDialog(notification);

      await _markAsRead(notification);
    } finally {
      _isShowing = false;

      if (mounted && !_disposed && _queue.isNotEmpty) {
        Future<void>.delayed(
          const Duration(milliseconds: 180),
          _showNextNotification,
        );
      }
    }
  }

  // ============================================================
  // APPROVED DIALOG
  // ============================================================

  Future<void> _showNotificationDialog(
    Map<String, dynamic> notification,
  ) async {
    if (!mounted) {
      return;
    }

    final int points = notification['points'] is num
        ? (notification['points'] as num).toInt()
        : 0;

    final String challengeId =
        notification['challenge_id']?.toString().trim() ?? '';

    String? badgeImageUrl;

    if (challengeId.isNotEmpty) {
      try {
        final List<dynamic> challengeRows = await DatabaseLink.client
            .from('mini_challenges')
            .select('challenge_code, badge_image_path')
            .eq('challenge_code', challengeId)
            .limit(1);

        if (challengeRows.isNotEmpty) {
          final Map<String, dynamic> challenge = Map<String, dynamic>.from(
            challengeRows.first as Map,
          );

          final String badgeImagePath =
              challenge['badge_image_path']?.toString().trim() ?? '';

          if (badgeImagePath.isNotEmpty) {
            badgeImageUrl = await DatabaseLink.client.storage
                .from(_referenceBucket)
                .createSignedUrl(badgeImagePath, 60 * 60);
          }
        }
      } catch (e) {
        debugPrint('LOAD APPROVAL BADGE IMAGE ERROR: $e');
      }
    }

    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.28),
      builder: (dialogContext) {
        return _GamingRewardDialog(
          badgeImageUrl: badgeImageUrl,
          points: points,
        );
      },
    );
  }

  // ============================================================
  // MARK READ
  // ============================================================

  Future<void> _markAsRead(Map<String, dynamic> notification) async {
    final String id = notification['id']?.toString().trim() ?? '';

    if (id.isEmpty) {
      return;
    }

    try {
      await DatabaseLink.client
          .from('user_notifications')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id);
    } catch (e) {
      debugPrint('MARK NOTIFICATION READ ERROR: $e');

      // If marking failed, allow it to be fetched again later.
      _queuedOrShownIds.remove(id);
    }
  }

  // ============================================================
  // CLEANUP
  // ============================================================

  Future<void> _stopRealtime() async {
    final RealtimeChannel? channel = _channel;

    _channel = null;

    if (channel != null) {
      try {
        await DatabaseLink.client.removeChannel(channel);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;

    WidgetsBinding.instance.removeObserver(this);

    _stopRealtime();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class _GamingRewardDialog extends StatefulWidget {
  const _GamingRewardDialog({
    required this.badgeImageUrl,
    required this.points,
  });

  final String? badgeImageUrl;
  final int points;

  @override
  State<_GamingRewardDialog> createState() => _GamingRewardDialogState();
}

class _GamingRewardDialogState extends State<_GamingRewardDialog>
    with TickerProviderStateMixin {
  late final ConfettiController _leftConfettiController;
  late final ConfettiController _rightConfettiController;
  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  late final AnimationController _enterController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _leftConfettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );

    _rightConfettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );

    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..forward();

    _fadeAnimation = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutBack),
    );

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) {
        return;
      }

      _leftConfettiController.play();
      _rightConfettiController.play();
    });
  }

  @override
  void dispose() {
    _leftConfettiController.dispose();
    _rightConfettiController.dispose();
    _spinController.dispose();
    _pulseController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);

    final double badgeSize = (screen.width * 0.64)
        .clamp(230.0, 300.0)
        .toDouble();

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: GestureDetector(
          onTap: () {
            Navigator.of(context).pop();
          },
          child: Stack(
            children: [
              Positioned(
                left: 12,
                top: screen.height * 0.22,
                child: ConfettiWidget(
                  confettiController: _leftConfettiController,
                  blastDirection: -0.35,
                  emissionFrequency: 0.06,
                  numberOfParticles: 18,
                  maxBlastForce: 20,
                  minBlastForce: 10,
                  gravity: 0.22,
                  shouldLoop: false,
                  colors: const [
                    Color(0xFFFFD54F),
                    Color(0xFF42A5F5),
                    Color(0xFFFF6E6E),
                    Color(0xFF66BB6A),
                    Colors.white,
                  ],
                ),
              ),
              Positioned(
                right: 12,
                top: screen.height * 0.22,
                child: ConfettiWidget(
                  confettiController: _rightConfettiController,
                  blastDirection: 3.49,
                  emissionFrequency: 0.06,
                  numberOfParticles: 18,
                  maxBlastForce: 20,
                  minBlastForce: 10,
                  gravity: 0.22,
                  shouldLoop: false,
                  colors: const [
                    Color(0xFFFFD54F),
                    Color(0xFF42A5F5),
                    Color(0xFFFF6E6E),
                    Color(0xFF66BB6A),
                    Colors.white,
                  ],
                ),
              ),
              Center(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 32),
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(
                          color: const Color(0xFFF0D884),
                          width: 1.3,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x30000000),
                            blurRadius: 28,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: Listenable.merge([
                              _spinController,
                              _pulseController,
                            ]),
                            builder: (context, child) {
                              final double turns = Curves.easeOutCubic
                                  .transform(_spinController.value);

                              return Transform.scale(
                                scale: _pulseAnimation.value,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0012)
                                    ..rotateY(turns * 6.283185307179586),
                                  child: child,
                                ),
                              );
                            },
                            child: SizedBox(
                              width: badgeSize,
                              height: badgeSize,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: badgeSize * 0.98,
                                    height: badgeSize * 0.98,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          Color(0x55FFE066),
                                          Color(0x22FFE066),
                                          Color(0x00FFFFFF),
                                        ],
                                        stops: [0.0, 0.55, 1.0],
                                      ),
                                    ),
                                  ),
                                  _GamingBadgeImage(
                                    badgeImageUrl: widget.badgeImageUrl,
                                    size: badgeSize * 0.88,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCCFFF4D9),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFE9D27C),
                                width: 1.4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x22FFBE2E),
                                  blurRadius: 18,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFE6A100),
                                  size: 29,
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  '+${widget.points} point',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    color: Color(0xFF8F5A00),
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).pop();
                              },
                              borderRadius: BorderRadius.circular(999),
                              child: Ink(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFDF8EA),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFE6D18A),
                                    width: 1.3,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x15000000),
                                      blurRadius: 10,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Color(0xFF8F5A00),
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GamingBadgeImage extends StatelessWidget {
  const _GamingBadgeImage({required this.badgeImageUrl, required this.size});

  final String? badgeImageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String url = badgeImageUrl?.trim() ?? '';

    if (url.isEmpty) {
      return Icon(
        Icons.workspace_premium_rounded,
        color: const Color(0xFFFFC938),
        size: size * 0.58,
      );
    }

    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }

        return const Center(
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Color(0xFF1D8CF8),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Icon(
          Icons.workspace_premium_rounded,
          color: const Color(0xFFFFC938),
          size: size * 0.58,
        );
      },
    );
  }
}
