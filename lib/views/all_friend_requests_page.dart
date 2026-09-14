import 'package:flutter/material.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';

class AllFriendRequestsPage
    extends StatefulWidget {
  const AllFriendRequestsPage({
    super.key,
  });

  @override
  State<AllFriendRequestsPage>
  createState() =>
      _AllFriendRequestsPageState();
}

class _AllFriendRequestsPageState
    extends State<AllFriendRequestsPage> {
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

  late Future<List<FriendRequest>>
  future;

  @override
  void initState() {
    super.initState();

    future =
        controller
            .getReceivedFriendRequests();
  }

  Future<void> _refresh() async {
    final newFuture =
    controller
        .getReceivedFriendRequests();

    setState(() {
      future =
          newFuture;
    });

    await newFuture;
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
                        FriendRequest>>(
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

                    final requests =
                        snapshot.data ??
                            [];

                    if (requests
                        .isEmpty) {
                      return ListView(
                        children:
                        const [
                          SizedBox(
                            height:
                            150,
                          ),

                          Icon(
                            Icons
                                .person_add_alt_1_outlined,

                            size:
                            55,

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
                            'No pending friend requests.',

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
                          .all(
                        16,
                      ),

                      itemCount:
                      requests
                          .length,

                      separatorBuilder:
                          (_, __) =>
                      const Divider(),

                      itemBuilder:
                          (
                          context,
                          index,
                          ) {
                        final request =
                        requests[
                        index];

                        return Padding(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            vertical:
                            10,
                          ),

                          child:
                          Row(
                            children: [
                              CircleAvatar(
                                radius:
                                28,

                                backgroundImage:
                                request.sender.avatarUrl !=
                                    null &&
                                    request.sender.avatarUrl!
                                        .isNotEmpty
                                    ? NetworkImage(
                                  request.sender.avatarUrl!,
                                )
                                    : const AssetImage(
                                  'assets/images/glossy_tiger_explorer_mascot.png',
                                ) as ImageProvider,
                              ),

                              const SizedBox(
                                width:
                                12,
                              ),

                              Expanded(
                                child:
                                Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,

                                  children: [
                                    Text(
                                      request
                                          .sender
                                          .fullName,

                                      style:
                                      const TextStyle(
                                        color:
                                        navy,

                                        fontWeight:
                                        FontWeight.w700,
                                      ),
                                    ),

                                    const SizedBox(
                                      height:
                                      4,
                                    ),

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

                              IconButton(
                                onPressed:
                                    () async {
                                  await controller
                                      .rejectFriendRequest(
                                    requestId:
                                    request.requestId,
                                  );

                                  await _refresh();
                                },

                                icon:
                                const Icon(
                                  Icons
                                      .close_rounded,

                                  color:
                                  navy,
                                ),
                              ),

                              Container(
                                decoration:
                                const BoxDecoration(
                                  color:
                                  primaryBlue,

                                  shape:
                                  BoxShape.circle,
                                ),

                                child:
                                IconButton(
                                  onPressed:
                                      () async {
                                    await controller
                                        .acceptFriendRequest(
                                      requestId:
                                      request.requestId,

                                      senderId:
                                      request.senderId,
                                    );

                                    await _refresh();
                                  },

                                  icon:
                                  const Icon(
                                    Icons
                                        .check_rounded,

                                    color:
                                    Colors.white,
                                  ),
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
          _backButton(),

          const Expanded(
            child: Text(
              'Friend Requests',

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

  Widget _backButton() {
    return Container(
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
    );
  }
}