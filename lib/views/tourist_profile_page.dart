import 'package:flutter/material.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';

class TouristProfilePage
    extends StatefulWidget {
  final String userId;

  const TouristProfilePage({
    super.key,
    required this.userId,
  });

  @override
  State<TouristProfilePage>
  createState() =>
      _TouristProfilePageState();
}

class _TouristProfilePageState
    extends State<TouristProfilePage> {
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

  late Future<FriendUser>
  profileFuture;

  bool loadingAction = false;

  bool isFriend = false;

  String? requestStatus;

  @override
  void initState() {
    super.initState();

    profileFuture =
        controller.getTouristById(
          widget.userId,
        );

    _loadRelationship();
  }

  Future<void> _loadRelationship() async {
    final friend =
    await controller.isFriend(
      widget.userId,
    );

    final status =
    await controller
        .getFriendRequestStatus(
      widget.userId,
    );

    if (!mounted) return;

    setState(() {
      isFriend = friend;
      requestStatus = status;
    });
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,

      body: SafeArea(
        child:
        FutureBuilder<
            FriendUser>(
          future:
          profileFuture,

          builder:
              (
              context,
              snapshot,
              ) {
            if (!snapshot.hasData) {
              return const Center(
                child:
                CircularProgressIndicator(
                  color:
                  primaryBlue,
                ),
              );
            }

            final tourist =
            snapshot.data!;

            return Column(
              children: [
                _header(),

                const SizedBox(
                  height:
                  25,
                ),

                CircleAvatar(
                  radius:
                  58,

                  backgroundColor:
                  const Color(
                    0xFFEAF3FF,
                  ),

                  backgroundImage:
                  tourist.avatarUrl !=
                      null &&
                      tourist.avatarUrl!
                          .isNotEmpty
                      ? NetworkImage(
                    tourist.avatarUrl!,
                  )
                      : const AssetImage(
                    'assets/images/glossy_tiger_explorer_mascot.png',
                  ) as ImageProvider,
                ),

                const SizedBox(
                  height:
                  15,
                ),

                Text(
                  tourist.fullName,

                  style:
                  const TextStyle(
                    color:
                    navy,

                    fontSize:
                    22,

                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height:
                  7,
                ),

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,

                  children: [
                    const Icon(
                      Icons
                          .location_on_outlined,

                      size:
                      17,

                      color:
                      grey,
                    ),

                    const SizedBox(
                      width:
                      4,
                    ),

                    Text(
                      tourist.location,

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

                const SizedBox(
                  height:
                  10,
                ),

                Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal:
                    35,
                  ),

                  child: Text(
                    tourist.preference,

                    textAlign:
                    TextAlign.center,

                    style:
                    const TextStyle(
                      color:
                      Color(
                        0xFF687590,
                      ),

                      fontSize:
                      11,

                      height:
                      1.45,
                    ),
                  ),
                ),

                const SizedBox(
                  height:
                  28,
                ),

                Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal:
                    24,
                  ),

                  child:
                  _relationshipButton(
                    tourist,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _relationshipButton(
      FriendUser tourist,
      ) {
    if (loadingAction) {
      return const Center(
        child:
        CircularProgressIndicator(
          color:
          primaryBlue,
        ),
      );
    }

    if (isFriend) {
      return OutlinedButton.icon(
        onPressed:
        null,

        icon:
        const Icon(
          Icons
              .people_alt_rounded,
        ),

        label:
        const Text(
          'Friends',
        ),

        style:
        OutlinedButton.styleFrom(
          minimumSize:
          const Size(
            double.infinity,
            52,
          ),
        ),
      );
    }

    if (requestStatus ==
        'sent') {
      return OutlinedButton.icon(
        onPressed:
        null,

        icon:
        const Icon(
          Icons
              .schedule_rounded,
        ),

        label:
        const Text(
          'Request Sent',
        ),

        style:
        OutlinedButton.styleFrom(
          minimumSize:
          const Size(
            double.infinity,
            52,
          ),
        ),
      );
    }

    if (requestStatus ==
        'received') {
      return OutlinedButton.icon(
        onPressed:
        null,

        icon:
        const Icon(
          Icons
              .mark_email_unread_outlined,
        ),

        label:
        const Text(
          'Request Received',
        ),

        style:
        OutlinedButton.styleFrom(
          minimumSize:
          const Size(
            double.infinity,
            52,
          ),
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed:
          () async {
        setState(() {
          loadingAction =
          true;
        });

        try {
          await controller
              .sendFriendRequest(
            tourist.userId,
          );

          await _loadRelationship();
        } catch (e) {
          if (!mounted) return;

          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(
              content:
              Text(
                e
                    .toString()
                    .replaceFirst(
                  'Exception: ',
                  '',
                ),
              ),
            ),
          );
        } finally {
          if (!mounted) return;

          setState(() {
            loadingAction =
            false;
          });
        }
      },

      icon:
      const Icon(
        Icons
            .person_add_alt_1_rounded,
      ),

      label:
      const Text(
        'Add Friend',
      ),

      style:
      ElevatedButton.styleFrom(
        minimumSize:
        const Size(
          double.infinity,
          52,
        ),

        backgroundColor:
        primaryBlue,

        foregroundColor:
        Colors.white,

        elevation:
        0,

        shape:
        RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(
            15,
          ),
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
        0,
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
              'Tourist Profile',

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