import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';
import 'tourist_profile_page.dart';

class SearchFriendsPage
    extends StatefulWidget {
  const SearchFriendsPage({
    super.key,
  });

  @override
  State<SearchFriendsPage>
  createState() =>
      _SearchFriendsPageState();
}

class _SearchFriendsPageState
    extends State<SearchFriendsPage> {
  final FriendsController controller =
  FriendsController();

  final TextEditingController
  searchController =
  TextEditingController();

  Timer? _searchDebounce;

  static const Color navy =
  Color(0xFF102257);

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  List<FriendUser> results = [];

  bool searching = false;

  bool hasSearched = false;

  late Future<List<FriendUser>>
  recommendedFuture;

  @override
  void initState() {
    super.initState();

    recommendedFuture =
        controller
            .getRecommendedTourists(
          limit: 5,
        );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  // =========================================================
  // SEARCH
  // =========================================================

  Future<void> _search() async {
    final keyword =
    searchController.text.trim();

    if (keyword.isEmpty) {
      if (!mounted) return;

      setState(() {
        hasSearched = false;
        searching = false;
        results = [];
      });

      return;
    }

    setState(() {
      searching = true;
      hasSearched = true;
    });

    try {
      final data =
      await controller.searchTourists(
        keyword,
      );

      if (!mounted) return;

      // Ignore an old response if the user has already typed
      // another keyword while this request was running.
      if (searchController.text.trim() !=
          keyword) {
        return;
      }

      setState(() {
        results = data;
        searching = false;
      });
    } catch (_) {
      if (!mounted) return;

      if (searchController.text.trim() ==
          keyword) {
        setState(() {
          results = [];
          searching = false;
        });
      }
    }
  }

  void _onSearchChanged(
      String value,
      ) {
    _searchDebounce?.cancel();

    final keyword = value.trim();

    if (keyword.isEmpty) {
      setState(() {
        hasSearched = false;
        searching = false;
        results = [];
      });

      return;
    }

    // Immediately switch from recommendations to search mode.
    setState(() {
      hasSearched = true;
    });

    // Same idea as Community post search:
    // wait briefly while the user is typing, then search automatically.
    _searchDebounce = Timer(
      const Duration(
        milliseconds: 350,
      ),
      _search,
    );
  }

  Future<void> _refreshRecommended() async {
    final future =
    controller
        .getRecommendedTourists(
      limit: 5,
    );

    setState(() {
      recommendedFuture = future;
    });

    await future;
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

            Padding(
              padding:
              const EdgeInsets.all(
                16,
              ),

              child: TextField(
                controller:
                searchController,

                textInputAction:
                TextInputAction.search,

                onSubmitted:
                    (_) =>
                    _search(),

                onChanged:
                _onSearchChanged,

                decoration:
                InputDecoration(
                  hintText:
                  'Search tourist name...',

                  prefixIcon:
                  const Icon(
                    Icons
                        .search_rounded,

                    color:
                    primaryBlue,
                  ),

                  suffixIcon:
                  IconButton(
                    onPressed:
                    _search,

                    icon:
                    const Icon(
                      Icons
                          .arrow_forward_rounded,

                      color:
                      primaryBlue,
                    ),
                  ),

                  filled:
                  true,

                  fillColor:
                  const Color(
                    0xFFF8FAFD,
                  ),

                  border:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      18,
                    ),

                    borderSide:
                    BorderSide.none,
                  ),
                ),
              ),
            ),

            Expanded(
              child:
              searching
                  ? const Center(
                child:
                CircularProgressIndicator(
                  color:
                  primaryBlue,
                ),
              )
                  : hasSearched
                  ? results.isEmpty
                  ? _emptyState()
                  : _resultList()
                  : _recommendedSection(),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SEARCH RESULTS
  // =========================================================

  Widget _resultList() {
    return ListView.separated(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        5,
        16,
        30,
      ),

      itemCount:
      results.length,

      separatorBuilder:
          (_, __) =>
      const Divider(
        color:
        Color(
          0xFFE8ECF3,
        ),
      ),

      itemBuilder:
          (
          context,
          index,
          ) {
        final tourist =
        results[index];

        return ListTile(
          contentPadding:
          const EdgeInsets.symmetric(
            vertical:
            6,
          ),

          onTap:
              () {
            Navigator.push(
              context,

              MaterialPageRoute(
                builder: (_) =>
                    TouristProfilePage(
                      userId:
                      tourist.userId,
                    ),
              ),
            );
          },

          leading:
          _avatar(
            tourist,
            27,
          ),

          title:
          Text(
            tourist.fullName,

            style:
            const TextStyle(
              color:
              navy,

              fontWeight:
              FontWeight.w700,
            ),
          ),

          subtitle:
          Text(
            tourist.preference,

            maxLines:
            1,

            overflow:
            TextOverflow.ellipsis,

            style:
            const TextStyle(
              color:
              grey,

              fontSize:
              10,
            ),
          ),

          trailing:
          const Icon(
            Icons
                .chevron_right_rounded,

            color:
            navy,
          ),
        );
      },
    );
  }

  // =========================================================
  // RECOMMENDED FOR YOU
  // =========================================================

  Widget _recommendedSection() {
    return RefreshIndicator(
      color:
      primaryBlue,

      onRefresh:
      _refreshRecommended,

      child:
      FutureBuilder<
          List<FriendUser>>(
        future:
        recommendedFuture,

        builder:
            (
            context,
            snapshot,
            ) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return ListView(
              physics:
              const AlwaysScrollableScrollPhysics(),

              children:
              const [
                SizedBox(
                  height:
                  130,
                ),

                Center(
                  child:
                  CircularProgressIndicator(
                    color:
                    primaryBlue,
                  ),
                ),
              ],
            );
          }

          if (snapshot.hasError) {
            return ListView(
              physics:
              const AlwaysScrollableScrollPhysics(),

              padding:
              const EdgeInsets.all(
                30,
              ),

              children: [
                const SizedBox(
                  height:
                  90,
                ),

                const Icon(
                  Icons
                      .error_outline_rounded,

                  size:
                  56,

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
                  'Unable to load recommendations.',

                  textAlign:
                  TextAlign.center,

                  style:
                  TextStyle(
                    color:
                    grey,
                  ),
                ),

                const SizedBox(
                  height:
                  8,
                ),

                Text(
                  snapshot.error
                      .toString()
                      .replaceFirst(
                    'Exception: ',
                    '',
                  ),

                  textAlign:
                  TextAlign.center,

                  style:
                  const TextStyle(
                    color:
                    Color(
                      0xFF9AA4B8,
                    ),

                    fontSize:
                    10,
                  ),
                ),
              ],
            );
          }

          final tourists =
              snapshot.data ??
                  <FriendUser>[];

          if (tourists.isEmpty) {
            return _initialState();
          }

          return ListView(
            physics:
            const AlwaysScrollableScrollPhysics(),

            padding:
            const EdgeInsets.fromLTRB(
              16,
              4,
              16,
              30,
            ),

            children: [
              const Text(
                'Recommended for You',

                style:
                TextStyle(
                  color:
                  navy,

                  fontSize:
                  17,

                  fontWeight:
                  FontWeight.w800,
                ),
              ),

              const SizedBox(
                height:
                4,
              ),

              const Text(
                'Travelers with interests similar to yours',

                style:
                TextStyle(
                  color:
                  grey,

                  fontSize:
                  10,
                ),
              ),

              const SizedBox(
                height:
                12,
              ),

              ...tourists.map(
                    (tourist) =>
                    _recommendedTouristTile(
                      tourist,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _recommendedTouristTile(
      FriendUser tourist,
      ) {
    return Container(
      margin:
      const EdgeInsets.only(
        bottom:
        10,
      ),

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
          const Color(
            0xFFE8ECF3,
          ),
        ),

        boxShadow:
        [
          BoxShadow(
            color:
            Colors.black.withValues(
              alpha:
              0.035,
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

      child:
      InkWell(
        borderRadius:
        BorderRadius.circular(
          18,
        ),

        onTap:
            () async {
          await Navigator.push(
            context,

            MaterialPageRoute(
              builder: (_) =>
                  TouristProfilePage(
                    userId:
                    tourist.userId,
                  ),
            ),
          );

          if (!mounted) return;

          await _refreshRecommended();
        },

        child:
        Padding(
          padding:
          const EdgeInsets.all(
            14,
          ),

          child:
          Row(
            children: [
              _avatar(
                tourist,
                29,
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
                    Row(
                      children: [
                        Expanded(
                          child:
                          Text(
                            tourist.fullName,

                            maxLines:
                            1,

                            overflow:
                            TextOverflow.ellipsis,

                            style:
                            const TextStyle(
                              color:
                              navy,

                              fontSize:
                              13,

                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                        ),

                        Container(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal:
                            8,

                            vertical:
                            4,
                          ),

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
                          ),

                          child:
                          Text(
                            '${tourist.preferenceMatchPercent}% match',

                            style:
                            const TextStyle(
                              color:
                              primaryBlue,

                              fontSize:
                              9,

                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height:
                      7,
                    ),

                    Wrap(
                      spacing:
                      6,

                      runSpacing:
                      5,

                      children:
                      tourist
                          .matchedPreferences
                          .map(
                            (category) =>
                            _preferenceChip(
                              category,
                            ),
                      )
                          .toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width:
                6,
              ),

              const Icon(
                Icons
                    .chevron_right_rounded,

                color:
                navy,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preferenceChip(
      String category,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal:
        8,

        vertical:
        4,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF4F7FC,
        ),

        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),

      child:
      Text(
        category,

        style:
        const TextStyle(
          color:
          deepBlue,

          fontSize:
          9,

          fontWeight:
          FontWeight.w600,
        ),
      ),
    );
  }

  // =========================================================
  // AVATAR
  // =========================================================

  Widget _avatar(
      FriendUser tourist,
      double radius,
      ) {
    return CircleAvatar(
      radius:
      radius,

      backgroundImage:
      tourist.avatarUrl != null &&
          tourist.avatarUrl!.isNotEmpty
          ? NetworkImage(
        tourist.avatarUrl!,
      )
          : const AssetImage(
        'assets/images/glossy_tiger_explorer_mascot.png',
      ) as ImageProvider,
    );
  }

  // =========================================================
  // INITIAL / EMPTY
  // =========================================================

  Widget _initialState() {
    return const Center(
      child: Column(
        mainAxisSize:
        MainAxisSize.min,

        children: [
          Icon(
            Icons
                .people_outline_rounded,

            size:
            56,

            color:
            Color(
              0xFFB6C1D4,
            ),
          ),

          SizedBox(
            height:
            14,
          ),

          Text(
            'Discover New Travel Buddies',

            style:
            TextStyle(
              color:
              grey,
            ),
          ),

          SizedBox(
            height:
            6,
          ),

          Text(
            'Explore Malaysia Go and we\'ll help you \nfind travelers with similar interests.',

            textAlign:
            TextAlign.center,

            style:
            TextStyle(
              color:
              Color(
                0xFF9AA4B8,
              ),

              fontSize:
              10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return const Center(
      child: Column(
        mainAxisSize:
        MainAxisSize.min,

        children: [
          Icon(
            Icons
                .person_off_outlined,

            size:
            56,

            color:
            Color(
              0xFFB6C1D4,
            ),
          ),

          SizedBox(
            height:
            14,
          ),

          Text(
            'No matching tourists found.',

            style:
            TextStyle(
              color:
              grey,
            ),
          ),
        ],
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
        10,
      ),

      child:
      Row(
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

              boxShadow:
              [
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

            child:
            IconButton(
              onPressed:
                  () =>
                  Navigator.maybePop(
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
            child:
            Text(
              'Find Friends',

              textAlign:
              TextAlign.center,

              style:
              TextStyle(
                color:
                navy,

                fontSize:
                21,

                fontWeight:
                FontWeight.w800,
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