import 'package:flutter/material.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';
import 'tourist_profile_page.dart';

class AllFriendsPage
    extends StatefulWidget {
  const AllFriendsPage({
    super.key,
  });

  @override
  State<AllFriendsPage> createState() =>
      _AllFriendsPageState();
}

class _AllFriendsPageState
    extends State<AllFriendsPage> {
  final FriendsController controller =
  FriendsController();

  static const Color navy =
  Color(0xFF102257);

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  late Future<List<FriendUser>>
  future;

  @override
  void initState() {
    super.initState();

    future =
        controller.getMyFriends();
  }

  Future<void> _refresh() async {
    final newFuture =
    controller.getMyFriends();

    setState(() {
      future =
          newFuture;
    });

    await newFuture;
  }

  // =========================================================
  // REMOVE FRIEND CONFIRMATION
  // =========================================================

  Future<void> _confirmRemoveFriend(
      FriendUser friend,
      ) async {
    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (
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
          title: const Text(
            'Remove Friend?',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w800,
              fontSize: 18,
            ),
          ),
          content: Text(
            'Are you sure you want to remove ${friend.fullName} from your friend list?',
            style: const TextStyle(
              color: grey,
              fontSize: 12,
              height: 1.45,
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
                style: TextStyle(
                  color: grey,
                ),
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
                  0xFFD64545,
                ),
                foregroundColor:
                Colors.white,
                elevation: 0,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),
                ),
              ),
              child: const Text(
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
      await controller.removeFriend(
        friend.userId,
      );

      // Refresh immediately after removing.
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
              '${friend.fullName} has been removed from your friends.',
            ),
            behavior:
            SnackBarBehavior
                .floating,
            duration:
            const Duration(
              milliseconds: 1300,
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
          SnackBarBehavior
              .floating,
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
      Colors.white,

      body: SafeArea(
        child: Column(
          children: [
            _header(),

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
                        FriendUser>>(
                  future:
                  future,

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

                    final friends =
                        snapshot.data ??
                            [];

                    if (friends
                        .isEmpty) {
                      return ListView(
                        children:
                        const [
                          SizedBox(
                            height:
                            160,
                          ),

                          Icon(
                            Icons
                                .groups_2_outlined,

                            size:
                            56,

                            color:
                            Color(
                              0xFFB6C1D4,
                            ),
                          ),

                          SizedBox(
                            height:
                            15,
                          ),

                          Text(
                            'You have not added any friends yet.',

                            textAlign:
                            TextAlign.center,

                            style:
                            TextStyle(
                              color:
                              grey,
                            ),
                          ),
                        ],
                      );
                    }

                    return ListView
                        .separated(
                      padding:
                      const EdgeInsets
                          .fromLTRB(
                        16,
                        6,
                        16,
                        28,
                      ),

                      itemCount:
                      friends
                          .length,

                      separatorBuilder:
                          (_, __) =>
                      const Divider(
                        color:
                        Color(
                          0xFFE9EDF4,
                        ),
                      ),

                      itemBuilder:
                          (
                          context,
                          index,
                          ) {
                        final friend =
                        friends[
                        index];

                        return ListTile(
                          contentPadding:
                          const EdgeInsets
                              .symmetric(
                            vertical:
                            7,
                          ),

                          onTap:
                              () {
                            Navigator.push(
                              context,

                              MaterialPageRoute(
                                builder: (_) =>
                                    TouristProfilePage(
                                      userId:
                                      friend.userId,
                                    ),
                              ),
                            );
                          },

                          leading:
                          CircleAvatar(
                            radius:
                            28,

                            backgroundImage:
                            friend.avatarUrl !=
                                null &&
                                friend.avatarUrl!
                                    .isNotEmpty
                                ? NetworkImage(
                              friend.avatarUrl!,
                            )
                                : const AssetImage(
                              'assets/images/glossy_tiger_explorer_mascot.png',
                            ) as ImageProvider,
                          ),

                          title:
                          Text(
                            friend
                                .fullName,

                            style:
                            const TextStyle(
                              color:
                              navy,

                              fontWeight:
                              FontWeight
                                  .w700,
                            ),
                          ),

                          subtitle:
                          Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,

                            children: [
                              const SizedBox(
                                height:
                                3,
                              ),

                              Text(
                                friend
                                    .location,

                                style:
                                const TextStyle(
                                  color:
                                  grey,

                                  fontSize:
                                  10,
                                ),
                              ),

                              const SizedBox(
                                height:
                                3,
                              ),

                              Text(
                                friend
                                    .preference,

                                maxLines:
                                1,

                                overflow:
                                TextOverflow.ellipsis,

                                style:
                                const TextStyle(
                                  color:
                                  grey,

                                  fontSize:
                                  9.5,
                                ),
                              ),
                            ],
                          ),

                          trailing:
                          PopupMenuButton<
                              String>(
                            onSelected:
                                (value) async {
                              if (value ==
                                  'remove') {
                                await _confirmRemoveFriend(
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
                                'remove',

                                child:
                                Text(
                                  'Remove Friend',
                                ),
                              ),
                            ],
                          ),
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

  Widget _header() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        18,
      ),

      child: Row(
        children: [
          Container(
            width:
            46,

            height:
            46,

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
              'My Friends',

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
            width:
            46,
          ),
        ],
      ),
    );
  }
}