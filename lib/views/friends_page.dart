import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';
import 'all_friend_requests_page.dart';
import 'all_friends_page.dart';
import 'search_friends_page.dart';
import 'tourist_profile_page.dart';
import 'friend_qr_page.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({
    super.key,
  });

  @override
  State<FriendsPage> createState() =>
      _FriendsPageState();
}

class _FriendsPageState
    extends State<FriendsPage> {
  final FriendsController controller =
  FriendsController();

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

  late Future<List<FriendRequest>>
  requestsFuture;

  late Future<List<FriendUser>>
  friendsFuture;

  RealtimeChannel? _friendRequestsChannel;
  RealtimeChannel? _friendshipsChannel;

  bool _handlingRequest = false;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _load();

    _setupRealtime();
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    if (_friendRequestsChannel != null) {
      supabase.removeChannel(
        _friendRequestsChannel!,
      );
    }

    if (_friendshipsChannel != null) {
      supabase.removeChannel(
        _friendshipsChannel!,
      );
    }

    super.dispose();
  }

  // =========================================================
  // LOAD
  // =========================================================

  void _load() {
    requestsFuture =
        controller
            .getReceivedFriendRequests();

    friendsFuture =
        controller.getMyFriends();
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> _refresh() async {
    final newRequests =
    controller
        .getReceivedFriendRequests();

    final newFriends =
    controller.getMyFriends();

    if (!mounted) {
      return;
    }

    setState(() {
      requestsFuture =
          newRequests;

      friendsFuture =
          newFriends;
    });

    await Future.wait([
      newRequests,
      newFriends,
    ]);
  }

  // =========================================================
  // REALTIME
  // =========================================================

  void _setupRealtime() {
    // Friend Requests realtime
    _friendRequestsChannel =
        supabase
            .channel(
          'friends_page_requests',
        )
            .onPostgresChanges(
          event:
          PostgresChangeEvent.all,

          schema:
          'public',

          table:
          'friend_requests',

          callback:
              (payload) {
            if (!mounted) {
              return;
            }

            _refresh();
          },
        )
            .subscribe();

    // Friendships realtime
    _friendshipsChannel =
        supabase
            .channel(
          'friends_page_friendships',
        )
            .onPostgresChanges(
          event:
          PostgresChangeEvent.all,

          schema:
          'public',

          table:
          'friendships',

          callback:
              (payload) {
            if (!mounted) {
              return;
            }

            _refresh();
          },
        )
            .subscribe();
  }

  // =========================================================
  // OPEN PROFILE
  // =========================================================

  Future<void> _openTouristProfile(
      String userId,
      ) async {
    await Navigator.push(
      context,

      MaterialPageRoute(
        builder: (_) =>
            TouristProfilePage(
              userId:
              userId,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    await _refresh();
  }

  // =========================================================
  // ACCEPT REQUEST
  // =========================================================

  Future<void> _acceptRequest(
      FriendRequest request,
      ) async {
    if (_handlingRequest) {
      return;
    }

    setState(() {
      _handlingRequest =
      true;
    });

    try {
      await controller
          .acceptFriendRequest(
        requestId:
        request.requestId,

        senderId:
        request.senderId,
      );

      // Immediately update page.
      await _refresh();

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      )
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${request.sender.fullName} is now your friend.',
            ),

            behavior:
            SnackBarBehavior.floating,

            duration:
            const Duration(
              milliseconds:
              1300,
            ),
          ),
        );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            e
                .toString()
                .replaceFirst(
              'Exception: ',
              '',
            ),
          ),

          behavior:
          SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (!mounted) {
        return;
      }

      setState(() {
        _handlingRequest =
        false;
      });
    }
  }

  // =========================================================
  // REJECT CONFIRMATION
  // =========================================================

  Future<void> _confirmRejectRequest(
      FriendRequest request,
      ) async {
    final bool? confirmed =
    await showDialog<bool>(
      context:
      context,

      builder:
          (
          BuildContext dialogContext,
          ) {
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

          title:
          const Text(
            'Reject Friend Request?',

            style:
            TextStyle(
              color:
              navy,

              fontWeight:
              FontWeight.w800,

              fontSize:
              18,
            ),
          ),

          content:
          Text(
            'Are you sure you want to reject the friend request from ${request.sender.fullName}?',

            style:
            const TextStyle(
              color:
              grey,

              fontSize:
              12,

              height:
              1.45,
            ),
          ),

          actions: [
            TextButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child:
              const Text(
                'Cancel',

                style:
                TextStyle(
                  color:
                  grey,
                ),
              ),
            ),

            ElevatedButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFFD64545,
                ),

                foregroundColor:
                Colors.white,

                elevation:
                0,

                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
              ),

              child:
              const Text(
                'Reject',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _rejectRequest(
      request,
    );
  }

  // =========================================================
  // REJECT REQUEST
  // =========================================================

  Future<void> _rejectRequest(
      FriendRequest request,
      ) async {
    if (_handlingRequest) {
      return;
    }

    setState(() {
      _handlingRequest =
      true;
    });

    try {
      await controller
          .rejectFriendRequest(
        requestId:
        request.requestId,
      );

      // Immediately update UI.
      await _refresh();

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      )
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Friend request rejected.',
            ),

            behavior:
            SnackBarBehavior.floating,

            duration:
            Duration(
              milliseconds:
              1200,
            ),
          ),
        );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            e
                .toString()
                .replaceFirst(
              'Exception: ',
              '',
            ),
          ),

          behavior:
          SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (!mounted) {
        return;
      }

      setState(() {
        _handlingRequest =
        false;
      });
    }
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
        child:
        RefreshIndicator(
          color:
          primaryBlue,

          onRefresh:
          _refresh,

          child:
          SingleChildScrollView(
            physics:
            const AlwaysScrollableScrollPhysics(),

            padding:
            const EdgeInsets.fromLTRB(
              16,
              12,
              16,
              28,
            ),

            child: Column(
              children: [
                _header(),

                // Pull the search bar and all content below it slightly upward.
                // The header/grass position is unchanged.
                Transform.translate(
                  offset: const Offset(
                    0,
                    -18,
                  ),
                  child: Column(
                    children: [
                      _searchBar(),

                      const SizedBox(
                        height: 16,
                      ),

                      _friendRequestSection(),

                      const SizedBox(
                        height: 16,
                      ),

                      _myFriendsSection(),
                    ],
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
  // HEADER
  // =========================================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // =====================================================
        // TOP HEADER - MATCH TRAVEL Q&A POSITION
        // =====================================================
        SizedBox(
          width: double.infinity,
          height: 90,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Text(
                'Tourist Friends',
                style: TextStyle(
                  color: navy,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),

              Positioned(
                left: 0,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: 0.07,
                        ),
                        blurRadius: 10,
                        offset: const Offset(
                          0,
                          4,
                        ),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () {
                      Navigator.maybePop(
                        context,
                      );
                    },
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: deepBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // =====================================================
        // FRIENDS INTRO / MASCOT AREA
        // =====================================================
        SizedBox(
          width: double.infinity,
          height: 112,
          child: Stack(
            children: [
              const Positioned(
                left: 8,
                top: 12,
                child: SizedBox(
                  width: 235,
                  child: Text(
                    'Connect with fellow explorers\n'
                        'and share travel experiences! ✨',
                    style: TextStyle(
                      color: grey,
                      fontSize: 12,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              Positioned(
                right: 80,
                bottom: 5,
                child: Image.asset(
                  'assets/images/grass2.png',
                  width: 190,
                  height: 65,
                  fit: BoxFit.contain,
                  errorBuilder:
                      (_, __, ___) =>
                  const SizedBox.shrink(),
                ),
              ),

              Positioned(
                right: 0,
                bottom: 3,
                child: Image.asset(
                  'assets/images/friends_tiger.png',
                  width: 125,
                  height: 125,
                  fit: BoxFit.contain,
                  errorBuilder:
                      (_, __, ___) =>
                  const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // SEARCH BAR
  // =========================================================

  Widget _searchBar() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  const SearchFriendsPage(),
                ),
              );

              if (!mounted) {
                return;
              }

              await _refresh();
            },
            borderRadius:
            BorderRadius.circular(
              22,
            ),
            child: Container(
              height:
              64,
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                17,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFF8FAFD,
                ),
                borderRadius:
                BorderRadius.circular(
                  22,
                ),
                border:
                Border.all(
                  color:
                  const Color(
                    0xFFEDF0F5,
                  ),
                ),
                boxShadow:
                const [
                  BoxShadow(
                    color:
                    Color(
                      0x0A000000,
                    ),
                    blurRadius:
                    8,
                    offset:
                    Offset(
                      0,
                      3,
                    ),
                  ),
                ],
              ),
              child:
              const Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color:
                    deepBlue,
                    size:
                    26,
                  ),
                  SizedBox(
                    width:
                    12,
                  ),
                  Expanded(
                    child:
                    Text(
                      'Search friends or travelers...',
                      style:
                      TextStyle(
                        color:
                        Color(
                          0xFF8A94AA,
                        ),
                        fontSize:
                        12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(
          width: 10,
        ),

        // =====================================================
        // FRIEND QR BUTTON
        // =====================================================

        InkWell(
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                const FriendQrPage(),
              ),
            );

            if (!mounted) {
              return;
            }

            await _refresh();
          },
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          child: Container(
            width: 64,
            height: 64,
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFEAF3FF,
              ),
              borderRadius:
              BorderRadius.circular(
                20,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFDCE8F8,
                ),
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x0A000000,
                  ),
                  blurRadius:
                  8,
                  offset:
                  Offset(
                    0,
                    3,
                  ),
                ),
              ],
            ),
            child:
            const Icon(
              Icons.qr_code_scanner_rounded,
              color:
              primaryBlue,
              size:
              29,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // FRIEND REQUEST SECTION
  // =========================================================

  Widget _friendRequestSection() {
    return FutureBuilder<
        List<FriendRequest>>(
      future:
      requestsFuture,

      builder:
          (
          context,
          snapshot,
          ) {
        if (snapshot
            .connectionState ==
            ConnectionState.waiting) {
          return _loadingCard();
        }

        if (snapshot.hasError) {
          return _errorCard(
            snapshot.error,
          );
        }

        final requests =
            snapshot.data ??
                [];

        // Only maximum 3 requests shown.
        final displayed =
        requests
            .take(3)
            .toList();

        return _sectionCard(
          title:
          'Friend Requests',

          count:
          requests.length,

          showViewAll:
          true,

          onViewAll:
              () async {
            await Navigator.push(
              context,

              MaterialPageRoute(
                builder:
                    (_) =>
                const AllFriendRequestsPage(),
              ),
            );

            if (!mounted) {
              return;
            }

            await _refresh();
          },

          child:
          requests.isEmpty
              ? _empty(
            icon:
            Icons
                .person_add_alt_1_outlined,

            message:
            'No pending friend requests.',
          )
              : Column(
            children:
            List.generate(
              displayed.length,
                  (
                  index,
                  ) {
                return Column(
                  children: [
                    _requestTile(
                      displayed[
                      index],
                    ),

                    if (index !=
                        displayed
                            .length -
                            1)
                      const Divider(
                        height:
                        22,

                        color:
                        Color(
                          0xFFE9EDF4,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // REQUEST TILE
  // =========================================================

  Widget _requestTile(
      FriendRequest request,
      ) {
    return Row(
      children: [
        // =====================================================
        // USER AREA - TAP TO PROFILE
        // =====================================================

        Expanded(
          child:
          InkWell(
            onTap:
                () {
              _openTouristProfile(
                request.senderId,
              );
            },

            borderRadius:
            BorderRadius.circular(
              14,
            ),

            child:
            Padding(
              padding:
              const EdgeInsets.symmetric(
                vertical:
                4,
              ),

              child:
              Row(
                children: [
                  _avatar(
                    request.sender.avatarUrl,

                    radius:
                    27,
                  ),

                  const SizedBox(
                    width:
                    12,
                  ),

                  Expanded(
                    child:
                    Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,

                      children: [
                        Text(
                          request
                              .sender
                              .fullName,

                          style:
                          const TextStyle(
                            color:
                            navy,

                            fontSize:
                            13,

                            fontWeight:
                            FontWeight
                                .w700,
                          ),
                        ),

                        const SizedBox(
                          height:
                          4,
                        ),

                        // Temporarily hardcoded.
                        const Text(
                          'Penang, Malaysia',

                          style:
                          TextStyle(
                            color:
                            grey,

                            fontSize:
                            10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(
          width:
          8,
        ),

        // =====================================================
        // REJECT
        // =====================================================

        _roundAction(
          icon:
          Icons.close_rounded,

          background:
          Colors.white,

          iconColor:
          navy,

          onTap:
          _handlingRequest
              ? () {}
              : () {
            _confirmRejectRequest(
              request,
            );
          },
        ),

        const SizedBox(
          width:
          8,
        ),

        // =====================================================
        // ACCEPT
        // =====================================================

        _roundAction(
          icon:
          Icons.check_rounded,

          background:
          primaryBlue,

          iconColor:
          Colors.white,

          onTap:
          _handlingRequest
              ? () {}
              : () {
            _acceptRequest(
              request,
            );
          },
        ),
      ],
    );
  }

  // =========================================================
  // MY FRIENDS SECTION
  // =========================================================

  Widget _myFriendsSection() {
    return FutureBuilder<
        List<FriendUser>>(
      future:
      friendsFuture,

      builder:
          (
          context,
          snapshot,
          ) {
        if (snapshot
            .connectionState ==
            ConnectionState.waiting) {
          return _loadingCard();
        }

        if (snapshot.hasError) {
          return _errorCard(
            snapshot.error,
          );
        }

        final friends =
            snapshot.data ??
                [];

        // Maximum 5 on homepage.
        final displayed =
        friends
            .take(5)
            .toList();

        return _sectionCard(
          title:
          'My Friends',

          count:
          friends.length,

          showViewAll:
          true,

          onViewAll:
              () async {
            await Navigator.push(
              context,

              MaterialPageRoute(
                builder:
                    (_) =>
                const AllFriendsPage(),
              ),
            );

            if (!mounted) {
              return;
            }

            await _refresh();
          },

          child:
          friends.isEmpty
              ? _empty(
            icon:
            Icons.groups_2_outlined,

            message:
            'You have not added any friends yet.',
          )
              : Column(
            children:
            List.generate(
              displayed.length,
                  (
                  index,
                  ) {
                return Column(
                  children: [
                    _friendTile(
                      displayed[
                      index],
                    ),

                    if (index !=
                        displayed
                            .length -
                            1)
                      const Divider(
                        height:
                        22,

                        color:
                        Color(
                          0xFFE9EDF4,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // FRIEND TILE
  // =========================================================

  Widget _friendTile(
      FriendUser friend,
      ) {
    return InkWell(
      onTap:
          () {
        _openTouristProfile(
          friend.userId,
        );
      },

      borderRadius:
      BorderRadius.circular(
        14,
      ),

      child:
      Padding(
        padding:
        const EdgeInsets.symmetric(
          vertical:
          3,
        ),

        child:
        Row(
          children: [
            _avatar(
              friend.avatarUrl,

              radius:
              27,
            ),

            const SizedBox(
              width:
              12,
            ),

            Expanded(
              child:
              Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,

                children: [
                  Text(
                    friend.fullName,

                    style:
                    const TextStyle(
                      color:
                      navy,

                      fontSize:
                      13,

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
                    friend.location,

                    style:
                    const TextStyle(
                      color:
                      grey,

                      fontSize:
                      9.5,
                    ),
                  ),

                  const SizedBox(
                    height:
                    3,
                  ),

                  Text(
                    friend.preference,

                    maxLines:
                    1,

                    overflow:
                    TextOverflow
                        .ellipsis,

                    style:
                    const TextStyle(
                      color:
                      Color(
                        0xFF66728E,
                      ),

                      fontSize:
                      9.5,
                    ),
                  ),
                ],
              ),
            ),

            PopupMenuButton<String>(
              icon:
              const Icon(
                Icons
                    .more_horiz_rounded,

                color:
                navy,
              ),

              onSelected:
                  (value) async {
                if (value ==
                    'profile') {
                  await _openTouristProfile(
                    friend.userId,
                  );
                }

                if (value ==
                    'remove') {
                  await _confirmRemove(
                    friend,
                  );
                }
              },

              itemBuilder:
                  (_) =>
              const [
                PopupMenuItem<
                    String>(
                  value:
                  'profile',

                  child:
                  Row(
                    children: [
                      Icon(
                        Icons
                            .person_outline_rounded,

                        size:
                        19,
                      ),

                      SizedBox(
                        width:
                        8,
                      ),

                      Text(
                        'View Profile',
                      ),
                    ],
                  ),
                ),

                PopupMenuItem<
                    String>(
                  value:
                  'remove',

                  child:
                  Row(
                    children: [
                      Icon(
                        Icons
                            .person_remove_outlined,

                        color:
                        Colors.red,

                        size:
                        19,
                      ),

                      SizedBox(
                        width:
                        8,
                      ),

                      Text(
                        'Remove Friend',

                        style:
                        TextStyle(
                          color:
                          Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SECTION CARD
  // =========================================================

  Widget _sectionCard({
    required String title,
    required int count,
    required bool showViewAll,
    required VoidCallback onViewAll,
    required Widget child,
  }) {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.all(
        16,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFEDF0F5,
          ),
        ),
        boxShadow:
        const [
          BoxShadow(
            color:
            Color(
              0x0B000000,
            ),
            blurRadius:
            12,
            offset:
            Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child:
      Column(
        children: [
          Row(
            children: [
              Text(
                '$title ($count)',
                style:
                const TextStyle(
                  color:
                  navy,
                  fontSize:
                  16,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const Spacer(),

              if (showViewAll)
                InkWell(
                  onTap:
                  onViewAll,
                  borderRadius:
                  BorderRadius.circular(
                    8,
                  ),
                  child:
                  const Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style:
                        TextStyle(
                          color:
                          primaryBlue,
                          fontSize:
                          11,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                      SizedBox(
                        width:
                        2,
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size:
                        18,
                        color:
                        primaryBlue,
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(
            height:
            10,
          ),

          child,
        ],
      ),
    );
  }

  // =========================================================
  // AVATAR
  // =========================================================

  Widget _avatar(
      String? url, {
        required double radius,
      }) {
    final bool valid =
        url != null &&
            url.isNotEmpty;

    return CircleAvatar(
      radius:
      radius,

      backgroundColor:
      const Color(
        0xFFEAF3FF,
      ),

      backgroundImage:
      valid
          ? NetworkImage(
        url,
      )
          : const AssetImage(
        'assets/images/glossy_tiger_explorer_mascot.png',
      ) as ImageProvider,
    );
  }

  // =========================================================
  // ROUND ACTION
  // =========================================================

  Widget _roundAction({
    required IconData icon,
    required Color background,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap:
      onTap,

      customBorder:
      const CircleBorder(),

      child:
      Container(
        width:
        43,

        height:
        43,

        decoration:
        BoxDecoration(
          color:
          background,

          shape:
          BoxShape.circle,

          border:
          Border.all(
            color:
            const Color(
              0xFFE5EAF2,
            ),
          ),
        ),

        child:
        Icon(
          icon,

          color:
          iconColor,

          size:
          23,
        ),
      ),
    );
  }

  // =========================================================
  // EMPTY
  // =========================================================

  Widget _empty({
    required IconData icon,
    required String message,
  }) {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        vertical:
        28,
      ),

      child:
      Column(
        children: [
          Icon(
            icon,

            size:
            47,

            color:
            const Color(
              0xFFB6C1D4,
            ),
          ),

          const SizedBox(
            height:
            12,
          ),

          Text(
            message,

            textAlign:
            TextAlign.center,

            style:
            const TextStyle(
              color:
              grey,

              fontSize:
              11,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LOADING
  // =========================================================

  Widget _loadingCard() {
    return Container(
      height:
      130,

      alignment:
      Alignment.center,

      decoration:
      BoxDecoration(
        borderRadius:
        BorderRadius.circular(
          24,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFEDF0F5,
          ),
        ),
      ),

      child:
      const CircularProgressIndicator(
        color:
        primaryBlue,
      ),
    );
  }

  // =========================================================
  // ERROR
  // =========================================================

  Widget _errorCard(
      Object? error,
      ) {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.all(
        20,
      ),

      child:
      Text(
        'Unable to load data\n$error',

        textAlign:
        TextAlign.center,

        style:
        const TextStyle(
          color:
          grey,

          fontSize:
          11,
        ),
      ),
    );
  }

  // =========================================================
  // REMOVE FRIEND CONFIRMATION
  // =========================================================

  Future<void> _confirmRemove(
      FriendUser friend,
      ) async {
    final bool? confirmed =
    await showDialog<bool>(
      context:
      context,

      builder:
          (
          BuildContext dialogContext,
          ) {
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

          title:
          const Text(
            'Remove Friend?',

            style:
            TextStyle(
              color:
              navy,

              fontWeight:
              FontWeight.w800,
            ),
          ),

          content:
          Text(
            'Remove ${friend.fullName} from your friend list?',

            style:
            const TextStyle(
              color:
              grey,

              height:
              1.4,
            ),
          ),

          actions: [
            TextButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child:
              const Text(
                'Cancel',
              ),
            ),

            ElevatedButton(
              onPressed:
                  () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFFD64545,
                ),

                foregroundColor:
                Colors.white,
              ),

              child:
              const Text(
                'Remove',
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
      await controller
          .removeFriend(
        friend.userId,
      );

      await _refresh();

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content:
          Text(
            '${friend.fullName} has been removed from your friends.',
          ),

          behavior:
          SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content:
          Text(
            e.toString(),
          ),

          behavior:
          SnackBarBehavior.floating,
        ),
      );
    }
  }
}
