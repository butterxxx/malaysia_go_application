


import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/main_home_controller.dart';
import '../models/main_home_model.dart';
import '../utils/main_home_colors.dart';
import '../user_profile_page.dart';
import '../explore_map_page.dart';
import '../place_detail_page.dart';
import '../services/place_explore_service.dart';
import '../upcoming_trips_page.dart';
import '../ongoing_trips_page_complete.dart';
import '../ai_travel_plan.dart';

class MainHomepageContent extends StatefulWidget {
  final MainHomeController controller;
  final ValueChanged<String> onComingSoon;
  final ValueChanged<HomeFeatureItem> onFeatureTap;

  const MainHomepageContent({
    super.key,
    required this.controller,
    required this.onComingSoon,
    required this.onFeatureTap,
  });

  @override
  State<MainHomepageContent> createState() =>
      _MainHomepageContentState();
}

class _MainHomepageContentState
    extends State<MainHomepageContent> {
  String _profileName = 'Explorer';
  String? _avatarUrl;
  bool _profileLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHomepageProfile();
  }

  // =========================================================
  // PROFILE
  // =========================================================

  Future<void> _loadHomepageProfile() async {
    try {
      final User? user =
          Supabase.instance.client.auth.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _profileName = 'Explorer';
          _avatarUrl = null;
          _profileLoading = false;
        });

        return;
      }

      final Map<String, dynamic>? profile =
      await Supabase.instance.client
          .from('profiles')
          .select(
        'full_name, avatar_url',
      )
          .eq(
        'id',
        user.id,
      )
          .maybeSingle();

      if (!mounted) return;

      final String fullName =
          profile?['full_name']
              ?.toString()
              .trim() ??
              '';

      final String avatar =
          profile?['avatar_url']
              ?.toString()
              .trim() ??
              '';

      setState(() {
        _profileName =
        fullName.isNotEmpty
            ? _firstName(fullName)
            : _fallbackNameFromUser(user);

        _avatarUrl =
        avatar.isNotEmpty
            ? avatar
            : null;

        _profileLoading = false;
      });
    } on PostgrestException catch (e) {
      debugPrint(
        'Homepage profile database error: ${e.message}',
      );

      _loadAuthFallback();
    } catch (e) {
      debugPrint(
        'Homepage profile error: $e',
      );

      _loadAuthFallback();
    }
  }

  void _loadAuthFallback() {
    final User? user =
        Supabase.instance.client.auth.currentUser;

    if (!mounted) return;

    setState(() {
      _profileName =
      user != null
          ? _fallbackNameFromUser(user)
          : 'Explorer';

      _avatarUrl = null;
      _profileLoading = false;
    });
  }

  String _fallbackNameFromUser(
      User user,
      ) {
    final Map<String, dynamic> metadata =
        user.userMetadata ??
            const <String, dynamic>{};

    final List<dynamic> candidates = [
      metadata['full_name'],
      metadata['name'],
      metadata['display_name'],
      metadata['username'],
    ];

    for (final dynamic value in candidates) {
      final String text =
          value?.toString().trim() ?? '';

      if (text.isNotEmpty) {
        return _firstName(text);
      }
    }

    final String email =
        user.email?.trim() ?? '';

    if (email.isNotEmpty &&
        email.contains('@')) {
      final String emailName =
      email.split('@').first.trim();

      if (emailName.isNotEmpty) {
        return _prettyName(
          emailName,
        );
      }
    }

    return 'Explorer';
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return AnimatedBuilder(
      animation:
      widget.controller,
      builder: (
          context,
          _,
          ) {
        return SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
            18,
            14,
            18,
            112,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _header(context),

              const SizedBox(
                height: 18,
              ),

              _searchBar(context),

              const SizedBox(
                height: 16,
              ),

              _tripCard(context),

              const SizedBox(
                height: 22,
              ),

              _mapSection(context),

              const SizedBox(
                height: 10,
              ),

              _featureButtons(),

              const SizedBox(
                height: 12,
              ),

              _nearbySection(
                context,
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _header(
      BuildContext context,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.center,
      children: [
        InkWell(
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                const UserProfilePage(),
              ),
            );

            if (mounted) {
              await _loadHomepageProfile();
            }
          },
          customBorder:
          const CircleBorder(),
          child: Container(
            width: 58,
            height: 58,
            padding:
            const EdgeInsets.all(
              2,
            ),
            decoration:
            BoxDecoration(
              shape:
              BoxShape.circle,
              color:
              const Color(
                0xFFE7F5FF,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFB9E3FF,
                ),
                width: 1.5,
              ),
            ),
            clipBehavior:
            Clip.antiAlias,
            child: ClipOval(
              child:
              _buildProfileImage(),
            ),
          ),
        ),

        const SizedBox(
          width: 13,
        ),

        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                '${_greetingText()},',
                style:
                const TextStyle(
                  color:
                  Color(
                    0xFF1E326B,
                  ),
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w500,
                ),
              ),

              const SizedBox(
                height: 1,
              ),

              Text(
                '${_displayName()}! ${_greetingEmoji()}',
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style:
                const TextStyle(
                  color:
                  MainHomeColors
                      .navy,
                  fontSize: 23,
                  fontWeight:
                  FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),

        _notificationButton(),
      ],
    );
  }

  // =========================================================
  // PROFILE IMAGE
  // =========================================================

  Widget _buildProfileImage() {
    if (_profileLoading) {
      return Container(
        color:
        const Color(
          0xFFEAF5FF,
        ),
        alignment:
        Alignment.center,
        child:
        const SizedBox(
          width: 20,
          height: 20,
          child:
          CircularProgressIndicator(
            strokeWidth: 2,
            color:
            MainHomeColors
                .deepBlue,
          ),
        ),
      );
    }

    if (_avatarUrl != null &&
        _avatarUrl!
            .trim()
            .isNotEmpty) {
      return Image.network(
        _avatarUrl!,
        width:
        double.infinity,
        height:
        double.infinity,
        fit:
        BoxFit.cover,
        alignment:
        Alignment.topCenter,
        errorBuilder: (
            context,
            error,
            stackTrace,
            ) {
          return _profileFallback();
        },
      );
    }

    return _profileFallback();
  }

  Widget _profileFallback() {
    final String name =
    _profileName.trim();

    final String initial =
    name.isNotEmpty &&
        name.toLowerCase() !=
            'explorer'
        ? name[0].toUpperCase()
        : '';

    return Container(
      color:
      const Color(
        0xFFF3F8FF,
      ),
      alignment:
      Alignment.center,
      child:
      initial.isNotEmpty
          ? Text(
        initial,
        style:
        const TextStyle(
          color:
          MainHomeColors
              .deepBlue,
          fontSize: 22,
          fontWeight:
          FontWeight
              .w800,
        ),
      )
          : const Icon(
        Icons.person_rounded,
        color:
        MainHomeColors
            .deepBlue,
        size: 28,
      ),
    );
  }

  // =========================================================
  // NAME / GREETING
  // =========================================================

  String _displayName() {
    return _profileName;
  }

  String _greetingText() {
    final int hour =
        DateTime.now().hour;

    if (hour >= 5 &&
        hour < 12) {
      return 'Good Morning';
    }

    if (hour >= 12 &&
        hour < 18) {
      return 'Good Afternoon';
    }

    if (hour >= 18 &&
        hour < 22) {
      return 'Good Evening';
    }

    return 'Hello';
  }

  String _greetingEmoji() {
    final int hour =
        DateTime.now().hour;

    if (hour >= 5 &&
        hour < 12) {
      return '☀️';
    }

    if (hour >= 12 &&
        hour < 18) {
      return '🌤️';
    }

    if (hour >= 18 &&
        hour < 22) {
      return '🌙';
    }

    return '✨';
  }

  String _firstName(
      String value,
      ) {
    final String cleaned =
    value.trim();

    if (cleaned.isEmpty) {
      return 'Explorer';
    }

    final String first =
        cleaned
            .split(
          RegExp(
            r'\s+',
          ),
        )
            .first;

    return _prettyName(
      first,
    );
  }

  String _prettyName(
      String value,
      ) {
    final String cleaned =
    value
        .replaceAll(
      RegExp(
        r'[._-]+',
      ),
      ' ',
    )
        .trim();

    if (cleaned.isEmpty) {
      return 'Explorer';
    }

    return cleaned
        .split(
      RegExp(
        r'\s+',
      ),
    )
        .where(
          (part) =>
      part.isNotEmpty,
    )
        .map(
          (part) =>
      part[0]
          .toUpperCase() +
          part.substring(1),
    )
        .join(' ');
  }

  // =========================================================
  // NOTIFICATION
  // =========================================================

  Widget _notificationButton() {
    return Stack(
      clipBehavior:
      Clip.none,
      children: [
        IconButton(
          onPressed: () {
            widget.onComingSoon(
              'Notifications',
            );
          },
          icon:
          const Icon(
            Icons
                .notifications_none_rounded,
            color:
            MainHomeColors
                .navy,
            size: 31,
          ),
        ),

        Positioned(
          right: 1,
          top: 0,
          child:
          Container(
            width: 19,
            height: 19,
            alignment:
            Alignment.center,
            decoration:
            const BoxDecoration(
              color:
              Color(
                0xFFFF4048,
              ),
              shape:
              BoxShape.circle,
            ),
            child:
            const Text(
              '2',
              style:
              TextStyle(
                color:
                Colors.white,
                fontSize: 10,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // SEARCH
  // =========================================================

  Widget _searchBar(
      BuildContext context,
      ) {
    return Container(
      height: 52,
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          26,
        ),
        border:
        Border.all(
          color:
          MainHomeColors
              .searchBorder,
        ),
        boxShadow:
        const [
          BoxShadow(
            color:
            Color(
              0x10000000,
            ),
            blurRadius: 12,
            offset:
            Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child:
      TextField(
        textInputAction:
        TextInputAction.search,
        textAlignVertical:
        TextAlignVertical.center,
        onSubmitted:
            (value) {
          final String search =
          value.trim();

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  ExploreMapPage(
                    initialSearch:
                    search,
                  ),
            ),
          );
        },
        decoration:
        const InputDecoration(
          border:
          InputBorder.none,
          prefixIcon:
          Padding(
            padding:
            EdgeInsets.only(
              left: 10,
              right: 6,
            ),
            child:
            Icon(
              Icons
                  .search_rounded,
              color:
              Color(
                0xFF243A70,
              ),
              size: 25,
            ),
          ),
          prefixIconConstraints:
          BoxConstraints(
            minWidth: 46,
          ),
          hintText:
          'Search attractions, food, places...',
          hintStyle:
          TextStyle(
            color:
            MainHomeColors
                .searchHint,
            fontSize: 13,
          ),
          contentPadding:
          EdgeInsets.symmetric(
            vertical: 15,
            horizontal: 4,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TRIP CARD
  // =========================================================

  Widget _tripCard(
      BuildContext context,
      ) {
    if (widget
        .controller
        .featuredTripLoading) {
      return _featuredTripLoadingCard();
    }

    final HomeTripCardData? trip =
        widget.controller.featuredTrip;

    // No upcoming / ongoing trip at all:
    // show the normal homepage banner instead of an empty trip card.
    if (trip == null) {
      return InkWell(
        onTap: () async {
          await _openAiTravelPlan();
        },
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        child: Container(
          width: double.infinity,
          height: 118,
          decoration:
          BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(
              22,
            ),
            border: Border.all(
              color:
              MainHomeColors
                  .lightBorder,
            ),
            boxShadow:
            const [
              BoxShadow(
                color:
                Color(
                  0x10000000,
                ),
                blurRadius: 12,
                offset:
                Offset(
                  0,
                  5,
                ),
              ),
            ],
          ),
          clipBehavior:
          Clip.antiAlias,
          child: Image.asset(
            'assets/images/visit_malaysia.png',
            width:
            double.infinity,
            height: 118,
            fit: BoxFit.cover,
            alignment:
            Alignment.center,
          ),
        ),
      );
    }

    return InkWell(
      onTap: () async {
        if (trip.isOngoing) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const OngoingTripsPage(),
            ),
          );
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const UpcomingTripsPage(),
            ),
          );
        }

        if (!mounted) {
          return;
        }

        await widget.controller
            .loadFeaturedTrip();
      },
      borderRadius:
      BorderRadius.circular(
        22,
      ),
      child: Container(
        constraints:
        const BoxConstraints(
          minHeight: 118,
        ),
        padding:
        const EdgeInsets.all(
          12,
        ),
        decoration:
        BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            22,
          ),
          border: Border.all(
            color:
            MainHomeColors
                .lightBorder,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x10000000,
              ),
              blurRadius: 12,
              offset:
              Offset(
                0,
                5,
              ),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              child: _tripCover(
                trip,
              ),
            ),

            const SizedBox(
              width: 12,
            ),

            Expanded(
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.eyebrowText,
                    style: TextStyle(
                      color:
                      trip.isOngoing
                          ? const Color(
                        0xFF19A463,
                      )
                          : MainHomeColors
                          .primaryBlue,
                      fontSize: 8.5,
                      fontWeight:
                      FontWeight.w800,
                      letterSpacing: .2,
                    ),
                  ),

                  const SizedBox(
                    height: 4,
                  ),

                  Text(
                    trip.tripName,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color:
                      MainHomeColors
                          .navy,
                      fontSize: 14,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  Text(
                    trip.subtitleText,
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color:
                      MainHomeColors
                          .textGrey,
                      fontSize: 10,
                      height: 1.25,
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),

                  const SizedBox(
                    height: 6,
                  ),

                  if (trip.isOngoing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${trip.visitedPlaces} / ${trip.totalPlaces} places visited',
                            maxLines: 1,
                            overflow:
                            TextOverflow.ellipsis,
                            style:
                            const TextStyle(
                              color:
                              MainHomeColors
                                  .textGrey,
                              fontSize: 8.5,
                              fontWeight:
                              FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(
                          width: 6,
                        ),
                        Text(
                          '${trip.progressPercent}%',
                          style:
                          const TextStyle(
                            color:
                            Color(
                              0xFF19A463,
                            ),
                            fontSize: 9,
                            fontWeight:
                            FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                  ],

                  ClipRRect(
                    borderRadius:
                    BorderRadius.circular(
                      10,
                    ),
                    child:
                    LinearProgressIndicator(
                      value:
                      trip.progressValue,
                      minHeight: 6,
                      backgroundColor:
                      const Color(
                        0xFFE3E8EF,
                      ),
                      valueColor:
                      AlwaysStoppedAnimation<
                          Color>(
                        trip.isOngoing
                            ? const Color(
                          0xFF19A463,
                        )
                            : MainHomeColors
                            .primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            const Icon(
              Icons.chevron_right_rounded,
              size: 25,
              color:
              MainHomeColors.navy,
            ),
          ],
        ),
      ),
    );
  }

  Widget _featuredTripLoadingCard() {
    return Container(
      width: double.infinity,
      constraints:
      const BoxConstraints(
        minHeight: 126,
      ),
      padding:
      const EdgeInsets.all(
        12,
      ),
      decoration: BoxDecoration(
        gradient:
        const LinearGradient(
          begin:
          Alignment.topLeft,
          end:
          Alignment.bottomRight,
          colors: [
            Color(
              0xFFF7FBFF,
            ),
            Color(
              0xFFF4F2FF,
            ),
          ],
        ),
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          MainHomeColors
              .lightBorder,
        ),
        boxShadow:
        const [
          BoxShadow(
            color:
            Color(
              0x10000000,
            ),
            blurRadius: 12,
            offset:
            Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 82,
            height: 88,
            padding:
            const EdgeInsets.all(
              10,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white
                  .withOpacity(
                .92,
              ),
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              border: Border.all(
                color:
                const Color(
                  0xFFE7ECF5,
                ),
              ),
            ),
            child: const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color:
                  MainHomeColors
                      .primaryBlue,
                ),
              ),
            ),
          ),
          const SizedBox(
            width: 13,
          ),
          Expanded(
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFEAF4FF,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          10,
                        ),
                      ),
                      alignment:
                      Alignment.center,
                      child:
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child:
                        CircularProgressIndicator(
                          strokeWidth:
                          2.2,
                          color:
                          MainHomeColors
                              .primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 9,
                    ),
                    const Expanded(
                      child: Text(
                        'Refreshing your trip...',
                        maxLines: 1,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        TextStyle(
                          color:
                          MainHomeColors
                              .navy,
                          fontSize: 13,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 7,
                ),
                const Text(
                  'Updating check-ins, progress and trip details',
                  maxLines: 2,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  TextStyle(
                    color:
                    MainHomeColors
                        .textGrey,
                    fontSize: 9.5,
                    height: 1.3,
                    fontWeight:
                    FontWeight
                        .w500,
                  ),
                ),
                const SizedBox(
                  height: 10,
                ),
                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                  child:
                  const LinearProgressIndicator(
                    minHeight: 7,
                    backgroundColor:
                    Color(
                      0xFFE4E9F1,
                    ),
                    valueColor:
                    AlwaysStoppedAnimation<
                        Color>(
                      MainHomeColors
                          .primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 7,
                ),
                const Row(
                  children: [
                    Icon(
                      Icons
                          .auto_awesome_rounded,
                      color:
                      Color(
                        0xFF7657F6,
                      ),
                      size: 13,
                    ),
                    SizedBox(
                      width: 5,
                    ),
                    Expanded(
                      child: Text(
                        'Almost ready',
                        style:
                        TextStyle(
                          color:
                          Color(
                            0xFF7657F6,
                          ),
                          fontSize: 9,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TRIP COVER
  // =========================================================

  Widget _tripCover(
      HomeTripCardData trip,
      ) {
    String image = '';

    final List<dynamic> candidates = [
      trip.raw['trip_cover_image'],
      trip.raw['cover_image'],
      trip.raw['image_url'],
      trip.raw['image_path'],
    ];

    for (final dynamic value
    in candidates) {
      final String candidate =
          value?.toString().trim() ?? '';

      if (candidate.isNotEmpty &&
          candidate.toLowerCase() !=
              'null') {
        image = candidate;
        break;
      }
    }

    if (image.isEmpty) {
      return _tripCoverBannerFallback();
    }

    if (image.startsWith(
      'http://',
    ) ||
        image.startsWith(
          'https://',
        )) {
      return Image.network(
        image,
        width: 82,
        height: 88,
        fit: BoxFit.cover,
        errorBuilder:
            (_, __, ___) {
          return _tripCoverBannerFallback();
        },
      );
    }

    if (image.startsWith(
      'assets/',
    )) {
      return Image.asset(
        image,
        width: 82,
        height: 88,
        fit: BoxFit.cover,
        errorBuilder:
            (_, __, ___) {
          return _tripCoverBannerFallback();
        },
      );
    }

    // Controller should already resolve Storage image_path to
    // a public URL. This extra branch supports older cached rows.
    return Image.asset(
      'assets/images/$image',
      width: 82,
      height: 88,
      fit: BoxFit.cover,
      errorBuilder:
          (_, __, ___) {
        return _tripCoverBannerFallback();
      },
    );
  }

  Widget _tripCoverBannerFallback() {
    return Image.asset(
      'assets/images/visit_malaysia.png',
      width: 82,
      height: 88,
      fit: BoxFit.cover,
      alignment:
      Alignment.center,
      errorBuilder:
          (_, __, ___) {
        return Container(
          width: 82,
          height: 88,
          decoration:
          const BoxDecoration(
            gradient:
            LinearGradient(
              colors: [
                Color(
                  0xFFDDF3FF,
                ),
                Color(
                  0xFFF4EEFF,
                ),
              ],
            ),
          ),
          child: const Icon(
            Icons.photo_rounded,
            color:
            MainHomeColors
                .deepBlue,
            size: 30,
          ),
        );
      },
    );
  }

  // =========================================================
  // MAP
  // =========================================================

  Widget _mapSection(
      BuildContext context,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text(
              '🌴',
              style:
              TextStyle(
                fontSize: 25,
              ),
            ),

            SizedBox(
              width: 6,
            ),

            Text(
              'Exploration Map',
              style:
              TextStyle(
                color:
                MainHomeColors
                    .navy,
                fontSize: 16,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 12,
        ),

        SizedBox(
          height: 228,
          child:
          ClipRRect(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
            child:
            Stack(
              children: [
                Positioned.fill(
                  child:
                  FlutterMap(
                    mapController:
                    widget
                        .controller
                        .mapController,

                    options: MapOptions(
                      initialCenter: const LatLng(
                        5.4141,
                        100.3288,
                      ),
                      initialZoom: 15.2,
                      minZoom: 11,
                      maxZoom: 19,
                    ),

                    children: [
                      TileLayer(
                        urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName:
                        'com.malaysiago.malaysia_go_application',
                      ),

                      MarkerLayer(
                        markers: [
                          if (widget
                              .controller
                              .currentPosition !=
                              null)
                            Marker(
                              point:
                              widget
                                  .controller
                                  .currentMapCenter,
                              width:
                              46,
                              height:
                              46,
                              alignment:
                              Alignment.center,
                              child:
                              Container(
                                decoration:
                                BoxDecoration(
                                  color:
                                  Colors.white,
                                  shape:
                                  BoxShape.circle,
                                  border:
                                  Border.all(
                                    color:
                                    MainHomeColors
                                        .primaryBlue,
                                    width: 3,
                                  ),
                                ),
                                child:
                                const Icon(
                                  Icons
                                      .my_location_rounded,
                                  color:
                                  MainHomeColors
                                      .primaryBlue,
                                  size: 22,
                                ),
                              ),
                            ),

                          ...widget
                              .controller
                              .mapPlaces
                              .where(
                                (place) =>
                            place.latitude !=
                                null &&
                                place.longitude !=
                                    null,
                          )
                              .take(
                            18,
                          )
                              .map(
                                (place) =>
                                _placeMarker(
                                  context:
                                  context,
                                  place:
                                  place,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Positioned(
                  left: 10,
                  top: 9,
                  child:
                  Row(
                    children: [
                      _mapChip(
                        title:
                        'Attractions',
                        icon:
                        Icons
                            .account_balance_rounded,
                      ),

                      const SizedBox(
                        width: 7,
                      ),

                      _mapChip(
                        title:
                        'Food',
                        icon:
                        Icons
                            .restaurant_rounded,
                      ),

                      const SizedBox(
                        width: 7,
                      ),

                      _mapChip(
                        title:
                        'Transport',
                        icon:
                        Icons
                            .directions_bus_rounded,
                      ),
                    ],
                  ),
                ),

                Positioned(
                  left: 9,
                  bottom: 38,
                  child:
                  _zoomControls(),
                ),

                Positioned(
                  right: 9,
                  bottom: 34,
                  child:
                  Material(
                    color:
                    Colors.white,
                    elevation: 3,
                    shape:
                    const CircleBorder(),
                    child:
                    IconButton(
                      onPressed:
                      widget
                          .controller
                          .resetMap,
                      icon:
                      const Icon(
                        Icons
                            .my_location_rounded,
                        color:
                        MainHomeColors
                            .navy,
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child:
                  Center(
                    child:
                    ElevatedButton(
                      onPressed:
                          () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) =>
                            const ExploreMapPage(),
                          ),
                        );
                      },
                      style:
                      ElevatedButton.styleFrom(
                        elevation:
                        3,
                        backgroundColor:
                        Colors.white,
                        foregroundColor:
                        MainHomeColors
                            .navy,
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal:
                          16,
                          vertical:
                          8,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            24,
                          ),
                        ),
                      ),
                      child:
                      const Row(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Text(
                            'View Full Map',
                            style:
                            TextStyle(
                              fontSize:
                              12,
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),

                          SizedBox(
                            width:
                            8,
                          ),

                          Icon(
                            Icons
                                .chevron_right_rounded,
                            size:
                            20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // MAP MARKER
  // =========================================================

  Marker _placeMarker({
    required BuildContext context,
    required NearbyPlace place,
  }) {
    Color color =
        MainHomeColors
            .primaryBlue;

    IconData icon =
        Icons
            .account_balance_rounded;

    final String category =
    place.category
        .toLowerCase();

    if (category.contains(
      'food',
    )) {
      color =
      const Color(
        0xFFFF8A00,
      );

      icon =
          Icons
              .restaurant_rounded;
    } else if (category.contains(
      'transport',
    )) {
      color =
      const Color(
        0xFF4CB848,
      );

      icon =
          Icons
              .directions_bus_rounded;
    }

    return Marker(
      point:
      LatLng(
        place.latitude!,
        place.longitude!,
      ),
      width: 118,
      height: 72,
      alignment:
      Alignment.topCenter,
      child:
      GestureDetector(
        onTap:
            () {
          final ExplorePlace
          explorePlace =
          ExplorePlace(
            raw:
            place.raw,
            distanceKm:
            _distanceTextToKm(
              place.distance,
            ),
          );

          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) =>
                  PlaceDetailPage(
                    place:
                    explorePlace,
                    currentLatitude:
                    widget
                        .controller
                        .currentPosition
                        ?.latitude,
                    currentLongitude:
                    widget
                        .controller
                        .currentPosition
                        ?.longitude,
                  ),
            ),
          );
        },
        child:
        Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Container(
              width: 39,
              height: 39,
              decoration:
              BoxDecoration(
                color:
                color,
                shape:
                BoxShape.circle,
                border:
                Border.all(
                  color:
                  Colors.white,
                  width:
                  3,
                ),
                boxShadow:
                const [
                  BoxShadow(
                    color:
                    Color(
                      0x33000000,
                    ),
                    blurRadius:
                    6,
                    offset:
                    Offset(
                      0,
                      3,
                    ),
                  ),
                ],
              ),
              child:
              Icon(
                icon,
                color:
                Colors.white,
                size:
                21,
              ),
            ),

            const SizedBox(
              height:
              2,
            ),

            Container(
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                6,
                vertical:
                2,
              ),
              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xEFFFFFFF,
                ),
                borderRadius:
                BorderRadius.circular(
                  8,
                ),
              ),
              child:
              Text(
                place.name,
                maxLines:
                1,
                overflow:
                TextOverflow.ellipsis,
                style:
                const TextStyle(
                  color:
                  MainHomeColors
                      .navy,
                  fontSize:
                  9,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // MAP CHIP
  // =========================================================

  Widget _mapChip({
    required String title,
    required IconData icon,
  }) {
    final bool selected =
        widget.controller
            .mapCategory ==
            title;

    Color iconColor;

    if (title == 'Food') {
      iconColor =
          MainHomeColors
              .yellow;
    } else if (title ==
        'Transport') {
      iconColor =
      const Color(
        0xFF4CB848,
      );
    } else {
      iconColor =
      selected
          ? Colors.white
          : MainHomeColors
          .primaryBlue;
    }

    return Material(
      color:
      selected
          ? MainHomeColors
          .primaryBlue
          : Colors.white,
      elevation:
      3,
      borderRadius:
      BorderRadius.circular(
        22,
      ),
      child:
      InkWell(
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        onTap:
            () {
          widget
              .controller
              .setMapCategory(
            title,
          );
        },
        child:
        Padding(
          padding:
          const EdgeInsets.symmetric(
            horizontal:
            9,
            vertical:
            7,
          ),
          child:
          Row(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Icon(
                icon,
                size:
                15,
                color:
                iconColor,
              ),

              const SizedBox(
                width:
                7,
              ),

              Text(
                title,
                style:
                TextStyle(
                  color:
                  selected
                      ? Colors.white
                      : MainHomeColors
                      .navy,
                  fontSize:
                  11,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // ZOOM
  // =========================================================

  Widget _zoomControls() {
    return Material(
      color:
      Colors.white,
      elevation:
      3,
      borderRadius:
      BorderRadius.circular(
        15,
      ),
      child:
      SizedBox(
        width:
        36,
        height:
        70,
        child:
        Column(
          children: [
            Expanded(
              child:
              InkWell(
                borderRadius:
                const BorderRadius.vertical(
                  top:
                  Radius.circular(
                    15,
                  ),
                ),
                onTap:
                widget
                    .controller
                    .zoomIn,
                child:
                const Center(
                  child:
                  Icon(
                    Icons
                        .add_rounded,
                    color:
                    MainHomeColors
                        .navy,
                  ),
                ),
              ),
            ),

            const Divider(
              height:
              1,
            ),

            Expanded(
              child:
              InkWell(
                borderRadius:
                const BorderRadius.vertical(
                  bottom:
                  Radius.circular(
                    15,
                  ),
                ),
                onTap:
                widget
                    .controller
                    .zoomOut,
                child:
                const Center(
                  child:
                  Icon(
                    Icons
                        .remove_rounded,
                    color:
                    MainHomeColors
                        .navy,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // AI TRAVEL PLAN NAVIGATION
  // =========================================================

  Future<void> _openAiTravelPlan() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
        const AITravelPlanHomePage(),
      ),
    );

    if (!mounted) {
      return;
    }

    await widget.controller.loadFeaturedTrip();
  }

  // =========================================================
  // FEATURES
  // =========================================================

  Widget _featureButtons() {
    return SizedBox(
      height:
      108,
      child:
      Row(
        mainAxisAlignment:
        MainAxisAlignment
            .spaceBetween,
        children:
        widget
            .controller
            .features
            .map(
              (item) {
            return Expanded(
              child:
              _featureButton(
                item,
              ),
            );
          },
        ).toList(),
      ),
    );
  }

  Widget _featureButton(
      HomeFeatureItem item,
      ) {
    return InkWell(
      onTap:
          () async {
        if (item.type ==
            HomeFeatureType.aiTravelPlan) {
          await _openAiTravelPlan();
          return;
        }

        widget.onFeatureTap(
          item,
        );
      },
      borderRadius:
      BorderRadius.circular(
        35,
      ),
      child:
      Column(
        children: [
          Container(
            width:
            63,
            height:
            63,
            decoration:
            BoxDecoration(
              shape:
              BoxShape.circle,
              border:
              Border.all(
                color:
                const Color(
                  0xFFE5EAF2,
                ),
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x0D000000,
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
            clipBehavior:
            Clip.antiAlias,
            child:
            Image.asset(
              item.image,
              fit:
              BoxFit.cover,
              errorBuilder:
                  (
                  _,
                  __,
                  ___,
                  ) {
                return Container(
                  color:
                  const Color(
                    0xFFF4F7FB,
                  ),
                  child:
                  const Icon(
                    Icons
                        .apps_rounded,
                    color:
                    MainHomeColors
                        .deepBlue,
                  ),
                );
              },
            ),
          ),

          const SizedBox(
            height:
            7,
          ),

          Text(
            item.title,
            textAlign:
            TextAlign.center,
            maxLines:
            2,
            style:
            const TextStyle(
              color:
              MainHomeColors
                  .navy,
              fontSize:
              9.4,
              height:
              1.15,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NEARBY
  // =========================================================

  Widget _nearbySection(
      BuildContext context,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child:
              Text(
                'Nearby For You',
                style:
                TextStyle(
                  color:
                  MainHomeColors
                      .navy,
                  fontSize:
                  17,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),

            TextButton(
              onPressed:
                  () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) =>
                    const ExploreMapPage(),
                  ),
                );
              },
              child:
              const Row(
                children: [
                  Text(
                    'See All',
                    style:
                    TextStyle(
                      color:
                      MainHomeColors
                          .primaryBlue,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),

                  SizedBox(
                    width:
                    2,
                  ),

                  Icon(
                    Icons
                        .chevron_right_rounded,
                    color:
                    MainHomeColors
                        .primaryBlue,
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(
          height:
          8,
        ),

        if (widget
            .controller
            .nearbyLoading)
          const SizedBox(
            height:
            192,
            child:
            Center(
              child:
              CircularProgressIndicator(),
            ),
          )
        else if (widget
            .controller
            .nearbyError !=
            null)
          SizedBox(
            height:
            192,
            child:
            Center(
              child:
              TextButton.icon(
                onPressed:
                widget
                    .controller
                    .loadNearbyPlaces,
                icon:
                const Icon(
                  Icons
                      .refresh_rounded,
                ),
                label:
                const Text(
                  'Retry Nearby Places',
                ),
              ),
            ),
          )
        else if (widget
              .controller
              .nearbyPlaces
              .isEmpty)
            SizedBox(
              height:
              192,
              child:
              Center(
                child:
                TextButton.icon(
                  onPressed:
                  widget
                      .controller
                      .loadNearbyPlaces,
                  icon:
                  const Icon(
                    Icons
                        .location_searching_rounded,
                  ),
                  label:
                  const Text(
                    'Refresh Nearby Places',
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height:
              192,
              child:
              ListView.separated(
                scrollDirection:
                Axis.horizontal,
                itemCount:
                widget
                    .controller
                    .nearbyPlaces
                    .length,
                separatorBuilder:
                    (
                    _,
                    __,
                    ) {
                  return const SizedBox(
                    width:
                    12,
                  );
                },
                itemBuilder:
                    (
                    _,
                    index,
                    ) {
                  return _nearbyCard(
                    context,
                    widget
                        .controller
                        .nearbyPlaces[index],
                  );
                },
              ),
            ),
      ],
    );
  }

  // =========================================================
  // NEARBY CARD
  // =========================================================

  Widget _nearbyCard(
      BuildContext context,
      NearbyPlace place,
      ) {
    return InkWell(
      onTap:
          () {
        final ExplorePlace
        explorePlace =
        ExplorePlace(
          raw:
          place.raw,
          distanceKm:
          _distanceTextToKm(
            place.distance,
          ),
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) =>
                PlaceDetailPage(
                  place:
                  explorePlace,
                  currentLatitude:
                  widget
                      .controller
                      .currentPosition
                      ?.latitude,
                  currentLongitude:
                  widget
                      .controller
                      .currentPosition
                      ?.longitude,
                ),
          ),
        );
      },
      borderRadius:
      BorderRadius.circular(
        18,
      ),
      child:
      Container(
        width:
        162,
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          border:
          Border.all(
            color:
            MainHomeColors
                .lightBorder,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x0D000000,
              ),
              blurRadius:
              9,
              offset:
              Offset(
                0,
                3,
              ),
            ),
          ],
        ),
        child:
        Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                  const BorderRadius.vertical(
                    top:
                    Radius.circular(
                      17,
                    ),
                  ),
                  child:
                  _nearbyPlaceImage(
                    place,
                  ),
                ),

                Positioned(
                  right:
                  7,
                  top:
                  7,
                  child:
                  Material(
                    color:
                    Colors.transparent,
                    child:
                    InkWell(
                      customBorder:
                      const CircleBorder(),
                      onTap:
                          () {},
                      child:
                      Container(
                        width:
                        31,
                        height:
                        31,
                        alignment:
                        Alignment.center,
                        decoration:
                        const BoxDecoration(
                          color:
                          Color(
                            0x33000000,
                          ),
                          shape:
                          BoxShape.circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .favorite_border_rounded,
                          color:
                          Colors.white,
                          size:
                          21,
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left:
                  7,
                  bottom:
                  7,
                  child:
                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal:
                      9,
                      vertical:
                      5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      MainHomeColors
                          .primaryBlue,
                      borderRadius:
                      BorderRadius.circular(
                        13,
                      ),
                    ),
                    child:
                    Text(
                      '📍 ${place.distance}',
                      style:
                      const TextStyle(
                        color:
                        Colors.white,
                        fontSize:
                        9,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding:
              const EdgeInsets.fromLTRB(
                10,
                9,
                10,
                0,
              ),
              child:
              Row(
                children: [
                  Expanded(
                    child:
                    Text(
                      place.name,
                      maxLines:
                      1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        color:
                        MainHomeColors
                            .navy,
                        fontSize:
                        12,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),

                  Text(
                    place.rating
                        .toStringAsFixed(
                      1,
                    ),
                    style:
                    const TextStyle(
                      color:
                      MainHomeColors
                          .navy,
                      fontSize:
                      11,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),

                  const SizedBox(
                    width:
                    3,
                  ),

                  const Icon(
                    Icons
                        .star_rounded,
                    size:
                    16,
                    color:
                    MainHomeColors
                        .yellow,
                  ),
                ],
              ),
            ),

            Padding(
              padding:
              const EdgeInsets.fromLTRB(
                10,
                7,
                10,
                8,
              ),
              child:
              Text(
                place.category,
                maxLines:
                1,
                overflow:
                TextOverflow.ellipsis,
                style:
                const TextStyle(
                  color:
                  MainHomeColors
                      .inactiveText,
                  fontSize:
                  9.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NEARBY IMAGE
  // =========================================================

  Widget _nearbyPlaceImage(
      NearbyPlace place,
      ) {
    final String image =
    place.image.trim();

    if (image.isEmpty) {
      return _nearbyImageFallback();
    }

    if (image.startsWith(
      'http://',
    ) ||
        image.startsWith(
          'https://',
        )) {
      return Image.network(
        image,
        width:
        162,
        height:
        108,
        fit:
        BoxFit.cover,
        errorBuilder:
            (
            _,
            __,
            ___,
            ) {
          return _nearbyImageFallback();
        },
      );
    }

    String assetPath = image;

    if (!assetPath.startsWith(
      'assets/',
    )) {
      assetPath =
      'assets/images/$assetPath';
    }

    return Image.asset(
      assetPath,
      width:
      162,
      height:
      108,
      fit:
      BoxFit.cover,
      errorBuilder:
          (
          _,
          __,
          ___,
          ) {
        return _nearbyImageFallback();
      },
    );
  }

  Widget _nearbyImageFallback() {
    return Container(
      width:
      162,
      height:
      108,
      color:
      const Color(
        0xFFEAF2F8,
      ),
      child:
      const Icon(
        Icons
            .photo_rounded,
        color:
        MainHomeColors
            .deepBlue,
      ),
    );
  }

  // =========================================================
  // DISTANCE
  // =========================================================

  double? _distanceTextToKm(
      String distance,
      ) {
    final String text =
    distance
        .trim()
        .toLowerCase();

    if (text.endsWith(
      'km',
    )) {
      return double.tryParse(
        text
            .replaceAll(
          'km',
          '',
        )
            .trim(),
      );
    }

    if (text.endsWith(
      'm',
    )) {
      final double? metres =
      double.tryParse(
        text
            .replaceAll(
          'm',
          '',
        )
            .trim(),
      );

      if (metres != null) {
        return metres / 1000;
      }
    }

    return null;
  }
}


