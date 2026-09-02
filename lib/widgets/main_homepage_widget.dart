import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/main_home_controller.dart';
import '../models/main_home_model.dart';
import '../utils/main_home_colors.dart';
import '../user_profile_page.dart';

class MainHomepageContent extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            18,
            14,
            18,
            112,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(context),

              const SizedBox(height: 18),

              _searchBar(),

              const SizedBox(height: 16),

              _tripCard(),

              const SizedBox(height: 22),

              _mapSection(),

              const SizedBox(height: 10),

              _featureButtons(),

              const SizedBox(height: 12),

              _nearbySection(),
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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // =====================================================
        // PROFILE BUTTON
        // =====================================================

        InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                const UserProfilePage(),
              ),
            );
          },
          customBorder: const CircleBorder(),
          child: Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(
                0xFFE7F5FF,
              ),
              border: Border.all(
                color: const Color(
                  0xFFB9E3FF,
                ),
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/glossy_tiger_explorer_mascot.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (
                  _,
                  __,
                  ___,
                  ) {
                return const Icon(
                  Icons.person,
                  color:
                  MainHomeColors.deepBlue,
                );
              },
            ),
          ),
        ),

        const SizedBox(width: 13),

        const Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                'Good Morning,',
                style: TextStyle(
                  color:
                  Color(0xFF1E326B),
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w500,
                ),
              ),

              SizedBox(height: 1),

              Text(
                'Explorer! ☀️',
                style: TextStyle(
                  color:
                  MainHomeColors.navy,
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
  // NOTIFICATION
  // =========================================================

  Widget _notificationButton() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: () {
            onComingSoon(
              'Notifications',
            );
          },
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: MainHomeColors.navy,
            size: 31,
          ),
        ),

        Positioned(
          right: 1,
          top: 0,
          child: Container(
            width: 19,
            height: 19,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(
                0xFFFF4048,
              ),
              shape: BoxShape.circle,
            ),
            child: const Text(
              '2',
              style: TextStyle(
                color: Colors.white,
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
  // SEARCH BAR
  // =========================================================

  Widget _searchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(26),
        border: Border.all(
          color:
          MainHomeColors.searchBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(
              0x10000000,
            ),
            blurRadius: 12,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: TextField(
        textInputAction:
        TextInputAction.search,
        textAlignVertical:
        TextAlignVertical.center,
        onSubmitted: (value) {
          final String search =
          value.trim();

          if (search.isNotEmpty) {
            onComingSoon(
              'Search: $search',
            );
          }
        },
        decoration:
        const InputDecoration(
          border: InputBorder.none,
          prefixIcon: Padding(
            padding: EdgeInsets.only(
              left: 10,
              right: 6,
            ),
            child: Icon(
              Icons.search_rounded,
              color:
              Color(0xFF243A70),
              size: 25,
            ),
          ),
          prefixIconConstraints:
          BoxConstraints(
            minWidth: 46,
          ),
          hintText:
          'Search Penang attractions, food, places...',
          hintStyle: TextStyle(
            color:
            MainHomeColors.searchHint,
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

  Widget _tripCard() {
    return InkWell(
      onTap: () {
        onComingSoon(
          'George Town Heritage Escape',
        );
      },
      borderRadius:
      BorderRadius.circular(22),
      child: Container(
        constraints:
        const BoxConstraints(
          minHeight: 118,
        ),
        padding:
        const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(22),
          border: Border.all(
            color:
            MainHomeColors.lightBorder,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(
                0x10000000,
              ),
              blurRadius: 12,
              offset: Offset(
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
              child: Image.asset(
                'assets/images/penang_georgetown_trip.png',
                width: 82,
                height: 88,
                fit: BoxFit.cover,
                errorBuilder: (
                    _,
                    __,
                    ___,
                    ) {
                  return Container(
                    width: 82,
                    height: 88,
                    color:
                    MainHomeColors
                        .softGrey,
                    child: const Icon(
                      Icons.location_city,
                      color:
                      MainHomeColors
                          .deepBlue,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  const Text(
                    'YOUR NEXT ADVENTURE',
                    style: TextStyle(
                      color:
                      MainHomeColors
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

                  const Text(
                    'George Town Heritage Escape',
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style: TextStyle(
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

                  const Text(
                    '2 days trip  ·  3/6\nactivities completed',
                    maxLines: 2,
                    style: TextStyle(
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

                  ClipRRect(
                    borderRadius:
                    BorderRadius.circular(
                      10,
                    ),
                    child:
                    const LinearProgressIndicator(
                      value: .68,
                      minHeight: 6,
                      backgroundColor:
                      Color(
                        0xFFE3E8EF,
                      ),
                      valueColor:
                      AlwaysStoppedAnimation<
                          Color>(
                        MainHomeColors
                            .primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            SizedBox(
              width: 74,
              height: 92,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/winking_tiger_traveller_mascot.png',
                      fit: BoxFit.contain,
                      alignment:
                      Alignment
                          .bottomCenter,
                      errorBuilder: (
                          _,
                          __,
                          ___,
                          ) {
                        return const SizedBox
                            .shrink();
                      },
                    ),
                  ),

                  Positioned(
                    left: 0,
                    top: 0,
                    child: Material(
                      color: Colors.white,
                      elevation: 1,
                      shape:
                      const CircleBorder(),
                      child: InkWell(
                        customBorder:
                        const CircleBorder(),
                        onTap: () {},
                        child:
                        const SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(
                            Icons
                                .favorite_rounded,
                            size: 18,
                            color: Color(
                              0xFFFF4C57,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const Positioned(
                    right: -4,
                    top: 5,
                    child: Icon(
                      Icons
                          .chevron_right_rounded,
                      size: 24,
                      color:
                      MainHomeColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // MAP SECTION
  // =========================================================

  Widget _mapSection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text(
              '🌴',
              style: TextStyle(
                fontSize: 25,
              ),
            ),

            SizedBox(width: 6),

            Text(
              'Exploration Map',
              style: TextStyle(
                color:
                MainHomeColors.navy,
                fontSize: 16,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        SizedBox(
          height: 228,
          child: ClipRRect(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController:
                    controller
                        .mapController,
                    options:
                    const MapOptions(
                      initialCenter:
                      MainHomeController
                          .penangCenter,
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
                          _osmMarker(
                            point:
                            const LatLng(
                              5.41456,
                              100.32981,
                            ),
                            title: 'KOMTAR',
                            color:
                            MainHomeColors
                                .primaryBlue,
                            icon: Icons
                                .location_city_rounded,
                          ),

                          _osmMarker(
                            point:
                            const LatLng(
                              5.41427,
                              100.33759,
                            ),
                            title:
                            'Khoo Kongsi',
                            color:
                            const Color(
                              0xFFFF8A00,
                            ),
                            icon: Icons
                                .account_balance_rounded,
                          ),

                          _osmMarker(
                            point:
                            const LatLng(
                              5.41785,
                              100.34112,
                            ),
                            title:
                            'Pinang Peranakan',
                            color:
                            const Color(
                              0xFF8E44DD,
                            ),
                            icon: Icons
                                .museum_rounded,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ===========================================
                // MAP CATEGORY CHIPS
                // ===========================================

                Positioned(
                  left: 10,
                  top: 9,
                  child: Row(
                    children: [
                      _mapChip(
                        title: 'Attractions',
                        icon: Icons
                            .account_balance_rounded,
                      ),

                      const SizedBox(
                        width: 7,
                      ),

                      _mapChip(
                        title: 'Food',
                        icon: Icons
                            .restaurant_rounded,
                      ),

                      const SizedBox(
                        width: 7,
                      ),

                      _mapChip(
                        title: 'Transport',
                        icon: Icons
                            .directions_bus_rounded,
                      ),
                    ],
                  ),
                ),

                // ===========================================
                // ZOOM CONTROLS
                // ===========================================

                Positioned(
                  left: 9,
                  bottom: 38,
                  child: _zoomControls(),
                ),

                // ===========================================
                // RESET MAP
                // ===========================================

                Positioned(
                  right: 9,
                  bottom: 34,
                  child: Material(
                    color: Colors.white,
                    elevation: 3,
                    shape:
                    const CircleBorder(),
                    child: IconButton(
                      onPressed:
                      controller.resetMap,
                      icon: const Icon(
                        Icons
                            .my_location_rounded,
                        color:
                        MainHomeColors.navy,
                      ),
                    ),
                  ),
                ),

                // ===========================================
                // FULL MAP BUTTON
                // ===========================================

                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        onComingSoon(
                          'Explore Map',
                        );
                      },
                      style:
                      ElevatedButton
                          .styleFrom(
                        elevation: 3,
                        backgroundColor:
                        Colors.white,
                        foregroundColor:
                        MainHomeColors
                            .navy,
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius
                              .circular(
                            24,
                          ),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Text(
                            'View Full Map',
                            style:
                            TextStyle(
                              fontSize: 12,
                              fontWeight:
                              FontWeight
                                  .w700,
                            ),
                          ),

                          SizedBox(
                            width: 8,
                          ),

                          Icon(
                            Icons
                                .chevron_right_rounded,
                            size: 20,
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
  // OSM MARKER
  // =========================================================

  Marker _osmMarker({
    required LatLng point,
    required String title,
    required Color color,
    required IconData icon,
  }) {
    return Marker(
      point: point,
      width: 118,
      height: 72,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: () {
          onComingSoon(title);
        },
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(
                      0x33000000,
                    ),
                    blurRadius: 6,
                    offset: Offset(
                      0,
                      3,
                    ),
                  ),
                ],
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 21,
              ),
            ),

            const SizedBox(
              height: 2,
            ),

            Container(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 6,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: const Color(
                  0xEFFFFFFF,
                ),
                borderRadius:
                BorderRadius.circular(
                  8,
                ),
              ),
              child: Text(
                title,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style: const TextStyle(
                  color:
                  MainHomeColors.navy,
                  fontSize: 9,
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
  // MAP CATEGORY CHIP
  // =========================================================

  Widget _mapChip({
    required String title,
    required IconData icon,
  }) {
    final bool selected =
        controller.mapCategory ==
            title;

    Color iconColor;

    if (title == 'Food') {
      iconColor =
          MainHomeColors.yellow;
    } else if (title ==
        'Transport') {
      iconColor =
      const Color(
        0xFF4CB848,
      );
    } else {
      iconColor = selected
          ? Colors.white
          : MainHomeColors
          .primaryBlue;
    }

    return Material(
      color: selected
          ? MainHomeColors
          .primaryBlue
          : Colors.white,
      elevation: 3,
      borderRadius:
      BorderRadius.circular(22),
      child: InkWell(
        borderRadius:
        BorderRadius.circular(22),
        onTap: () {
          controller.setMapCategory(
            title,
          );
        },
        child: Padding(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 9,
            vertical: 7,
          ),
          child: Row(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: iconColor,
              ),

              const SizedBox(
                width: 7,
              ),

              Text(
                title,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : MainHomeColors
                      .navy,
                  fontSize: 11,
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
  // ZOOM CONTROLS
  // =========================================================

  Widget _zoomControls() {
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius:
      BorderRadius.circular(15),
      child: SizedBox(
        width: 36,
        height: 70,
        child: Column(
          children: [
            Expanded(
              child: InkWell(
                borderRadius:
                const BorderRadius
                    .vertical(
                  top:
                  Radius.circular(
                    15,
                  ),
                ),
                onTap:
                controller.zoomIn,
                child: const Center(
                  child: Icon(
                    Icons.add_rounded,
                    color:
                    MainHomeColors.navy,
                  ),
                ),
              ),
            ),

            const Divider(
              height: 1,
            ),

            Expanded(
              child: InkWell(
                borderRadius:
                const BorderRadius
                    .vertical(
                  bottom:
                  Radius.circular(
                    15,
                  ),
                ),
                onTap:
                controller.zoomOut,
                child: const Center(
                  child: Icon(
                    Icons.remove_rounded,
                    color:
                    MainHomeColors.navy,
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
  // FEATURE BUTTONS
  // =========================================================

  Widget _featureButtons() {
    return SizedBox(
      height: 108,
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment
            .spaceBetween,
        children:
        controller.features.map(
              (item) {
            return Expanded(
              child: _featureButton(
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
      onTap: () {
        onFeatureTap(item);
      },
      borderRadius:
      BorderRadius.circular(35),
      child: Column(
        children: [
          Container(
            width: 63,
            height: 63,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(
                  0xFFE5EAF2,
                ),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(
                    0x0D000000,
                  ),
                  blurRadius: 8,
                  offset: Offset(
                    0,
                    3,
                  ),
                ),
              ],
            ),
            clipBehavior:
            Clip.antiAlias,
            child: Image.asset(
              item.image,
              fit: BoxFit.cover,
              errorBuilder: (
                  _,
                  __,
                  ___,
                  ) {
                return Container(
                  color: const Color(
                    0xFFF4F7FB,
                  ),
                  child: const Icon(
                    Icons.apps_rounded,
                    color:
                    MainHomeColors
                        .deepBlue,
                  ),
                );
              },
            ),
          ),

          const SizedBox(
            height: 7,
          ),

          Text(
            item.title,
            textAlign:
            TextAlign.center,
            maxLines: 2,
            style: const TextStyle(
              color:
              MainHomeColors.navy,
              fontSize: 9.4,
              height: 1.15,
              fontWeight:
              FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NEARBY SECTION
  // =========================================================

  Widget _nearbySection() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Nearby For You',
                style: TextStyle(
                  color:
                  MainHomeColors.navy,
                  fontSize: 17,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),

            TextButton(
              onPressed: () {
                onComingSoon(
                  'Nearby Places',
                );
              },
              child: const Row(
                children: [
                  Text(
                    'See All',
                    style: TextStyle(
                      color:
                      MainHomeColors
                          .primaryBlue,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),

                  SizedBox(
                    width: 2,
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
          height: 8,
        ),

        SizedBox(
          height: 192,
          child: ListView.separated(
            scrollDirection:
            Axis.horizontal,
            itemCount:
            controller
                .nearbyPlaces
                .length,
            separatorBuilder: (
                _,
                __,
                ) {
              return const SizedBox(
                width: 12,
              );
            },
            itemBuilder: (
                _,
                index,
                ) {
              return _nearbyCard(
                controller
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
      NearbyPlace place,
      ) {
    return InkWell(
      onTap: () {
        onComingSoon(
          place.name,
        );
      },
      borderRadius:
      BorderRadius.circular(18),
      child: Container(
        width: 162,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          border: Border.all(
            color:
            MainHomeColors.lightBorder,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(
                0x0D000000,
              ),
              blurRadius: 9,
              offset: Offset(
                0,
                3,
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                  const BorderRadius
                      .vertical(
                    top: Radius.circular(
                      17,
                    ),
                  ),
                  child: Image.asset(
                    place.image,
                    width: 162,
                    height: 108,
                    fit: BoxFit.cover,
                    errorBuilder: (
                        _,
                        __,
                        ___,
                        ) {
                      return Container(
                        width: 162,
                        height: 108,
                        color:
                        const Color(
                          0xFFEAF2F8,
                        ),
                        child:
                        const Icon(
                          Icons.photo_rounded,
                          color:
                          MainHomeColors
                              .deepBlue,
                        ),
                      );
                    },
                  ),
                ),

                // ===========================================
                // FAVOURITE
                // ===========================================

                Positioned(
                  right: 7,
                  top: 7,
                  child: Material(
                    color:
                    Colors.transparent,
                    child: InkWell(
                      customBorder:
                      const CircleBorder(),
                      onTap: () {},
                      child: Container(
                        width: 31,
                        height: 31,
                        alignment:
                        Alignment.center,
                        decoration:
                        const BoxDecoration(
                          color: Color(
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
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ),

                // ===========================================
                // DISTANCE
                // ===========================================

                Positioned(
                  left: 7,
                  bottom: 7,
                  child: Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      MainHomeColors
                          .primaryBlue,
                      borderRadius:
                      BorderRadius
                          .circular(
                        13,
                      ),
                    ),
                    child: Text(
                      '📍 ${place.distance}',
                      style:
                      const TextStyle(
                        color:
                        Colors.white,
                        fontSize: 9,
                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding:
              const EdgeInsets
                  .fromLTRB(
                10,
                9,
                10,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      place.name,
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        MainHomeColors
                            .navy,
                        fontSize: 12,
                        fontWeight:
                        FontWeight
                            .w800,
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
                      fontSize: 11,
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
                  ),

                  const SizedBox(
                    width: 3,
                  ),

                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color:
                    MainHomeColors.yellow,
                  ),
                ],
              ),
            ),

            Padding(
              padding:
              const EdgeInsets
                  .fromLTRB(
                10,
                7,
                10,
                8,
              ),
              child: Text(
                place.category,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
                style: const TextStyle(
                  color:
                  MainHomeColors
                      .inactiveText,
                  fontSize: 9.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}