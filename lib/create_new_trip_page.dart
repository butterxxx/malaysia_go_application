import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_itinerary_page.dart';

class CreateNewTripPage extends StatefulWidget {
  const CreateNewTripPage({super.key});

  @override
  State<CreateNewTripPage> createState() => _CreateNewTripPageState();
}

class _CreateNewTripPageState extends State<CreateNewTripPage> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color darkBlue = Color(0xFF07195B);
  static const Color primaryBlue = Color(0xFF1478F2);
  static const Color textGrey = Color(0xFF7180A2);
  static const Color lightBorder = Color(0xFFE3E9F2);

  final SupabaseClient supabase = Supabase.instance.client;

  // ============================================================
  // DESTINATION
  // ============================================================

  final TextEditingController destinationController =
  TextEditingController();

  final FocusNode destinationFocusNode = FocusNode();

  Timer? _searchDebounce;

  bool isSearchingDestination = false;
  bool showDestinationSuggestions = false;

  String? selectedDestination;
  String? selectedCity;
  String? selectedState;

  List<Map<String, dynamic>> destinationSuggestions = [];

  // ============================================================
  // INTERESTS
  // ============================================================

  final List<String> interests = [
    'Culture',
    'Food',
    'Nature',
    'Heritage',
    'Adventure',
    'Shopping',
  ];

  final Set<String> selectedInterests = {};

  // ============================================================
  // BUDGET
  // ============================================================

  static const double minimumBudget = 0;
  static const double maximumBudget = 5000;

  RangeValues budgetRange = const RangeValues(
    300,
    1500,
  );

  // ============================================================
  // DURATION
  // ============================================================

  final List<String> durationOptions = [
    '1 Day',
    '2-3 Days',
    '4-6 Days',
    '7+ Days',
  ];

  String? selectedDuration;

  // ============================================================
  // TRAVEL STYLE
  // ============================================================

  final List<String> travelStyles = [
    'Solo',
    'Couple',
    'Family',
    'Friends',
  ];

  String? selectedTravelStyle;

  // ============================================================
  // GENERATE
  // ============================================================

  bool isGenerating = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    destinationFocusNode.addListener(() {
      if (!mounted) return;

      setState(() {
        showDestinationSuggestions =
            destinationFocusNode.hasFocus &&
                destinationController.text.trim().length >= 2;
      });
    });
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _searchDebounce?.cancel();
    destinationController.dispose();
    destinationFocusNode.dispose();
    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: [
                    _buildHeader(),

                    // only the card moves upward
                    Transform.translate(
                      offset: const Offset(
                        0,
                        -115,
                      ),
                      child: _buildPreferenceCard(),
                    ),
                  ],
                ),
              ),
            ),

            _buildGenerateButton(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return SizedBox(
      width: double.infinity,
      height: 385,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ======================================================
          // TIGER + BACKGROUND
          // IMAGE DOES NOT MOVE
          // ======================================================

          Positioned.fill(
            child: Image.asset(
              'assets/images/itenerary_tiger.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),

          // ======================================================
          // BACK
          // ======================================================

          Positioned(
            left: 20,
            top: 18,
            child: _buildBackButton(),
          ),

          // ======================================================
          // STEP
          // ======================================================

          Positioned(
            right: 20,
            top: 18,
            child: _buildStepIndicator(),
          ),

          // ======================================================
          // TITLE
          // ======================================================

          const Positioned(
            left: 28,
            top: 125,
            child: Text(
              'Create New Trip',
              style: TextStyle(
                fontSize: 29,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
                color: darkBlue,
              ),
            ),
          ),

          // ======================================================
          // SUBTITLE
          // ======================================================

          const Positioned(
            left: 29,
            top: 169,
            child: Text(
              'Tell us your travel preferences',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: textGrey,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BACK BUTTON
  // ============================================================

  Widget _buildBackButton() {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: Colors.black.withOpacity(0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          Navigator.maybePop(context);
        },
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons.arrow_back_rounded,
            color: darkBlue,
            size: 27,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STEP INDICATOR
  // ============================================================

  Widget _buildStepIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          height: 42,
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFFE4EAF3),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '✨',
                style: TextStyle(
                  fontSize: 15,
                ),
              ),
              SizedBox(width: 6),
              Text(
                'Step 1 of 2',
                style: TextStyle(
                  color: primaryBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ProgressSegment(active: true),
            SizedBox(width: 4),
            _ProgressSegment(active: true),
            SizedBox(width: 4),
            _ProgressSegment(active: false),
            SizedBox(width: 4),
            _ProgressSegment(active: false),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // PREFERENCE CARD
  // ============================================================

  Widget _buildPreferenceCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(
        horizontal: 18,
      ),
      padding: const EdgeInsets.fromLTRB(
        18,
        20,
        18,
        18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(27),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ======================================================
          // DESTINATION
          // ======================================================

          _sectionHeader(
            number: '1.',
            title: 'Destination',
            icon: Icons.location_on_rounded,
            iconColor: const Color(0xFFFF4F85),
            backgroundColor: const Color(0xFFFFE7EF),
          ),

          const SizedBox(height: 13),

          _buildDestinationSearch(),

          if (showDestinationSuggestions)
            _buildDestinationSuggestions(),

          if (selectedDestination != null) ...[
            const SizedBox(height: 10),
            _buildSelectedDestination(),
          ],

          _divider(),

          // ======================================================
          // INTERESTS
          // ======================================================

          _sectionHeader(
            number: '2.',
            title: 'Interests',
            icon: Icons.favorite_rounded,
            iconColor: const Color(0xFF8656F5),
            backgroundColor: const Color(0xFFF0E9FF),
          ),

          const SizedBox(height: 13),

          _buildInterestGrid(),

          _divider(),

          // ======================================================
          // BUDGET
          // ======================================================

          _sectionHeader(
            number: '3.',
            title: 'Enter Budget Range (RM)',
            icon: Icons.account_balance_wallet_rounded,
            iconColor: const Color(0xFF25B83B),
            backgroundColor: const Color(0xFFE5F8E5),
          ),

          const SizedBox(height: 15),

          _buildBudget(),

          _divider(),

          // ======================================================
          // DURATION
          // ======================================================

          _sectionHeader(
            number: '4.',
            title: 'Trip Duration',
            icon: Icons.calendar_month_rounded,
            iconColor: const Color(0xFF1676F3),
            backgroundColor: const Color(0xFFE3F0FF),
          ),

          const SizedBox(height: 13),

          _buildDuration(),

          _divider(),

          // ======================================================
          // TRAVEL STYLE
          // ======================================================

          _sectionHeader(
            number: '5.',
            title: 'Travel Style',
            icon: Icons.group_rounded,
            iconColor: const Color(0xFFFF9B13),
            backgroundColor: const Color(0xFFFFF0D9),
          ),

          const SizedBox(height: 13),

          _buildTravelStyle(),

          const SizedBox(height: 17),

          _buildAIInfo(),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget _sectionHeader({
    required String number,
    required String title,
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 22,
          ),
        ),

        const SizedBox(width: 11),

        Expanded(
          child: Text(
            '$number $title',
            style: const TextStyle(
              color: darkBlue,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // DESTINATION SEARCH
  // ============================================================

  Widget _buildDestinationSearch() {
    return Container(
      height: 55,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: destinationFocusNode.hasFocus
              ? primaryBlue
              : lightBorder,
          width: destinationFocusNode.hasFocus
              ? 1.4
              : 1,
        ),
      ),
      child: TextField(
        controller: destinationController,
        focusNode: destinationFocusNode,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        onChanged: _onDestinationChanged,
        style: const TextStyle(
          color: Color(0xFF222735),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'Search state or city...',
          hintStyle: const TextStyle(
            color: Color(0xFF8A93AA),
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF8291B2),
            size: 25,
          ),
          suffixIcon: destinationController.text.isNotEmpty
              ? IconButton(
            onPressed: _removeDestination,
            icon: const Icon(
              Icons.close_rounded,
              color: Color(0xFF313849),
              size: 21,
            ),
          )
              : null,
        ),
      ),
    );
  }

  // ============================================================
  // DESTINATION INPUT CHANGE
  // ============================================================

  void _onDestinationChanged(String value) {
    final String query = value.trim();

    setState(() {
      selectedDestination = null;
      selectedCity = null;
      selectedState = null;
    });

    _searchDebounce?.cancel();

    if (query.length < 2) {
      setState(() {
        destinationSuggestions = [];
        showDestinationSuggestions = false;
        isSearchingDestination = false;
      });

      return;
    }

    setState(() {
      showDestinationSuggestions = true;
      isSearchingDestination = true;
    });

    _searchDebounce = Timer(
      const Duration(
        milliseconds: 650,
      ),
          () {
        _searchMalaysiaLocations(
          query,
        );
      },
    );
  }

  // ============================================================
  // ENGLISH MALAYSIA LOCATION
  // ============================================================

  String _normalizeMalaysiaName(
      String value,
      ) {
    final String key =
    value.trim().toLowerCase();

    const Map<String, String> replacements = {
      'pulau pinang': 'Penang',
      'wilayah persekutuan kuala lumpur':
      'Kuala Lumpur',
      'wilayah persekutuan putrajaya':
      'Putrajaya',
      'wilayah persekutuan labuan':
      'Labuan',
    };

    return replacements[key] ??
        value.trim();
  }

  // ============================================================
  // OSM SEARCH
  // ============================================================

  Future<void> _searchMalaysiaLocations(
      String query,
      ) async {
    try {
      final Uri uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': '$query, Malaysia',
          'format': 'jsonv2',
          'countrycodes': 'my',
          'addressdetails': '1',
          'namedetails': '1',
          'accept-language': 'en',
          'limit': '10',
        },
      );

      final http.Response response =
      await http.get(
        uri,
        headers: {
          'User-Agent':
          'MalaysiaGoStudentProject/1.0',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Location search failed.',
        );
      }

      final List<dynamic> data =
      jsonDecode(
        response.body,
      );

      final Map<String, Map<String, dynamic>>
      unique = {};

      for (final dynamic raw in data) {
        if (raw
        is! Map<String, dynamic>) {
          continue;
        }

        final dynamic address =
        raw['address'];

        if (address
        is! Map<String, dynamic>) {
          continue;
        }

        String city = (
            address['city'] ??
                address['town'] ??
                address['municipality'] ??
                address['village'] ??
                ''
        ).toString().trim();

        String state = (
            address['state'] ??
                address['region'] ??
                ''
        ).toString().trim();

        city =
            _normalizeMalaysiaName(
              city,
            );

        state =
            _normalizeMalaysiaName(
              state,
            );

        final String osmType =
            raw['type']?.toString() ??
                '';

        final bool cityResult =
            city.isNotEmpty &&
                (
                    osmType == 'city' ||
                        osmType == 'town' ||
                        osmType == 'municipality' ||
                        osmType == 'village'
                );

        String display = '';

        if (cityResult) {
          if (state.isNotEmpty &&
              city.toLowerCase() !=
                  state.toLowerCase()) {
            display =
            '$city, $state';
          } else {
            display =
            '$city, Malaysia';
          }
        } else if (state.isNotEmpty) {
          display =
          '$state, Malaysia';
        } else {
          continue;
        }

        unique[
        display.toLowerCase()
        ] = {
          'display': display,
          'city':
          cityResult ? city : '',
          'state': state,
          'type':
          cityResult ? 'City' : 'State',
        };
      }

      if (!mounted) return;

      setState(() {
        destinationSuggestions =
            unique.values.toList();

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        destinationSuggestions = [];
        isSearchingDestination = false;
      });

      debugPrint(
        'Location search error: $e',
      );
    }
  }

  // ============================================================
  // DESTINATION SUGGESTION LIST
  // ============================================================

  Widget _buildDestinationSuggestions() {
    return Container(
      margin: const EdgeInsets.only(
        top: 7,
      ),
      constraints: const BoxConstraints(
        maxHeight: 270,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          15,
        ),
        border: Border.all(
          color: lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              0.05,
            ),
            blurRadius: 12,
            offset: const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: isSearchingDestination
          ? const Padding(
        padding: EdgeInsets.all(
          16,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 19,
              height: 19,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
            SizedBox(
              width: 10,
            ),
            Text(
              'Searching Malaysia...',
              style: TextStyle(
                color: textGrey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      )
          : destinationSuggestions.isEmpty
          ? const Padding(
        padding: EdgeInsets.all(
          15,
        ),
        child: Row(
          children: [
            Icon(
              Icons
                  .location_off_outlined,
              color: textGrey,
              size: 20,
            ),
            SizedBox(
              width: 9,
            ),
            Text(
              'No destination found.',
              style: TextStyle(
                color: textGrey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      )
          : ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount:
        destinationSuggestions.length,
        separatorBuilder:
            (
            context,
            index,
            ) =>
        const Divider(
          height: 1,
          color: Color(
            0xFFF0F2F6,
          ),
        ),
        itemBuilder: (
            context,
            index,
            ) {
          final item =
          destinationSuggestions[index];

          final String display =
              item['display']
                  ?.toString() ??
                  '';

          final String type =
              item['type']
                  ?.toString() ??
                  'Location';

          return InkWell(
            onTap: () {
              _selectDestination(
                item,
              );
            },
            child: Padding(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 13,
                vertical: 11,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFEEF6FF,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        11,
                      ),
                    ),
                    child: Icon(
                      type == 'City'
                          ? Icons
                          .location_city_rounded
                          : Icons
                          .map_outlined,
                      color:
                      primaryBlue,
                      size: 20,
                    ),
                  ),

                  const SizedBox(
                    width: 10,
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Text(
                          display,
                          maxLines: 1,
                          overflow:
                          TextOverflow
                              .ellipsis,
                          style:
                          const TextStyle(
                            color:
                            darkBlue,
                            fontSize:
                            13,
                            fontWeight:
                            FontWeight
                                .w700,
                          ),
                        ),
                        const SizedBox(
                          height: 3,
                        ),
                        Text(
                          '$type • Malaysia',
                          style:
                          const TextStyle(
                            color:
                            textGrey,
                            fontSize:
                            10.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Icon(
                    Icons
                        .chevron_right_rounded,
                    color: Color(
                      0xFFAAB4C7,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // SELECT DESTINATION
  // ============================================================

  void _selectDestination(
      Map<String, dynamic> item,
      ) {
    setState(() {
      selectedDestination =
          item['display']?.toString();

      selectedCity =
          item['city']?.toString();

      selectedState =
          item['state']?.toString();

      destinationController.text =
          selectedDestination ?? '';

      destinationSuggestions = [];

      showDestinationSuggestions =
      false;
    });

    destinationFocusNode.unfocus();
  }

  // ============================================================
  // REMOVE DESTINATION
  // ============================================================

  void _removeDestination() {
    setState(() {
      selectedDestination = null;
      selectedCity = null;
      selectedState = null;

      destinationController.clear();

      destinationSuggestions = [];

      showDestinationSuggestions =
      false;
    });

    destinationFocusNode.unfocus();
  }

  // ============================================================
  // SELECTED DESTINATION CHIP
  // ============================================================

  Widget _buildSelectedDestination() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          8,
          6,
          9,
          6,
        ),
        decoration: BoxDecoration(
          color: const Color(
            0xFFF1F6FF,
          ),
          borderRadius: BorderRadius.circular(
            20,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 14,
              backgroundColor:
              Color(0xFFDCEAFF),
              child: Icon(
                Icons.location_city_rounded,
                color: primaryBlue,
                size: 16,
              ),
            ),

            const SizedBox(
              width: 7,
            ),

            Flexible(
              child: Text(
                selectedDestination ?? '',
                style: const TextStyle(
                  color: Color(
                    0xFF4271D1,
                  ),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(
              width: 6,
            ),

            GestureDetector(
              onTap: _removeDestination,
              child: const Icon(
                Icons.close_rounded,
                size: 18,
                color: Color(
                  0xFF9AABCB,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // INTERESTS
  // ============================================================

  Widget _buildInterestGrid() {
    return LayoutBuilder(
      builder: (
          context,
          constraints,
          ) {
        final double width =
            (constraints.maxWidth - 16) /
                3;

        return Wrap(
          spacing: 8,
          runSpacing: 9,
          children: interests.map(
                (
                interest,
                ) {
              final bool selected =
              selectedInterests.contains(
                interest,
              );

              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected) {
                      selectedInterests.remove(
                        interest,
                      );
                    } else {
                      selectedInterests.add(
                        interest,
                      );
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(
                    milliseconds: 150,
                  ),
                  width: width,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(
                      0xFFF8F4FF,
                    )
                        : Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      13,
                    ),
                    border: Border.all(
                      color: selected
                          ? const Color(
                        0xFF8B5CF6,
                      )
                          : lightBorder,
                      width: selected
                          ? 1.5
                          : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment.center,
                    children: [
                      if (selected) ...[
                        const Icon(
                          Icons
                              .check_circle_rounded,
                          size: 16,
                          color: Color(
                            0xFF7B51F5,
                          ),
                        ),
                        const SizedBox(
                          width: 4,
                        ),
                      ],
                      Flexible(
                        child: Text(
                          interest,
                          overflow:
                          TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? const Color(
                              0xFF7B51F5,
                            )
                                : const Color(
                              0xFF445172,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ).toList(),
        );
      },
    );
  }

  // ============================================================
  // BUDGET
  // ============================================================

  Widget _buildBudget() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _budgetBox(
                title: 'Min',
                amount: budgetRange.start,
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
              ),
              child: Text(
                '–',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Expanded(
              child: _budgetBox(
                title: 'Max',
                amount: budgetRange.end,
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 8,
        ),

        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            activeTrackColor: const Color(
              0xFF21B83C,
            ),
            inactiveTrackColor: const Color(
              0xFFE5ECE7,
            ),
            thumbColor: Colors.white,
            overlayColor: const Color(
              0x3321B83C,
            ),
            rangeThumbShape:
            const RoundRangeSliderThumbShape(
              enabledThumbRadius: 11,
              elevation: 4,
            ),
            showValueIndicator:
            ShowValueIndicator.always,
            valueIndicatorColor: darkBlue,
          ),
          child: RangeSlider(
            values: budgetRange,
            min: minimumBudget,
            max: maximumBudget,
            divisions: 100,
            labels: RangeLabels(
              'RM ${budgetRange.start.round()}',
              'RM ${budgetRange.end.round()}',
            ),
            onChanged: (
                RangeValues value,
                ) {
              setState(() {
                budgetRange = value;
              });
            },
          ),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
          ),
          child: Row(
            mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RM 0',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 10,
                ),
              ),
              Text(
                'RM 5,000',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _budgetBox({
    required String title,
    required double amount,
  }) {
    return Container(
      height: 49,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          17,
        ),
        border: Border.all(
          color: lightBorder,
        ),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(
                0xFF7554E8,
              ),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(
            width: 10,
          ),

          Container(
            width: 1,
            height: 21,
            color: lightBorder,
          ),

          const SizedBox(
            width: 10,
          ),

          const Text(
            'RM',
            style: TextStyle(
              color: textGrey,
              fontSize: 11,
            ),
          ),

          const SizedBox(
            width: 5,
          ),

          Expanded(
            child: Text(
              amount.round().toString(),
              style: const TextStyle(
                color: darkBlue,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DURATION
  // ============================================================

  Widget _buildDuration() {
    return Row(
      children: durationOptions.map(
            (
            value,
            ) {
          final bool selected =
              selectedDuration == value;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 3,
              ),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedDuration =
                        value;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(
                    milliseconds: 150,
                  ),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(
                      0xFFF2F7FF,
                    )
                        : Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      13,
                    ),
                    border: Border.all(
                      color: selected
                          ? primaryBlue
                          : lightBorder,
                      width: selected
                          ? 1.5
                          : 1,
                    ),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected
                          ? primaryBlue
                          : const Color(
                        0xFF425071,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ).toList(),
    );
  }

  // ============================================================
  // TRAVEL STYLE
  // ============================================================

  Widget _buildTravelStyle() {
    return Row(
      children: travelStyles.map(
            (
            value,
            ) {
          final bool selected =
              selectedTravelStyle == value;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 3,
              ),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedTravelStyle =
                        value;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(
                    milliseconds: 150,
                  ),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(
                      0xFFFFFAF4,
                    )
                        : Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      13,
                    ),
                    border: Border.all(
                      color: selected
                          ? const Color(
                        0xFFFF9A3C,
                      )
                          : lightBorder,
                      width: selected
                          ? 1.5
                          : 1,
                    ),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected
                          ? const Color(
                        0xFFFF8A24,
                      )
                          : const Color(
                        0xFF425071,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ).toList(),
    );
  }

  // ============================================================
  // AI INFO
  // ============================================================

  Widget _buildAIInfo() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFFEAF4FF,
        ),
        borderRadius: BorderRadius.circular(
          13,
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            color: primaryBlue,
            size: 22,
          ),
          SizedBox(
            width: 10,
          ),
          Expanded(
            child: Text(
              'Our AI will craft a personalized itinerary based on your preferences.',
              style: TextStyle(
                color: Color(
                  0xFF405078,
                ),
                fontSize: 11,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Icon(
            Icons.luggage_rounded,
            color: Color(
              0xFFFFA114,
            ),
            size: 27,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _divider() {
    return const Padding(
      padding: EdgeInsets.symmetric(
        vertical: 16,
      ),
      child: Divider(
        height: 1,
        color: Color(
          0xFFEDF0F6,
        ),
      ),
    );
  }

  // ============================================================
  // GENERATE ITINERARY
  // ============================================================

  Future<void> _generateItinerary() async {
    FocusScope.of(context).unfocus();

    // ==========================================================
    // VALIDATION
    // ==========================================================

    if (selectedDestination == null) {
      _showError(
        'Please select a destination.',
      );
      return;
    }

    if (selectedInterests.isEmpty) {
      _showError(
        'Please select at least one interest.',
      );
      return;
    }

    if (selectedDuration == null) {
      _showError(
        'Please select your trip duration.',
      );
      return;
    }

    if (selectedTravelStyle == null) {
      _showError(
        'Please select your travel style.',
      );
      return;
    }

    setState(() {
      isGenerating = true;
    });

    try {
      // ========================================================
      // LOAD REAL ACTIVE PLACES FROM SUPABASE
      // ========================================================

      final dynamic response =
      await supabase
          .from('places')
          .select('''
                id,
                name,
                city,
                state,
                address,
                description,
                latitude,
                longitude,
                image_path,
                entry_fee,
                average_visit_minutes,
                rating,
                besttime_venue_id,
                is_active
              ''')
          .eq(
        'is_active',
        true,
      );

      final List<Map<String, dynamic>>
      allPlaces =
      List<Map<String, dynamic>>.from(
        response,
      );

      debugPrint(
        'ACTIVE PLACE COUNT = ${allPlaces.length}',
      );

      if (allPlaces.isEmpty) {
        throw Exception(
          'No active places are available to the app. Check your Supabase RLS SELECT policy.',
        );
      }

      // ========================================================
      // FILTER BY CITY / STATE
      // ========================================================

      List<Map<String, dynamic>>
      matchedPlaces =
      allPlaces.where(
            (
            place,
            ) {
          return _placeMatchesDestination(
            place,
          );
        },
      ).toList();

      if (matchedPlaces.isEmpty) {
        throw Exception(
          'No places in the database match $selectedDestination.',
        );
      }

      // ========================================================
      // SCORE AND SORT
      // ========================================================

      matchedPlaces.sort(
            (
            a,
            b,
            ) {
          return _scorePlace(
            b,
          ).compareTo(
            _scorePlace(
              a,
            ),
          );
        },
      );

      // ========================================================
      // DAY COUNT
      // ========================================================

      final int dayCount =
      _getDynamicDayCount(
        matchedPlaces.length,
      );

      // max 4 attractions/day
      final int maxAttractions =
          dayCount * 4;

      final List<Map<String, dynamic>>
      selectedPlaces =
      matchedPlaces
          .take(
        maxAttractions,
      )
          .toList();

      if (selectedPlaces.isEmpty) {
        throw Exception(
          'No suitable places were found.',
        );
      }

      // ========================================================
      // CREATE ITINERARY DAYS
      // ========================================================

      final List<Map<String, dynamic>>
      generatedItinerary =
      List.generate(
        dayCount,
            (
            index,
            ) {
          return <String, dynamic>{
            'day_number':
            index + 1,
            'title':
            _buildDayTitle(
              index,
            ),
            'stops':
            <Map<String, dynamic>>[],
          };
        },
      );

      // ========================================================
      // DISTRIBUTE PLACES
      // ========================================================

      for (
      int index = 0;
      index < selectedPlaces.length;
      index++
      ) {
        final int dayIndex =
            index % dayCount;

        final List<Map<String, dynamic>>
        stops =
        generatedItinerary[dayIndex]
        ['stops']
        as List<
            Map<String, dynamic>>;

        stops.add(
          _placeToStop(
            selectedPlaces[index],
          ),
        );
      }

      // ========================================================
      // OPTIMISE EACH DAY
      // ========================================================

      for (final day
      in generatedItinerary) {
        final List<Map<String, dynamic>>
        stops =
        day['stops'] as List<
            Map<String, dynamic>>;

        _sortPlacesByDistance(
          stops,
        );

        for (
        int i = 0;
        i < stops.length;
        i++
        ) {
          if (i == 0) {
            stops[i]['distance_km'] =
            0.0;

            stops[i]['travel_minutes'] =
            0;

            continue;
          }

          final double distance =
          _distanceBetweenStops(
            stops[i - 1],
            stops[i],
          );

          stops[i]['distance_km'] =
              distance;

          stops[i]['travel_minutes'] =
              _estimateTravelMinutes(
                distance,
              );
        }

        _calculateVisitTimes(
          stops,
        );
      }

      // ========================================================
      // PREFERENCES
      // ========================================================

      final Map<String, dynamic>
      preferences = {
        'destination':
        selectedDestination,

        'city':
        selectedCity,

        'state':
        selectedState,

        'interests':
        selectedInterests.toList(),

        'budget_min':
        budgetRange.start,

        'budget_max':
        budgetRange.end,

        'duration_days':
        dayCount,

        'duration_label':
        selectedDuration,

        'travel_style':
        selectedTravelStyle,
      };

      if (!mounted) return;

      // ========================================================
      // GO TO STEP 2
      // ========================================================

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (
              context,
              ) {
            return AIItineraryPage(
              preferences:
              preferences,
              itinerary:
              generatedItinerary,
            );
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _showError(
        e
            .toString()
            .replaceFirst(
          'Exception: ',
          '',
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isGenerating = false;
        });
      }
    }
  }

  // ============================================================
  // MATCH DESTINATION
  // ============================================================

  bool _placeMatchesDestination(
      Map<String, dynamic> place,
      ) {
    final String placeCity =
        place['city']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    final String placeState =
    _normalizeMalaysiaName(
      place['state']?.toString() ??
          '',
    ).toLowerCase();

    final String wantedCity =
        selectedCity
            ?.trim()
            .toLowerCase() ??
            '';

    final String wantedState =
    _normalizeMalaysiaName(
      selectedState ?? '',
    ).toLowerCase();

    if (wantedCity.isNotEmpty &&
        placeCity == wantedCity) {
      return true;
    }

    if (wantedState.isNotEmpty &&
        placeState == wantedState) {
      return true;
    }

    return false;
  }

  // ============================================================
  // SCORE PLACE
  // ============================================================

  double _scorePlace(
      Map<String, dynamic> place,
      ) {
    double score = 0;

    // rating
    final double rating =
    _toDouble(
      place['rating'],
    );

    if (rating > 0) {
      score +=
          rating * 10;
    }

    // interests based on real DB text
    final String searchable =
    '''
        ${place['name'] ?? ''}
        ${place['description'] ?? ''}
        '''
        .toLowerCase();

    for (final interest
    in selectedInterests) {
      if (searchable.contains(
        interest.toLowerCase(),
      )) {
        score +=
        20;
      }
    }

    // entry fee fit
    final double entryFee =
    _toDouble(
      place['entry_fee'],
    );

    if (entryFee <=
        budgetRange.end) {
      score +=
      10;
    }

    return score;
  }

  // ============================================================
  // DYNAMIC DAY COUNT
  // ============================================================

  int _getDynamicDayCount(
      int placeCount,
      ) {
    final int calculatedDays =
    (placeCount / 4)
        .ceil();

    switch (selectedDuration) {
      case '1 Day':
        return 1;

      case '2-3 Days':
        return calculatedDays.clamp(
          2,
          3,
        );

      case '4-6 Days':
        return calculatedDays.clamp(
          4,
          6,
        );

      case '7+ Days':
        return calculatedDays <
            7
            ? 7
            : calculatedDays;

      default:
        return 1;
    }
  }

  // ============================================================
  // DAY TITLE
  // ============================================================

  String _buildDayTitle(
      int index,
      ) {
    final List<String> values =
    selectedInterests.toList();

    if (values.isEmpty) {
      return 'Travel Highlights';
    }

    final String interest =
    values[
    index %
        values.length
    ];

    final String location =
    selectedCity?.isNotEmpty ==
        true
        ? selectedCity!
        : selectedState
        ?.isNotEmpty ==
        true
        ? selectedState!
        : '';

    if (location.isEmpty) {
      return '$interest Highlights';
    }

    return '$interest in $location';
  }

  // ============================================================
  // PLACE -> STOP
  // ============================================================

  Map<String, dynamic> _placeToStop(
      Map<String, dynamic> place,
      ) {
    return {
      'id':
      place['id'],

      'name':
      place['name']
          ?.toString() ??
          '',

      'city':
      place['city']
          ?.toString(),

      'state':
      place['state']
          ?.toString(),

      'address':
      place['address']
          ?.toString(),

      'description':
      place['description']
          ?.toString(),

      'latitude':
      _toDouble(
        place['latitude'],
      ),

      'longitude':
      _toDouble(
        place['longitude'],
      ),

      'image_path':
      place['image_path']
          ?.toString(),

      'entry_fee':
      _toDouble(
        place['entry_fee'],
      ),

      'average_visit_minutes':
      _toInt(
        place[
        'average_visit_minutes'],
      ),

      'rating':
      _toDouble(
        place['rating'],
      ),

      'distance_km':
      0.0,

      'travel_minutes':
      0,

      'start_time':
      '',

      'end_time':
      '',
    };
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double _distanceBetweenStops(
      Map<String, dynamic> a,
      Map<String, dynamic> b,
      ) {
    final double latA =
    _toDouble(
      a['latitude'],
    );

    final double lngA =
    _toDouble(
      a['longitude'],
    );

    final double latB =
    _toDouble(
      b['latitude'],
    );

    final double lngB =
    _toDouble(
      b['longitude'],
    );

    if (latA == 0 ||
        lngA == 0 ||
        latB == 0 ||
        lngB == 0) {
      return 0;
    }

    const Distance calculator =
    Distance();

    return calculator.as(
      LengthUnit.Kilometer,
      LatLng(
        latA,
        lngA,
      ),
      LatLng(
        latB,
        lngB,
      ),
    );
  }

  // ============================================================
  // SORT BY NEAREST
  // ============================================================

  void _sortPlacesByDistance(
      List<Map<String, dynamic>> stops,
      ) {
    if (stops.length <= 2) {
      return;
    }

    final List<Map<String, dynamic>>
    sorted = [];

    final List<Map<String, dynamic>>
    remaining =
    List<Map<String, dynamic>>.from(
      stops,
    );

    sorted.add(
      remaining.removeAt(
        0,
      ),
    );

    while (remaining.isNotEmpty) {
      final Map<String, dynamic>
      current =
          sorted.last;

      int nearestIndex =
      0;

      double nearestDistance =
          double.infinity;

      for (
      int i = 0;
      i < remaining.length;
      i++
      ) {
        final double distance =
        _distanceBetweenStops(
          current,
          remaining[i],
        );

        if (distance <
            nearestDistance) {
          nearestDistance =
              distance;

          nearestIndex =
              i;
        }
      }

      sorted.add(
        remaining.removeAt(
          nearestIndex,
        ),
      );
    }

    stops
      ..clear()
      ..addAll(
        sorted,
      );
  }

  // ============================================================
  // TRAVEL TIME
  // ============================================================

  int _estimateTravelMinutes(
      double distanceKm,
      ) {
    if (distanceKm <= 0) {
      return 0;
    }

    const double averageSpeed =
    30;

    final int minutes =
    ((distanceKm /
        averageSpeed) *
        60)
        .round();

    return minutes < 5
        ? 5
        : minutes;
  }

  // ============================================================
  // VISIT TIME
  // ============================================================

  void _calculateVisitTimes(
      List<Map<String, dynamic>> stops,
      ) {
    int currentTime =
        9 * 60;

    for (final stop in stops) {
      currentTime +=
          _toInt(
            stop['travel_minutes'],
          );

      final int start =
          currentTime;

      int visitDuration =
      _toInt(
        stop[
        'average_visit_minutes'],
      );

      if (visitDuration <= 0) {
        visitDuration =
        60;
      }

      final int end =
          start +
              visitDuration;

      stop['start_time'] =
          _formatMinutes(
            start,
          );

      stop['end_time'] =
          _formatMinutes(
            end,
          );

      currentTime =
          end;
    }
  }

  String _formatMinutes(
      int totalMinutes,
      ) {
    final int hour24 =
        (totalMinutes ~/ 60) %
            24;

    final int minute =
        totalMinutes % 60;

    final String period =
    hour24 >= 12
        ? 'PM'
        : 'AM';

    int hour =
        hour24 % 12;

    if (hour == 0) {
      hour = 12;
    }

    return '$hour:${minute.toString().padLeft(2, '0')} $period';
  }

  // ============================================================
  // NUMBER HELPERS
  // ============================================================

  double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ??
          '',
    ) ??
        0;
  }

  int _toInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ??
          '',
    ) ??
        0;
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(
      String message,
      ) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
        backgroundColor: const Color(
          0xFFD94040,
        ),
      ),
    );
  }

  // ============================================================
  // GENERATE BUTTON
  // ============================================================

  Widget _buildGenerateButton() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(
        14,
        8,
        14,
        12,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 58,
          child: ElevatedButton(
            onPressed: isGenerating
                ? null
                : _generateItinerary,
            style: ElevatedButton.styleFrom(
              elevation: 5,
              shadowColor:
              primaryBlue.withOpacity(
                0.30,
              ),
              backgroundColor:
              primaryBlue,
              disabledBackgroundColor:
              primaryBlue.withOpacity(
                0.55,
              ),
              foregroundColor:
              Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  30,
                ),
              ),
              padding:
              const EdgeInsets.symmetric(
                horizontal: 13,
              ),
            ),
            child: isGenerating
                ? const SizedBox(
              width: 25,
              height: 25,
              child:
              CircularProgressIndicator(
                color:
                Colors.white,
                strokeWidth:
                3,
              ),
            )
                : Row(
              children: [
                const SizedBox(
                  width: 10,
                ),

                const Icon(
                  Icons
                      .auto_awesome_rounded,
                  size: 26,
                ),

                const Expanded(
                  child: Text(
                    'Generate AI Itinerary',
                    textAlign:
                    TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),

                Container(
                  width: 42,
                  height: 42,
                  decoration:
                  const BoxDecoration(
                    color: Colors.white,
                    shape:
                    BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons
                        .arrow_forward_rounded,
                    color:
                    primaryBlue,
                    size: 27,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SMALL PROGRESS WIDGET
// ============================================================

class _ProgressSegment extends StatelessWidget {
  final bool active;

  const _ProgressSegment({
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 27,
      height: 5,
      decoration: BoxDecoration(
        color: active
            ? _CreateNewTripPageState.primaryBlue
            : const Color(
          0xFFDCE5F2,
        ),
        borderRadius: BorderRadius.circular(
          20,
        ),
      ),
    );
  }
}