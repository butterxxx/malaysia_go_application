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

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (searchController.text
        .trim()
        .isEmpty) {
      return;
    }

    setState(() {
      searching = true;
      hasSearched = true;
    });

    try {
      final data =
      await controller
          .searchTourists(
        searchController.text,
      );

      if (!mounted) return;

      setState(() {
        results = data;
      });
    } finally {
      if (!mounted) return;

      setState(() {
        searching = false;
      });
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
                  : !hasSearched
                  ? _initialState()
                  : results.isEmpty
                  ? _emptyState()
                  : _resultList(),
            ),
          ],
        ),
      ),
    );
  }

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
                      tourist
                          .userId,
                    ),
              ),
            );
          },

          leading:
          CircleAvatar(
            radius:
            27,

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

  Widget _initialState() {
    return const Center(
      child: Column(
        mainAxisSize:
        MainAxisSize.min,

        children: [
          Icon(
            Icons
                .person_search_outlined,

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
            'Search for fellow travelers.',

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

  Widget _header() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        10,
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