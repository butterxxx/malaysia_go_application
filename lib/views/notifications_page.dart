import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'friends_page.dart';
import 'post_detail_page.dart';
import 'tourist_profile_page.dart';
import '../trip_invitations_page.dart';
import '../upcoming_trips_page.dart';

class NotificationsPage
    extends StatefulWidget {
  const NotificationsPage({
    super.key,
  });

  @override
  State<NotificationsPage>
  createState() =>
      _NotificationsPageState();
}

class _NotificationsPageState
    extends State<NotificationsPage> {
  final SupabaseClient supabase =
      Supabase.instance.client;

  static const Color navy =
  Color(0xFF102257);

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  late Future<
      List<Map<String, dynamic>>>
  notificationsFuture;

  String get currentUserId {
    final user =
        supabase.auth.currentUser;

    if (user == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    return user.id;
  }

  @override
  void initState() {
    super.initState();

    notificationsFuture =
        _loadNotifications();
  }

  // =========================================================
  // LOAD NOTIFICATIONS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  _loadNotifications() async {
    final response =
    await supabase
        .from('notifications')
        .select('''
              id,
              recipient_user_id,
              actor_user_id,
              notification_type,
              title,
              message,
              reference_id,
              is_read,
              created_at,
              actor_profile:profiles!notification_actor_user_id_fkey(
                id,
                full_name,
                avatar_url
              )
            ''')
        .eq(
      'recipient_user_id',
      currentUserId,
    )
        .order(
      'created_at',
      ascending: false,
    );

    return List<
        Map<String, dynamic>>.from(
      response,
    );
  }

  Future<void> _refresh() async {
    final future =
    _loadNotifications();

    setState(() {
      notificationsFuture =
          future;
    });

    await future;
  }

  // =========================================================
  // MARK AS READ
  // =========================================================

  Future<void> _markAsRead(
      Map<String, dynamic>
      notification,
      ) async {
    if (notification['is_read'] ==
        true) {
      return;
    }

    final id =
    notification['id']
        ?.toString();

    if (id == null ||
        id.isEmpty) {
      return;
    }

    await supabase
        .from('notifications')
        .update({
      'is_read':
      true,
    })
        .eq(
      'id',
      id,
    )
        .eq(
      'recipient_user_id',
      currentUserId,
    );

    notification['is_read'] =
    true;
  }

  // =========================================================
  // OPEN NOTIFICATION
  // =========================================================

  Future<void> _openNotification(
      Map<String, dynamic>
      notification,
      ) async {
    try {
      await _markAsRead(
        notification,
      );

      if (!mounted) {
        return;
      }

      final type =
          notification[
          'notification_type']
              ?.toString() ??
              '';

      final referenceId =
      notification[
      'reference_id']
          ?.toString();

      final actorUserId =
      notification[
      'actor_user_id']
          ?.toString();

      if (type ==
          'trip_invite') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const TripInvitationsPage(),
          ),
        );
      } else if (type ==
          'trip_joined') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const UpcomingTripsPage(),
          ),
        );
      } else if (type ==
          'post_comment' ||
          type ==
              'post_like') {
        if (referenceId ==
            null ||
            referenceId.isEmpty) {
          _showMessage(
            'This post is no longer available.',
          );
          return;
        }

        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PostDetailPage(
                  postId:
                  referenceId,
                ),
          ),
        );
      } else if (type ==
          'friend_request') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
            const FriendsPage(),
          ),
        );
      } else if (type ==
          'friend_accepted') {
        if (actorUserId != null &&
            actorUserId.isNotEmpty) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  TouristProfilePage(
                    userId:
                    actorUserId,
                  ),
            ),
          );
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const FriendsPage(),
            ),
          );
        }
      }

      if (!mounted) {
        return;
      }

      await _refresh();
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(
        _cleanError(
          error,
        ),
      );
    }
  }

  String _cleanError(
      Object error,
      ) {
    return error
        .toString()
        .replaceFirst(
      'Exception: ',
      '',
    )
        .replaceFirst(
      'PostgrestException(message: ',
      '',
    );
  }

  void _showMessage(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    )
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
          Text(
            message,
          ),
          behavior:
          SnackBarBehavior
              .floating,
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
      Colors.white,

      body: SafeArea(
        child: Column(
          children: [
            _header(),

            const SizedBox(
              height: 12,
            ),

            Expanded(
              child:
              RefreshIndicator(
                color:
                primaryBlue,

                onRefresh:
                _refresh,

                child:
                FutureBuilder<
                    List<
                        Map<String,
                            dynamic>>>(
                  future:
                  notificationsFuture,

                  builder:
                      (
                      context,
                      snapshot,
                      ) {
                    if (snapshot
                        .connectionState ==
                        ConnectionState
                            .waiting) {
                      return const Center(
                        child:
                        CircularProgressIndicator(
                          color:
                          primaryBlue,
                        ),
                      );
                    }

                    if (snapshot
                        .hasError) {
                      return ListView(
                        physics:
                        const AlwaysScrollableScrollPhysics(),

                        padding:
                        const EdgeInsets.all(
                          28,
                        ),

                        children: [
                          const SizedBox(
                            height:
                            100,
                          ),

                          const Icon(
                            Icons
                                .notifications_off_outlined,
                            size:
                            55,
                            color:
                            Color(
                              0xFFB6C1D4,
                            ),
                          ),

                          const SizedBox(
                            height:
                            14,
                          ),

                          const Text(
                            'Unable to load notifications.',

                            textAlign:
                            TextAlign.center,

                            style:
                            TextStyle(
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
                            6,
                          ),

                          Text(
                            _cleanError(
                              snapshot
                                  .error!,
                            ),

                            textAlign:
                            TextAlign.center,

                            style:
                            const TextStyle(
                              color:
                              grey,
                              fontSize:
                              10,
                            ),
                          ),
                        ],
                      );
                    }

                    final notifications =
                        snapshot.data ??
                            <
                                Map<String,
                                    dynamic>>[];

                    if (notifications
                        .isEmpty) {
                      return _emptyState();
                    }

                    return ListView
                        .separated(
                      physics:
                      const AlwaysScrollableScrollPhysics(),

                      padding:
                      const EdgeInsets.fromLTRB(
                        16,
                        2,
                        16,
                        30,
                      ),

                      itemCount:
                      notifications
                          .length,

                      separatorBuilder:
                          (_, __) =>
                      const SizedBox(
                        height:
                        9,
                      ),

                      itemBuilder:
                          (
                          context,
                          index,
                          ) {
                        return _notificationTile(
                          notifications[
                          index],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _header() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        8,
      ),

      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,

            decoration:
            BoxDecoration(
              color:
              Colors.white,

              shape:
              BoxShape.circle,

              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black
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

            child: IconButton(
              onPressed:
                  () =>
                  Navigator
                      .maybePop(
                    context,
                  ),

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
              'Notifications',

              textAlign:
              TextAlign.center,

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
    );
  }

  // =========================================================
  // NOTIFICATION TILE
  // =========================================================

  Widget _notificationTile(
      Map<String, dynamic>
      notification,
      ) {
    final bool isRead =
        notification[
        'is_read'] ==
            true;

    final type =
        notification[
        'notification_type']
            ?.toString() ??
            '';

    final title =
        notification['title']
            ?.toString() ??
            'Notification';

    final message =
        notification['message']
            ?.toString() ??
            '';

    final createdAt =
    DateTime.tryParse(
      notification[
      'created_at']
          ?.toString() ??
          '',
    );

    final actorProfile =
    notification[
    'actor_profile'];

    String? avatarUrl;

    if (actorProfile is Map) {
      avatarUrl =
          actorProfile[
          'avatar_url']
              ?.toString();
    }

    return Material(
      color:
      isRead
          ? Colors.white
          : const Color(
        0xFFF4F8FF,
      ),

      borderRadius:
      BorderRadius.circular(
        18,
      ),

      child: InkWell(
        onTap:
            () =>
            _openNotification(
              notification,
            ),

        borderRadius:
        BorderRadius.circular(
          18,
        ),

        child: Container(
          padding:
          const EdgeInsets.all(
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
              isRead
                  ? const Color(
                0xFFE8ECF3,
              )
                  : const Color(
                0xFFD6E7FF,
              ),
            ),
          ),

          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment
                .start,

            children: [
              _notificationAvatar(
                type:
                type,
                avatarUrl:
                avatarUrl,
              ),

              const SizedBox(
                width: 12,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,

                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,

                            style:
                            TextStyle(
                              color:
                              navy,

                              fontSize:
                              12.5,

                              fontWeight:
                              isRead
                                  ? FontWeight
                                  .w700
                                  : FontWeight
                                  .w800,
                            ),
                          ),
                        ),

                        if (!isRead)
                          Container(
                            width:
                            8,
                            height:
                            8,

                            decoration:
                            const BoxDecoration(
                              color:
                              primaryBlue,

                              shape:
                              BoxShape
                                  .circle,
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(
                      height: 4,
                    ),

                    Text(
                      message,

                      style:
                      const TextStyle(
                        color:
                        grey,

                        fontSize:
                        10.5,

                        height:
                        1.4,
                      ),
                    ),

                    const SizedBox(
                      height: 7,
                    ),

                    Text(
                      _formatTime(
                        createdAt,
                      ),

                      style:
                      const TextStyle(
                        color:
                        Color(
                          0xFF9AA4B8,
                        ),

                        fontSize:
                        9,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width: 6,
              ),

              const Padding(
                padding:
                EdgeInsets.only(
                  top: 17,
                ),

                child: Icon(
                  Icons
                      .chevron_right_rounded,

                  size: 21,

                  color:
                  Color(
                    0xFF8A95AC,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notificationAvatar({
    required String type,
    required String?
    avatarUrl,
  }) {
    if (avatarUrl != null &&
        avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 24,

        backgroundColor:
        const Color(
          0xFFEAF3FF,
        ),

        backgroundImage:
        NetworkImage(
          avatarUrl,
        ),
      );
    }

    IconData icon;
    Color iconColor;
    Color background;

    switch (type) {
      case 'friend_request':
        icon =
            Icons
                .person_add_alt_1_rounded;
        iconColor =
        const Color(
          0xFF8E5DE7,
        );
        background =
        const Color(
          0xFFF0E5FF,
        );
        break;

      case 'friend_accepted':
        icon =
            Icons
                .people_alt_rounded;
        iconColor =
        const Color(
          0xFF32B967,
        );
        background =
        const Color(
          0xFFE4F8EB,
        );
        break;

      case 'post_comment':
        icon =
            Icons
                .chat_bubble_rounded;
        iconColor =
            primaryBlue;
        background =
        const Color(
          0xFFE4F1FF,
        );
        break;

      case 'post_like':
        icon =
            Icons
                .favorite_rounded;
        iconColor =
        const Color(
          0xFFFF4D6D,
        );
        background =
        const Color(
          0xFFFFE8ED,
        );
        break;

      case 'trip_invite':
        icon =
            Icons
                .card_travel_rounded;
        iconColor =
        const Color(
          0xFFFF9800,
        );
        background =
        const Color(
          0xFFFFF3E0,
        );
        break;

      case 'trip_joined':
        icon =
            Icons
                .group_add_rounded;
        iconColor =
        const Color(
          0xFF32B967,
        );
        background =
        const Color(
          0xFFE4F8EB,
        );
        break;

      default:
        icon =
            Icons
                .notifications_rounded;
        iconColor =
            primaryBlue;
        background =
        const Color(
          0xFFE4F1FF,
        );
    }

    return Container(
      width: 48,
      height: 48,

      decoration:
      BoxDecoration(
        color:
        background,

        shape:
        BoxShape.circle,
      ),

      child: Icon(
        icon,

        color:
        iconColor,

        size: 23,
      ),
    );
  }

  // =========================================================
  // EMPTY STATE
  // =========================================================

  Widget _emptyState() {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),

      padding:
      const EdgeInsets.symmetric(
        horizontal: 28,
      ),

      children: const [
        SizedBox(
          height: 130,
        ),

        Icon(
          Icons
              .notifications_none_rounded,

          size: 58,

          color:
          Color(
            0xFFB6C1D4,
          ),
        ),

        SizedBox(
          height: 14,
        ),

        Text(
          'You\'re all caught up!',

          textAlign:
          TextAlign.center,

          style:
          TextStyle(
            color:
            navy,

            fontSize: 15,

            fontWeight:
            FontWeight
                .w800,
          ),
        ),

        SizedBox(
          height: 6,
        ),

        Text(
          'Friend requests, comments and other community updates will appear here.',

          textAlign:
          TextAlign.center,

          style:
          TextStyle(
            color:
            grey,

            fontSize: 10.5,

            height: 1.45,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TIME
  // =========================================================

  String _formatTime(
      DateTime? value,
      ) {
    if (value == null) {
      return '';
    }

    final local =
    value.toLocal();

    final difference =
    DateTime.now()
        .difference(
      local,
    );

    if (difference.inSeconds <
        60) {
      return 'Just now';
    }

    if (difference.inMinutes <
        60) {
      return '${difference.inMinutes}m ago';
    }

    if (difference.inHours <
        24) {
      return '${difference.inHours}h ago';
    }

    if (difference.inDays <
        7) {
      return '${difference.inDays}d ago';
    }

    final day =
    local.day
        .toString()
        .padLeft(
      2,
      '0',
    );

    final month =
    local.month
        .toString()
        .padLeft(
      2,
      '0',
    );

    return '$day/$month/${local.year}';
  }
}
