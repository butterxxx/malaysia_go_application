import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/itinerary_planner_service.dart';
import 'ai_itinerary_page.dart';

class CreateNewTripPage extends StatefulWidget {
  const CreateNewTripPage({
    super.key,
  });

  @override
  State<CreateNewTripPage> createState() =>
      _CreateNewTripPageState();
}

class _CreateNewTripPageState
    extends State<CreateNewTripPage> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color darkBlue =
  Color(0xFF07195B);

  static const Color primaryBlue =
  Color(0xFF1478F2);

  static const Color textGrey =
  Color(0xFF7180A2);

  static const Color lightBorder =
  Color(0xFFE3E9F2);

  // ============================================================
  // SERVICES
  // ============================================================

  final ItineraryPlannerService
  itineraryPlannerService =
  ItineraryPlannerService();

  final SupabaseClient supabase =
      Supabase.instance.client;

  // ============================================================
  // DESTINATION
  // ============================================================

  final TextEditingController
  destinationController =
  TextEditingController();

  final FocusNode destinationFocusNode =
  FocusNode();

  Timer? _searchDebounce;

  // Ignore stale responses when the user has already typed
  // another destination.
  int _destinationSearchRequestId = 0;

  // Avoid spending another API request on the same query.
  final Map<String, List<Map<String, dynamic>>>
  _destinationSearchCache = {};

  bool isSearchingDestination = false;

  bool showDestinationSuggestions = false;

  String? destinationSearchError;

  String? selectedDestination;

  String? selectedCity;

  String? selectedState;

  // IMPORTANT:
  // Planner / Geoapify need coordinates.
  double? selectedLatitude;

  double? selectedLongitude;

  List<Map<String, dynamic>>
  destinationSuggestions = [];

  String get _geoapifyApiKey =>
      dotenv.env['GEOAPIFY_API_KEY']?.trim() ?? '';

  // ============================================================
  // INTERESTS
  // ============================================================

  // Show the six parent categories immediately so the UI never blocks
  // on a network request. Supabase refreshes them in the background.
  List<String> interests = [
    'Culture',
    'Food',
    'Nature',
    'Heritage',
    'Adventure',
    'Shopping',
  ];

  bool isRefreshingInterests = false;
  String? interestLoadError;

  final Set<String> selectedInterests =
  {};

  // ============================================================
  // BUDGET
  // ============================================================

  static const double minimumBudget =
  0;

  static const double maximumBudget =
  5000;

  RangeValues budgetRange =
  const RangeValues(
    300,
    1500,
  );

  // ============================================================
  // DURATION
  // ============================================================

  // Exact duration only. The planner must know the real number of days.
  // The page shows one compact selector instead of seven buttons.
  static const int minimumTripDays = 1;
  static const int maximumTripDays = 7;

  int? selectedDurationDays;

  String get _selectedDurationLabel {
    final int? days = selectedDurationDays;
    if (days == null) {
      return 'Select trip duration';
    }
    return '$days ${days == 1 ? 'Day' : 'Days'}';
  }

  // ============================================================
  // PENANG AREA SELECTION (DATA-DRIVEN)
  // ============================================================

  List<Map<String, dynamic>> availableDestinationAreas = [];
  final Set<String> selectedDestinationAreas = {};
  bool isLoadingDestinationAreas = false;
  String? destinationAreaLoadError;

  bool get _isPenangDestination {
    final String normalizedState =
    (selectedState ?? '').trim().toLowerCase();
    final String normalizedDestination =
    (selectedDestination ?? '').trim().toLowerCase();

    return normalizedState == 'penang' ||
        normalizedState == 'pulau pinang' ||
        normalizedDestination.contains('penang') ||
        normalizedDestination.contains('pulau pinang');
  }

  // Empty selection = AI chooses the Penang areas.
  bool get _aiChoosesAreas => selectedDestinationAreas.isEmpty;

  // ============================================================
  // FOOD PREFERENCE
  // ============================================================

  final List<String> foodPreferences = [
    'No Restriction',
    'Halal Only',
    'Prefer Halal',
  ];

  String selectedFoodPreference = 'No Restriction';

  // ============================================================
  // DAY PLANNING STYLE
  // ============================================================

  final List<String> dayPlanningStyles = [
    'AI Decide',
    'Theme Each Day',
    'Mix Interests',
  ];

  String selectedDayPlanningStyle = 'AI Decide';

  // ============================================================
  // START DATE
  // ============================================================

  DateTime? selectedStartDate;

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
  // TRANSPORT PREFERENCE
  // ============================================================

  final List<String> transportPreferences = [
    'Smart / Recommended',
    'Prefer Public Transport',
    'Prefer Walking',
    'Prefer Driving',
    'Lowest Cost',
  ];

  String selectedTransportPreference = 'Smart / Recommended';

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
      if (!mounted) {
        return;
      }

      setState(() {
        showDestinationSuggestions =
            destinationFocusNode.hasFocus &&
                destinationController.text.trim().length >= 2;
      });
    });

    // Do not block the UI. The fallback parent categories are already
    // visible; this only refreshes them from Supabase.
    _loadInterestCategories();
  }

  // ============================================================
  // LOAD INTEREST CATEGORIES FROM SUPABASE
  // ============================================================

  Future<void> _loadInterestCategories() async {
    if (isRefreshingInterests) {
      return;
    }

    if (mounted) {
      setState(() {
        isRefreshingInterests = true;
        interestLoadError = null;
      });
    }

    try {
      debugPrint('START loading parent interest categories...');

      final response = await supabase
          .from('interest_categories')
          .select(
        'id, name, code, icon_name, parent_category_id, is_active',
      )
          .eq('is_active', true)
          .filter(
        'parent_category_id',
        'is',
        null,
      )
          .order('id', ascending: true)
          .timeout(
        const Duration(seconds: 5),
      );

      final rows =
      List<Map<String, dynamic>>.from(response);

      final loaded = rows
          .map(
            (row) => row['name']?.toString().trim() ?? '',
      )
          .where((name) => name.isNotEmpty)
          .toList();

      debugPrint('PARENT INTERESTS = $loaded');

      if (!mounted) {
        return;
      }

      if (loaded.isNotEmpty) {
        setState(() {
          interests = loaded;
          interestLoadError = null;
        });
      } else {
        setState(() {
          interestLoadError =
          'No active parent interest categories were returned.';
        });
      }
    } on TimeoutException catch (_) {
      debugPrint(
        'Interest category loading timed out after 5 seconds. '
            'Using local fallback categories.',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        interestLoadError =
        'Could not refresh interests. Using cached categories.';
      });
    } catch (e, stackTrace) {
      debugPrint('LOAD INTEREST CATEGORIES ERROR = $e');
      debugPrint('STACK TRACE = $stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        interestLoadError =
        'Could not refresh interests. Using cached categories.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isRefreshingInterests = false;
        });
      }
    }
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
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,

      body: SafeArea(
        bottom: false,

        child: Column(
          children: [
            Expanded(
              child:
              SingleChildScrollView(
                physics:
                const BouncingScrollPhysics(),

                child: Column(
                  children: [
                    _buildHeader(),

                    // Only card moves upward.
                    Transform.translate(
                      offset:
                      const Offset(
                        0,
                        -115,
                      ),

                      child:
                      _buildPreferenceCard(),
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
      width:
      double.infinity,

      height:
      385,

      child: Stack(
        clipBehavior:
        Clip.none,

        children: [
          // ======================================================
          // TIGER + BACKGROUND
          // ======================================================

          Positioned.fill(
            child: Image.asset(
              'assets/images/itenerary_tiger.png',

              fit:
              BoxFit.cover,

              alignment:
              Alignment.center,
            ),
          ),

          // ======================================================
          // BACK
          // ======================================================

          Positioned(
            left:
            20,

            top:
            18,

            child:
            _buildBackButton(),
          ),

          // ======================================================
          // STEP
          // ======================================================

          Positioned(
            right:
            20,

            top:
            18,

            child:
            _buildStepIndicator(),
          ),

          // ======================================================
          // TITLE
          // ======================================================

          const Positioned(
            left:
            28,

            top:
            125,

            child: Text(
              'Create New Trip',

              style:
              TextStyle(
                fontSize:
                29,

                height:
                1,

                fontWeight:
                FontWeight.w900,

                letterSpacing:
                -0.7,

                color:
                darkBlue,
              ),
            ),
          ),

          // ======================================================
          // SUBTITLE
          // ======================================================

          const Positioned(
            left:
            29,

            top:
            169,

            child: Text(
              'Tell us your travel preferences',

              style:
              TextStyle(
                fontSize:
                15,

                fontWeight:
                FontWeight.w500,

                color:
                textGrey,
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
      color:
      Colors.white,

      elevation:
      3,

      shadowColor:
      Colors.black.withOpacity(
        0.12,
      ),

      shape:
      const CircleBorder(),

      child: InkWell(
        customBorder:
        const CircleBorder(),

        onTap: () {
          Navigator.maybePop(
            context,
          );
        },

        child:
        const SizedBox(
          width:
          48,

          height:
          48,

          child: Icon(
            Icons
                .arrow_back_rounded,

            color:
            darkBlue,

            size:
            27,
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
      crossAxisAlignment:
      CrossAxisAlignment.end,

      children: [
        Container(
          height:
          42,

          padding:
          const EdgeInsets.symmetric(
            horizontal:
            14,
          ),

          decoration:
          BoxDecoration(
            color:
            Colors.white.withOpacity(
              0.96,
            ),

            borderRadius:
            BorderRadius.circular(
              24,
            ),

            border:
            Border.all(
              color:
              const Color(
                0xFFE4EAF3,
              ),
            ),
          ),

          child:
          const Row(
            mainAxisSize:
            MainAxisSize.min,

            children: [
              Text(
                '✨',

                style:
                TextStyle(
                  fontSize:
                  15,
                ),
              ),

              SizedBox(
                width:
                6,
              ),

              Text(
                'Step 1 of 2',

                style:
                TextStyle(
                  color:
                  primaryBlue,

                  fontSize:
                  13,

                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(
          height:
          10,
        ),

        const Row(
          mainAxisSize:
          MainAxisSize.min,

          children: [
            _ProgressSegment(
              active:
              true,
            ),

            SizedBox(
              width:
              4,
            ),

            _ProgressSegment(
              active:
              true,
            ),

            SizedBox(
              width:
              4,
            ),

            _ProgressSegment(
              active:
              false,
            ),

            SizedBox(
              width:
              4,
            ),

            _ProgressSegment(
              active:
              false,
            ),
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
      width:
      double.infinity,

      margin:
      const EdgeInsets.symmetric(
        horizontal:
        18,
      ),

      padding:
      const EdgeInsets.fromLTRB(
        18,
        20,
        18,
        18,
      ),

      decoration:
      BoxDecoration(
        color:
        Colors.white,

        borderRadius:
        BorderRadius.circular(
          27,
        ),

        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.08,
            ),

            blurRadius:
            20,

            offset:
            const Offset(
              0,
              5,
            ),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          // ======================================================
          // DESTINATION
          // ======================================================

          _sectionHeader(
            number:
            '1.',

            title:
            'Destination',

            icon:
            Icons.location_on_rounded,

            iconColor:
            const Color(
              0xFFFF4F85,
            ),

            backgroundColor:
            const Color(
              0xFFFFE7EF,
            ),
          ),

          const SizedBox(
            height:
            13,
          ),

          _buildDestinationSearch(),

          if (showDestinationSuggestions)
            _buildDestinationSuggestions(),

          if (selectedDestination !=
              null) ...[
            const SizedBox(
              height:
              10,
            ),

            _buildSelectedDestination(),
          ],

          if (_isPenangDestination) ...[
            _divider(),

            _sectionHeader(
              number: '2.',
              title: 'Areas You Want to Explore',
              icon: Icons.map_rounded,
              iconColor: const Color(0xFF1478F2),
              backgroundColor: const Color(0xFFE3F0FF),
            ),

            const SizedBox(height: 13),

            _buildDestinationAreaSelector(),
          ],

          _divider(),

          // ======================================================
          // INTERESTS
          // ======================================================

          _sectionHeader(
            number:
            _isPenangDestination ? '3.' : '2.',

            title:
            'Interests',

            icon:
            Icons.favorite_rounded,

            iconColor:
            const Color(
              0xFF8656F5,
            ),

            backgroundColor:
            const Color(
              0xFFF0E9FF,
            ),
          ),

          const SizedBox(
            height:
            13,
          ),

          _buildInterestGrid(),

          if (selectedInterests.any(
                (value) => value.trim().toLowerCase() == 'food',
          )) ...[
            const SizedBox(height: 14),
            _buildFoodPreference(),
          ],

          _divider(),

          // ======================================================
          // BUDGET
          // ======================================================

          _sectionHeader(
            number:
            _isPenangDestination ? '4.' : '3.',

            title:
            'Enter Budget Range (RM)',

            icon:
            Icons.account_balance_wallet_rounded,

            iconColor:
            const Color(
              0xFF25B83B,
            ),

            backgroundColor:
            const Color(
              0xFFE5F8E5,
            ),
          ),

          const SizedBox(
            height:
            15,
          ),

          _buildBudget(),

          _divider(),

          // ======================================================
          // DURATION
          // ======================================================

          _sectionHeader(
            number:
            _isPenangDestination ? '5.' : '4.',

            title:
            'Trip Duration',

            icon:
            Icons.calendar_month_rounded,

            iconColor:
            const Color(
              0xFF1676F3,
            ),

            backgroundColor:
            const Color(
              0xFFE3F0FF,
            ),
          ),

          const SizedBox(
            height:
            13,
          ),

          _buildDuration(),

          _divider(),

          // ======================================================
          // START DATE
          // ======================================================

          _sectionHeader(
            number:
            _isPenangDestination ? '6.' : '5.',

            title:
            'Trip Start Date',

            icon:
            Icons.event_available_rounded,

            iconColor:
            const Color(
              0xFF13A67A,
            ),

            backgroundColor:
            const Color(
              0xFFE6F8F2,
            ),
          ),

          const SizedBox(
            height:
            13,
          ),

          _buildStartDatePicker(),

          _divider(),

          // ======================================================
          // DAY PLANNING STYLE
          // ======================================================

          _sectionHeader(
            number: _isPenangDestination ? '7.' : '6.',
            title: 'Day Planning Style',
            icon: Icons.auto_awesome_rounded,
            iconColor: const Color(0xFF8656F5),
            backgroundColor: const Color(0xFFF0E9FF),
          ),

          const SizedBox(height: 13),

          _buildDayPlanningStyle(),

          const SizedBox(height: 8),

          const Text(
            'Food is mixed naturally across the trip and does not take up a separate theme day.',
            style: TextStyle(
              color: textGrey,
              fontSize: 9.8,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),

          _divider(),

          // ======================================================
          // TRAVEL STYLE
          // ======================================================

          _sectionHeader(
            number:
            _isPenangDestination ? '8.' : '7.',

            title:
            'Travel Style',

            icon:
            Icons.group_rounded,

            iconColor:
            const Color(
              0xFFFF9B13,
            ),

            backgroundColor:
            const Color(
              0xFFFFF0D9,
            ),
          ),

          const SizedBox(
            height:
            13,
          ),

          _buildTravelStyle(),

          _divider(),

          // ======================================================
          // TRANSPORT PREFERENCE
          // ======================================================

          _sectionHeader(
            number: _isPenangDestination ? '9.' : '8.',
            title: 'Transport Preference',
            icon: Icons.directions_transit_rounded,
            iconColor: const Color(0xFF0D8FCE),
            backgroundColor: const Color(0xFFE8F7FF),
          ),

          const SizedBox(height: 13),

          _buildTransportPreference(),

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
          width:
          38,

          height:
          38,

          decoration:
          BoxDecoration(
            color:
            backgroundColor,

            borderRadius:
            BorderRadius.circular(
              12,
            ),
          ),

          child: Icon(
            icon,

            color:
            iconColor,

            size:
            22,
          ),
        ),

        const SizedBox(
          width:
          11,
        ),

        Expanded(
          child: Text(
            '$number $title',

            style:
            const TextStyle(
              color:
              darkBlue,

              fontSize:
              16,

              fontWeight:
              FontWeight.w800,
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
      height:
      55,

      decoration:
      BoxDecoration(
        color:
        Colors.white,

        borderRadius:
        BorderRadius.circular(
          17,
        ),

        border:
        Border.all(
          color:
          destinationFocusNode.hasFocus
              ? primaryBlue
              : lightBorder,

          width:
          destinationFocusNode.hasFocus
              ? 1.4
              : 1,
        ),
      ),

      child: TextField(
        controller:
        destinationController,

        focusNode:
        destinationFocusNode,

        textInputAction:
        TextInputAction.search,

        textAlignVertical:
        TextAlignVertical.center,

        onChanged:
        _onDestinationChanged,

        style:
        const TextStyle(
          color:
          Color(
            0xFF222735,
          ),

          fontSize:
          14,

          fontWeight:
          FontWeight.w500,
        ),

        decoration:
        InputDecoration(
          border:
          InputBorder.none,

          hintText:
          'Search state or city...',

          hintStyle:
          const TextStyle(
            color:
            Color(
              0xFF8A93AA,
            ),

            fontSize:
            14,
          ),

          prefixIcon:
          const Icon(
            Icons.search_rounded,

            color:
            Color(
              0xFF8291B2,
            ),

            size:
            25,
          ),

          suffixIcon:
          destinationController
              .text
              .isNotEmpty
              ? IconButton(
            onPressed:
            _removeDestination,

            icon:
            const Icon(
              Icons
                  .close_rounded,

              color:
              Color(
                0xFF313849,
              ),

              size:
              21,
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

  void _onDestinationChanged(
      String value,
      ) {
    final String query =
    value.trim();

    _destinationSearchRequestId++;

    setState(() {
      selectedDestination =
      null;

      selectedCity =
      null;

      selectedState =
      null;

      selectedLatitude =
      null;

      selectedLongitude =
      null;

      destinationSearchError =
      null;
    });

    _searchDebounce?.cancel();

    if (query.length < 2) {
      setState(() {
        destinationSuggestions =
        [];

        showDestinationSuggestions =
        false;

        isSearchingDestination =
        false;
      });

      return;
    }

    setState(() {
      showDestinationSuggestions =
      true;

      isSearchingDestination =
      true;
    });

    _searchDebounce =
        Timer(
          const Duration(
            milliseconds:
            550,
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
    value
        .trim()
        .toLowerCase();

    const Map<String, String>
    replacements = {
      'pulau pinang':
      'Penang',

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
  // DESTINATION API SEARCH
  //
  // Current destination search still uses Nominatim.
  // It now ALSO stores lat/lng because the planner needs them
  // for Geoapify Places + Routing.
  // ============================================================

  Future<void> _searchMalaysiaLocations(
      String query,
      ) async {
    final String cleanQuery =
    query.trim();

    if (cleanQuery.length < 2) {
      return;
    }

    final int requestId =
    ++_destinationSearchRequestId;

    final String cacheKey =
    cleanQuery.toLowerCase();

    final List<Map<String, dynamic>>? cached =
    _destinationSearchCache[cacheKey];

    if (cached != null) {
      if (!mounted ||
          requestId != _destinationSearchRequestId) {
        return;
      }

      setState(() {
        destinationSuggestions =
            cached
                .map(
                  (item) =>
              Map<String, dynamic>.from(
                item,
              ),
            )
                .toList();

        destinationSearchError =
        null;

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });

      return;
    }

    if (_geoapifyApiKey.isEmpty) {
      if (!mounted ||
          requestId != _destinationSearchRequestId) {
        return;
      }

      setState(() {
        destinationSuggestions =
        [];

        destinationSearchError =
        'Geoapify API key is missing from .env.';

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });

      debugPrint(
        'DESTINATION SEARCH ERROR = GEOAPIFY_API_KEY missing from .env',
      );

      return;
    }

    try {
      final Uri uri =
      Uri.https(
        'api.geoapify.com',
        '/v1/geocode/autocomplete',
        {
          'text':
          cleanQuery,

          // Includes cities, towns and administrative localities.
          'type':
          'locality',

          // Malaysia only.
          'filter':
          'countrycode:my',

          'lang':
          'en',

          'limit':
          '10',

          'format':
          'json',

          'apiKey':
          _geoapifyApiKey,
        },
      );

      final http.Response response =
      await http
          .get(
        uri,
        headers: {
          'Accept':
          'application/json',
        },
      ).timeout(
        const Duration(
          seconds:
          10,
        ),
      );

      debugPrint(
        'GEOAPIFY DESTINATION STATUS = ${response.statusCode}',
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Destination search failed (${response.statusCode}).',
        );
      }

      final dynamic decoded =
      jsonDecode(
        response.body,
      );

      if (decoded is! Map<String, dynamic>) {
        throw Exception(
          'Invalid destination response.',
        );
      }

      final dynamic rawResults =
      decoded['results'];

      if (rawResults is! List) {
        throw Exception(
          'Invalid destination results.',
        );
      }

      final Map<String, Map<String, dynamic>>
      unique = {};

      for (final dynamic raw
      in rawResults) {
        if (raw is! Map) {
          continue;
        }

        final Map<String, dynamic> result =
        Map<String, dynamic>.from(
          raw,
        );

        final String countryCode =
            result['country_code']
                ?.toString()
                .trim()
                .toLowerCase() ??
                '';

        if (countryCode.isNotEmpty &&
            countryCode != 'my') {
          continue;
        }

        final double? latitude =
        _toNullableDouble(
          result['lat'],
        );

        final double? longitude =
        _toNullableDouble(
          result['lon'],
        );

        if (latitude == null ||
            longitude == null) {
          continue;
        }

        final String resultType =
            result['result_type']
                ?.toString()
                .trim()
                .toLowerCase() ??
                '';

        String city =
        (
            result['city'] ??
                result['town'] ??
                result['municipality'] ??
                result['village'] ??
                ''
        )
            .toString()
            .trim();

        String state =
        (
            result['state'] ??
                ''
        )
            .toString()
            .trim();

        String name =
        (
            result['name'] ??
                ''
        )
            .toString()
            .trim();

        city =
            _normalizeMalaysiaName(
              city,
            );

        state =
            _normalizeMalaysiaName(
              state,
            );

        name =
            _normalizeMalaysiaName(
              name,
            );

        final bool isState =
            resultType == 'state' ||
                (
                    city.isEmpty &&
                        state.isNotEmpty &&
                        (
                            name.isEmpty ||
                                name.toLowerCase() ==
                                    state.toLowerCase()
                        )
                );

        final bool isCity =
            city.isNotEmpty &&
                !isState;

        String display =
            '';

        String type =
            'Location';

        if (isCity) {
          if (state.isNotEmpty &&
              city.toLowerCase() !=
                  state.toLowerCase()) {
            display =
            '$city, $state';
          } else {
            display =
            '$city, Malaysia';
          }

          type =
          'City';
        } else if (state.isNotEmpty) {
          display =
          '$state, Malaysia';

          type =
          'State';
        } else if (name.isNotEmpty) {
          display =
          '$name, Malaysia';

          type =
          'Location';
        } else {
          continue;
        }

        final String key =
        '$type|$display'
            .toLowerCase();

        unique[key] = {
          'display':
          display,

          'city':
          isCity
              ? city
              : '',

          'state':
          state,

          'type':
          type,

          'latitude':
          latitude,

          'longitude':
          longitude,

          'geoapify_place_id':
          result['place_id']
              ?.toString(),

          'formatted':
          result['formatted']
              ?.toString(),
        };
      }

      if (!mounted ||
          requestId != _destinationSearchRequestId) {
        return;
      }

      final List<Map<String, dynamic>> suggestions =
      unique.values.toList();

      _destinationSearchCache[cacheKey] =
          suggestions
              .map(
                (item) =>
            Map<String, dynamic>.from(
              item,
            ),
          )
              .toList();

      setState(() {
        destinationSuggestions =
            suggestions;

        destinationSearchError =
        null;

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });
    } on TimeoutException catch (_) {
      if (!mounted ||
          requestId != _destinationSearchRequestId) {
        return;
      }

      setState(() {
        destinationSuggestions =
        [];

        destinationSearchError =
        'Destination search timed out. Please try again.';

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });

      debugPrint(
        'DESTINATION SEARCH ERROR = timeout',
      );
    } catch (e) {
      if (!mounted ||
          requestId != _destinationSearchRequestId) {
        return;
      }

      setState(() {
        destinationSuggestions =
        [];

        destinationSearchError =
        'Unable to search destinations right now. Please try again.';

        isSearchingDestination =
        false;

        showDestinationSuggestions =
        true;
      });

      debugPrint(
        'DESTINATION SEARCH ERROR = $e',
      );
    }
  }

  // ============================================================
  // DESTINATION SUGGESTION LIST
  // ============================================================

  Widget _buildDestinationSuggestions() {
    return Container(
      margin:
      const EdgeInsets.only(
        top:
        7,
      ),

      constraints:
      const BoxConstraints(
        maxHeight:
        270,
      ),

      decoration:
      BoxDecoration(
        color:
        Colors.white,

        borderRadius:
        BorderRadius.circular(
          15,
        ),

        border:
        Border.all(
          color:
          lightBorder,
        ),

        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.05,
            ),

            blurRadius:
            12,

            offset:
            const Offset(
              0,
              4,
            ),
          ),
        ],
      ),

      child:
      isSearchingDestination
          ? const Padding(
        padding:
        EdgeInsets.all(
          16,
        ),

        child: Row(
          children: [
            SizedBox(
              width:
              19,

              height:
              19,

              child:
              CircularProgressIndicator(
                strokeWidth:
                2,
              ),
            ),

            SizedBox(
              width:
              10,
            ),

            Text(
              'Searching Malaysia...',

              style:
              TextStyle(
                color:
                textGrey,

                fontSize:
                12,
              ),
            ),
          ],
        ),
      )
          : destinationSuggestions
          .isEmpty
          ? Padding(
        padding:
        const EdgeInsets.all(
          15,
        ),

        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Icon(
              destinationSearchError != null
                  ? Icons.error_outline_rounded
                  : Icons.location_off_outlined,

              color:
              destinationSearchError != null
                  ? const Color(0xFFD94040)
                  : textGrey,

              size:
              20,
            ),

            const SizedBox(
              width:
              9,
            ),

            Expanded(
              child: Text(
                destinationSearchError ??
                    'No destination found.',

                style:
                TextStyle(
                  color:
                  destinationSearchError != null
                      ? const Color(0xFFD94040)
                      : textGrey,

                  fontSize:
                  12,
                ),
              ),
            ),
          ],
        ),
      )
          : ListView.separated(
        shrinkWrap:
        true,

        padding:
        EdgeInsets.zero,

        itemCount:
        destinationSuggestions
            .length,

        separatorBuilder:
            (
            context,
            index,
            ) =>
        const Divider(
          height:
          1,

          color:
          Color(
            0xFFF0F2F6,
          ),
        ),

        itemBuilder:
            (
            context,
            index,
            ) {
          final Map<
              String,
              dynamic>
          item =
          destinationSuggestions[
          index];

          final String
          display =
              item['display']
                  ?.toString() ??
                  '';

          final String
          type =
              item['type']
                  ?.toString() ??
                  'Location';

          return InkWell(
            onTap:
                () {
              _selectDestination(
                item,
              );
            },

            child:
            Padding(
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                13,

                vertical:
                11,
              ),

              child:
              Row(
                children: [
                  Container(
                    width:
                    36,

                    height:
                    36,

                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFEEF6FF,
                      ),

                      borderRadius:
                      BorderRadius.circular(
                        11,
                      ),
                    ),

                    child:
                    Icon(
                      type ==
                          'City'
                          ? Icons
                          .location_city_rounded
                          : Icons
                          .map_outlined,

                      color:
                      primaryBlue,

                      size:
                      20,
                    ),
                  ),

                  const SizedBox(
                    width:
                    10,
                  ),

                  Expanded(
                    child:
                    Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [
                        Text(
                          display,

                          maxLines:
                          1,

                          overflow:
                          TextOverflow.ellipsis,

                          style:
                          const TextStyle(
                            color:
                            darkBlue,

                            fontSize:
                            13,

                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),

                        const SizedBox(
                          height:
                          3,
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

                    color:
                    Color(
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
          item['display']
              ?.toString();

      selectedCity =
          item['city']
              ?.toString();

      selectedState =
          item['state']
              ?.toString();

      selectedLatitude =
          _toNullableDouble(
            item['latitude'],
          );

      selectedLongitude =
          _toNullableDouble(
            item['longitude'],
          );

      destinationController.text =
          selectedDestination ??
              '';

      destinationSuggestions =
      [];

      destinationSearchError =
      null;

      showDestinationSuggestions =
      false;
    });

    destinationFocusNode
        .unfocus();

    selectedDestinationAreas.clear();
    availableDestinationAreas = [];
    destinationAreaLoadError = null;

    if (_isPenangDestination) {
      _loadDestinationAreas();
    }

    debugPrint(
      'DESTINATION = $selectedDestination',
    );

    debugPrint(
      'CITY = $selectedCity',
    );

    debugPrint(
      'STATE = $selectedState',
    );

    debugPrint(
      'LAT = $selectedLatitude',
    );

    debugPrint(
      'LNG = $selectedLongitude',
    );
  }

  // ============================================================
  // REMOVE DESTINATION
  // ============================================================

  void _removeDestination() {
    _searchDebounce?.cancel();
    _destinationSearchRequestId++;

    setState(() {
      selectedDestination =
      null;

      selectedCity =
      null;

      selectedState =
      null;

      selectedLatitude =
      null;

      selectedLongitude =
      null;

      destinationController
          .clear();

      destinationSuggestions =
      [];

      destinationSearchError =
      null;

      isSearchingDestination =
      false;

      showDestinationSuggestions =
      false;

      availableDestinationAreas = [];
      selectedDestinationAreas.clear();
      destinationAreaLoadError = null;
      isLoadingDestinationAreas = false;
    });

    destinationFocusNode
        .unfocus();
  }

  // ============================================================
  // SELECTED DESTINATION CHIP
  // ============================================================

  Widget _buildSelectedDestination() {
    return Align(
      alignment:
      Alignment.centerLeft,

      child: Container(
        padding:
        const EdgeInsets.fromLTRB(
          8,
          6,
          9,
          6,
        ),

        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFF1F6FF,
          ),

          borderRadius:
          BorderRadius.circular(
            20,
          ),
        ),

        child: Row(
          mainAxisSize:
          MainAxisSize.min,

          children: [
            const CircleAvatar(
              radius:
              14,

              backgroundColor:
              Color(
                0xFFDCEAFF,
              ),

              child:
              Icon(
                Icons
                    .location_city_rounded,

                color:
                primaryBlue,

                size:
                16,
              ),
            ),

            const SizedBox(
              width:
              7,
            ),

            Flexible(
              child: Text(
                selectedDestination ??
                    '',

                style:
                const TextStyle(
                  color:
                  Color(
                    0xFF4271D1,
                  ),

                  fontSize:
                  11.5,

                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(
              width:
              6,
            ),

            GestureDetector(
              onTap:
              _removeDestination,

              child:
              const Icon(
                Icons
                    .close_rounded,

                size:
                18,

                color:
                Color(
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final double width =
                (constraints.maxWidth - 16) / 3;

            return Wrap(
              spacing: 8,
              runSpacing: 9,
              children: interests.map((interest) {
                final bool selected =
                selectedInterests.contains(interest);

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (selected) {
                        selectedInterests.remove(interest);
                      } else {
                        selectedInterests.add(interest);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: width,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFF8F4FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF8B5CF6)
                            : lightBorder,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (selected) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 16,
                            color: Color(0xFF7B51F5),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            interest,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? const Color(0xFF7B51F5)
                                  : const Color(0xFF445172),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),

        if (isRefreshingInterests) ...[
          const SizedBox(height: 8),
          const Row(
            children: [
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.5),
              ),
              SizedBox(width: 6),
              Text(
                'Refreshing interests...',
                style: TextStyle(
                  color: textGrey,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ] else if (interestLoadError != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 13,
                color: textGrey,
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  'Using cached categories.',
                  style: TextStyle(
                    color: textGrey,
                    fontSize: 9.5,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _loadInterestCategories,
                child: const Text(
                  'Retry',
                  style: TextStyle(
                    color: primaryBlue,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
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
              child:
              _budgetBox(
                title:
                'Min',

                amount:
                budgetRange.start,
              ),
            ),

            const Padding(
              padding:
              EdgeInsets.symmetric(
                horizontal:
                10,
              ),

              child:
              Text(
                '–',

                style:
                TextStyle(
                  color:
                  textGrey,

                  fontSize:
                  18,

                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),

            Expanded(
              child:
              _budgetBox(
                title:
                'Max',

                amount:
                budgetRange.end,
              ),
            ),
          ],
        ),

        const SizedBox(
          height:
          8,
        ),

        SliderTheme(
          data:
          SliderTheme.of(
            context,
          ).copyWith(
            trackHeight:
            5,

            activeTrackColor:
            const Color(
              0xFF21B83C,
            ),

            inactiveTrackColor:
            const Color(
              0xFFE5ECE7,
            ),

            thumbColor:
            Colors.white,

            overlayColor:
            const Color(
              0x3321B83C,
            ),

            rangeThumbShape:
            const RoundRangeSliderThumbShape(
              enabledThumbRadius:
              11,

              elevation:
              4,
            ),

            showValueIndicator:
            ShowValueIndicator.always,

            valueIndicatorColor:
            darkBlue,
          ),

          child:
          RangeSlider(
            values:
            budgetRange,

            min:
            minimumBudget,

            max:
            maximumBudget,

            divisions:
            100,

            labels:
            RangeLabels(
              'RM ${budgetRange.start.round()}',

              'RM ${budgetRange.end.round()}',
            ),

            onChanged:
                (
                RangeValues value,
                ) {
              setState(() {
                budgetRange =
                    value;
              });
            },
          ),
        ),

        const Padding(
          padding:
          EdgeInsets.symmetric(
            horizontal:
            12,
          ),

          child:
          Row(
            mainAxisAlignment:
            MainAxisAlignment.spaceBetween,

            children: [
              Text(
                'RM 0',

                style:
                TextStyle(
                  color:
                  textGrey,

                  fontSize:
                  10,
                ),
              ),

              Text(
                'RM 5,000',

                style:
                TextStyle(
                  color:
                  textGrey,

                  fontSize:
                  10,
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
      height:
      49,

      padding:
      const EdgeInsets.symmetric(
        horizontal:
        12,
      ),

      decoration:
      BoxDecoration(
        color:
        Colors.white,

        borderRadius:
        BorderRadius.circular(
          17,
        ),

        border:
        Border.all(
          color:
          lightBorder,
        ),
      ),

      child: Row(
        children: [
          Text(
            title,

            style:
            const TextStyle(
              color:
              Color(
                0xFF7554E8,
              ),

              fontSize:
              12,

              fontWeight:
              FontWeight.w700,
            ),
          ),

          const SizedBox(
            width:
            10,
          ),

          Container(
            width:
            1,

            height:
            21,

            color:
            lightBorder,
          ),

          const SizedBox(
            width:
            10,
          ),

          const Text(
            'RM',

            style:
            TextStyle(
              color:
              textGrey,

              fontSize:
              11,
            ),
          ),

          const SizedBox(
            width:
            5,
          ),

          Expanded(
            child:
            Text(
              amount
                  .round()
                  .toString(),

              style:
              const TextStyle(
                color:
                darkBlue,

                fontSize:
                12,

                fontWeight:
                FontWeight.w700,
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
    final bool hasSelection = selectedDurationDays != null;

    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: _showDurationPicker,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: hasSelection
              ? const Color(0xFFF2F7FF)
              : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: hasSelection ? primaryBlue : lightBorder,
            width: hasSelection ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                size: 18,
                color: primaryBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedDurationLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hasSelection
                          ? darkBlue
                          : const Color(0xFF425071),
                    ),
                  ),
                  if (!hasSelection) ...[
                    const SizedBox(height: 2),
                    const Text(
                      'Choose the exact number of days',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: textGrey,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: Color(0xFF7180A2),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDurationPicker() async {
    FocusScope.of(context).unfocus();

    final int? result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.only(top: 80),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDE3EC),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Trip Duration',
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Choose the exact number of days for this trip.',
                  style: TextStyle(
                    color: textGrey,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: List.generate(
                        maximumTripDays - minimumTripDays + 1,
                            (index) {
                          final int days = minimumTripDays + index;
                          final bool selected = selectedDurationDays == days;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => Navigator.of(sheetContext).pop(days),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? const Color(0xFFF2F7FF)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? primaryBlue
                                        : lightBorder,
                                    width: selected ? 1.4 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? const Color(0xFFE4F0FF)
                                            : const Color(0xFFF6F8FC),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Text(
                                        '$days',
                                        style: TextStyle(
                                          color: selected
                                              ? primaryBlue
                                              : darkBlue,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        '$days ${days == 1 ? 'Day' : 'Days'}',
                                        style: TextStyle(
                                          color: selected
                                              ? darkBlue
                                              : const Color(0xFF425071),
                                          fontSize: 13,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (selected)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: primaryBlue,
                                        size: 21,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) {
      return;
    }

    setState(() {
      selectedDurationDays = result;
    });
  }

  // ============================================================
  // START DATE
  // ============================================================

  Widget _buildStartDatePicker() {
    final String label =
    selectedStartDate == null
        ? 'Select when your trip starts'
        : _displayDate(
      selectedStartDate!,
    );

    return InkWell(
      onTap:
      _pickStartDate,

      borderRadius:
      BorderRadius.circular(
        15,
      ),

      child: Container(
        width:
        double.infinity,

        height:
        52,

        padding:
        const EdgeInsets.symmetric(
          horizontal:
          14,
        ),

        decoration:
        BoxDecoration(
          color:
          Colors.white,

          borderRadius:
          BorderRadius.circular(
            15,
          ),

          border:
          Border.all(
            color:
            selectedStartDate == null
                ? lightBorder
                : const Color(
              0xFF13A67A,
            ),

            width:
            selectedStartDate == null
                ? 1
                : 1.4,
          ),
        ),

        child: Row(
          children: [
            Icon(
              Icons.event_rounded,

              color:
              selectedStartDate == null
                  ? const Color(
                0xFF91A0BA,
              )
                  : const Color(
                0xFF13A67A,
              ),

              size:
              21,
            ),

            const SizedBox(
              width:
              10,
            ),

            Expanded(
              child: Text(
                label,

                style:
                TextStyle(
                  color:
                  selectedStartDate == null
                      ? const Color(
                    0xFF8A93AA,
                  )
                      : darkBlue,

                  fontSize:
                  12.5,

                  fontWeight:
                  selectedStartDate == null
                      ? FontWeight.w500
                      : FontWeight.w700,
                ),
              ),
            ),

            const Icon(
              Icons.chevron_right_rounded,

              color:
              Color(
                0xFFA5B1C5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickStartDate() async {
    FocusScope.of(
      context,
    ).unfocus();

    final DateTime now =
    DateTime.now();

    final DateTime today =
    DateTime(
      now.year,
      now.month,
      now.day,
    );

    final DateTime initialDate =
    selectedStartDate != null &&
        !selectedStartDate!.isBefore(
          today,
        )
        ? selectedStartDate!
        : today;

    final DateTime? picked =
    await showDatePicker(
      context:
      context,

      initialDate:
      initialDate,

      firstDate:
      today,

      lastDate:
      today.add(
        const Duration(
          days:
          365,
        ),
      ),

      helpText:
      'Select Trip Start Date',

      cancelText:
      'Cancel',

      confirmText:
      'Select',
    );

    if (picked == null ||
        !mounted) {
      return;
    }

    setState(() {
      selectedStartDate =
          DateTime(
            picked.year,
            picked.month,
            picked.day,
          );
    });
  }

  // ============================================================
  // TRAVEL STYLE
  // ============================================================

  Widget _buildTravelStyle() {
    return Row(
      children:
      travelStyles.map(
            (
            value,
            ) {
          final bool selected =
              selectedTravelStyle ==
                  value;

          return Expanded(
            child:
            Padding(
              padding:
              const EdgeInsets.symmetric(
                horizontal:
                3,
              ),

              child:
              GestureDetector(
                onTap:
                    () {
                  setState(() {
                    selectedTravelStyle =
                        value;
                  });
                },

                child:
                AnimatedContainer(
                  duration:
                  const Duration(
                    milliseconds:
                    150,
                  ),

                  height:
                  42,

                  alignment:
                  Alignment.center,

                  decoration:
                  BoxDecoration(
                    color:
                    selected
                        ? const Color(
                      0xFFFFFAF4,
                    )
                        : Colors.white,

                    borderRadius:
                    BorderRadius.circular(
                      13,
                    ),

                    border:
                    Border.all(
                      color:
                      selected
                          ? const Color(
                        0xFFFF9A3C,
                      )
                          : lightBorder,

                      width:
                      selected
                          ? 1.5
                          : 1,
                    ),
                  ),

                  child:
                  Text(
                    value,

                    style:
                    TextStyle(
                      fontSize:
                      10.5,

                      fontWeight:
                      selected
                          ? FontWeight.w700
                          : FontWeight.w500,

                      color:
                      selected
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
  // PENANG AREA OPTIONS FROM SUPABASE
  // ============================================================

  Future<void> _loadDestinationAreas() async {
    if (!_isPenangDestination || isLoadingDestinationAreas) {
      return;
    }

    if (mounted) {
      setState(() {
        isLoadingDestinationAreas = true;
        destinationAreaLoadError = null;
      });
    }

    try {
      final dynamic response = await supabase
          .from('places')
          .select('area_name')
          .eq('is_active', true)
          .eq('routing_enabled', true)
          .ilike('state', 'Penang')
          .not('area_name', 'is', null);

      final List<Map<String, dynamic>> rows =
      List<Map<String, dynamic>>.from(response);

      final Map<String, int> counts = {};

      for (final row in rows) {
        final String area =
            row['area_name']?.toString().trim() ?? '';
        if (area.isEmpty) {
          continue;
        }
        counts[area] = (counts[area] ?? 0) + 1;
      }

      final List<Map<String, dynamic>> options = counts.entries
          .map((entry) => {
        'area_name': entry.key,
        'place_count': entry.value,
      })
          .toList()
        ..sort((a, b) {
          final int countCompare =
          (b['place_count'] as int).compareTo(a['place_count'] as int);
          if (countCompare != 0) {
            return countCompare;
          }
          return a['area_name']
              .toString()
              .compareTo(b['area_name'].toString());
        });

      if (!mounted) {
        return;
      }

      setState(() {
        availableDestinationAreas = options;
        isLoadingDestinationAreas = false;
      });
    } catch (e) {
      debugPrint('LOAD DESTINATION AREAS ERROR = $e');

      if (!mounted) {
        return;
      }

      setState(() {
        availableDestinationAreas = [];
        isLoadingDestinationAreas = false;
        destinationAreaLoadError =
        'Unable to load Penang areas right now.';
      });
    }
  }

  Widget _buildDestinationAreaSelector() {
    if (isLoadingDestinationAreas) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 9),
            Text(
              'Loading available Penang areas...',
              style: TextStyle(
                color: textGrey,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      );
    }

    if (destinationAreaLoadError != null) {
      return Row(
        children: [
          const Expanded(
            child: Text(
              'Could not load areas. AI can still plan the trip.',
              style: TextStyle(
                color: textGrey,
                fontSize: 10.5,
              ),
            ),
          ),
          TextButton(
            onPressed: _loadDestinationAreas,
            child: const Text('Retry'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            setState(() {
              selectedDestinationAreas.clear();
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: _aiChoosesAreas
                  ? const Color(0xFFEEF7FF)
                  : Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: _aiChoosesAreas ? primaryBlue : lightBorder,
                width: _aiChoosesAreas ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: _aiChoosesAreas
                      ? primaryBlue
                      : const Color(0xFF8291B2),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Let AI Decide',
                    style: TextStyle(
                      color: _aiChoosesAreas
                          ? primaryBlue
                          : const Color(0xFF425071),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_aiChoosesAreas)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 17,
                    color: primaryBlue,
                  ),
              ],
            ),
          ),
        ),
        if (availableDestinationAreas.isNotEmpty) ...[
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 8,
            children: availableDestinationAreas.map((item) {
              final String area = item['area_name']?.toString() ?? '';
              final int count = item['place_count'] is num
                  ? (item['place_count'] as num).toInt()
                  : 0;
              final bool selected = selectedDestinationAreas.contains(area);

              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected) {
                      selectedDestinationAreas.remove(area);
                    } else {
                      selectedDestinationAreas.add(area);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFFF2F7FF)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? primaryBlue : lightBorder,
                      width: selected ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (selected) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: primaryBlue,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        area,
                        style: TextStyle(
                          color: selected
                              ? primaryBlue
                              : const Color(0xFF425071),
                          fontSize: 10,
                          fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '($count)',
                        style: const TextStyle(
                          color: textGrey,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 7),
        Text(
          _aiChoosesAreas
              ? 'AI will choose suitable Penang areas and keep each day geographically coherent.'
              : '${selectedDestinationAreas.length} area(s) selected. AI will plan only within these areas.',
          style: const TextStyle(
            color: textGrey,
            fontSize: 9.5,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // FOOD PREFERENCE
  // ============================================================

  Widget _buildFoodPreference() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFFE7C4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.restaurant_rounded,
                size: 17,
                color: Color(0xFFFF9B13),
              ),
              SizedBox(width: 6),
              Text(
                'Food Preference',
                style: TextStyle(
                  color: darkBlue,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: foodPreferences.map((value) {
              final bool selected = selectedFoodPreference == value;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedFoodPreference = value;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFFFFF2DF)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFFF9B13)
                          : lightBorder,
                      width: selected ? 1.4 : 1,
                    ),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFFE47B00)
                          : const Color(0xFF425071),
                      fontSize: 9.8,
                      fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DAY PLANNING STYLE
  // ============================================================

  Widget _buildDayPlanningStyle() {
    return Row(
      children: dayPlanningStyles.map((value) {
        final bool selected = selectedDayPlanningStyle == value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  selectedDayPlanningStyle = value;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 48,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFF8F4FF)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF8B5CF6)
                        : lightBorder,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF7B51F5)
                        : const Color(0xFF425071),
                    fontSize: 9.6,
                    height: 1.15,
                    fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================
  // TRANSPORT PREFERENCE
  // ============================================================

  Widget _buildTransportPreference() {
    return Wrap(
      spacing: 8,
      runSpacing: 9,
      children: transportPreferences.map((value) {
        final bool selected =
            selectedTransportPreference == value;

        return GestureDetector(
          onTap: () {
            setState(() {
              selectedTransportPreference = value;
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFEEF7FF)
                  : Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected
                    ? const Color(0xFF1478F2)
                    : lightBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: primaryBlue,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  value,
                  style: TextStyle(
                    color: selected
                        ? primaryBlue
                        : const Color(0xFF425071),
                    fontSize: 10.5,
                    fontWeight: selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================
  // AI INFO
  // ============================================================

  Widget _buildAIInfo() {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.symmetric(
        horizontal:
        13,

        vertical:
        12,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFEAF4FF,
        ),

        borderRadius:
        BorderRadius.circular(
          13,
        ),
      ),

      child:
      const Row(
        children: [
          Icon(
            Icons
                .auto_awesome_rounded,

            color:
            primaryBlue,

            size:
            22,
          ),

          SizedBox(
            width:
            10,
          ),

          Expanded(
            child:
            Text(
              'Our AI will recommend suitable areas, day themes, places, routes, meal stops and visit times. Suggested times stay flexible for the user.',

              style:
              TextStyle(
                color:
                Color(
                  0xFF405078,
                ),

                fontSize:
                11,

                height:
                1.3,

                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),

          Icon(
            Icons
                .luggage_rounded,

            color:
            Color(
              0xFFFFA114,
            ),

            size:
            27,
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
      padding:
      EdgeInsets.symmetric(
        vertical:
        16,
      ),

      child:
      Divider(
        height:
        1,

        color:
        Color(
          0xFFEDF0F6,
        ),
      ),
    );
  }

  // ============================================================
  // DURATION -> ACTUAL DAYS
  // ============================================================

  int _selectedDurationDays() {
    return selectedDurationDays ?? minimumTripDays;
  }

  // ============================================================
  // GENERATE ITINERARY
  //
  // IMPORTANT:
  // UI no longer contains planning algorithm.
  //
  // All recommendation / routing / opening hours / crowd logic
  // lives inside ItineraryPlannerService.
  // ============================================================

  Future<void> _generateItinerary() async {
    FocusScope.of(
      context,
    ).unfocus();

    // ==========================================================
    // VALIDATION
    // ==========================================================

    if (selectedDestination ==
        null) {
      _showError(
        'Please select a destination.',
      );

      return;
    }

    if (selectedLatitude ==
        null ||
        selectedLongitude ==
            null) {
      _showError(
        'Destination coordinates are unavailable. Please select the destination again.',
      );

      return;
    }

    if (selectedInterests
        .isEmpty) {
      _showError(
        'Please select at least one interest.',
      );

      return;
    }

    if (selectedDurationDays == null) {
      _showError(
        'Please select your trip duration.',
      );

      return;
    }

    if (selectedStartDate ==
        null) {
      _showError(
        'Please select your trip start date.',
      );

      return;
    }

    if (selectedTravelStyle ==
        null) {
      _showError(
        'Please select your travel style.',
      );

      return;
    }

    if (isGenerating) {
      return;
    }

    setState(() {
      isGenerating =
      true;
    });

    try {
      final int dayCount =
      _selectedDurationDays();

      final DateTime endDate =
      selectedStartDate!.add(
        Duration(
          days:
          dayCount - 1,
        ),
      );

      // ========================================================
      // USER PREFERENCES
      // ========================================================

      final Map<String, dynamic>
      preferences = {
        'destination':
        selectedDestination,

        'city':
        selectedCity,

        'state':
        selectedState,

        'latitude':
        selectedLatitude,

        'longitude':
        selectedLongitude,

        'interests':
        selectedInterests
            .toList(),

        'preferred_areas':
        _isPenangDestination
            ? selectedDestinationAreas.toList()
            : <String>[],

        'area_mode':
        _isPenangDestination && selectedDestinationAreas.isNotEmpty
            ? 'selected'
            : 'ai',

        'food_preference':
        selectedFoodPreference,

        'day_planning_style':
        selectedDayPlanningStyle,

        'budget_min':
        budgetRange.start,

        'budget_max':
        budgetRange.end,

        'duration_days':
        dayCount,

        'duration_label':
        _selectedDurationLabel,

        'travel_style':
        selectedTravelStyle,

        'transport_preference':
        selectedTransportPreference,

        // Actual future trip dates.
        // ItineraryPlannerService uses these dates to evaluate
        // opening hours for each itinerary day.
        'start_date':
        _databaseDate(
          selectedStartDate!,
        ),

        'end_date':
        _databaseDate(
          endDate,
        ),
      };

      debugPrint(
        'GENERATING WITH PREFERENCES = $preferences',
      );

      // ========================================================
      // SMART PLANNER
      //
      // Inside service:
      //
      // Supabase places
      // + place_categories
      // + opening hours
      // + Geoapify POI fallback
      // + Geoapify Routing
      // + BestTime crowd
      // + meal scheduling
      // ========================================================

      final List<Map<String, dynamic>>
      generatedItinerary =
      await itineraryPlannerService
          .generate(
        preferences:
        preferences,
      );

      if (generatedItinerary
          .isEmpty) {
        throw Exception(
          'No suitable itinerary could be generated.',
        );
      }

      final int totalStops =
      generatedItinerary.fold<int>(
        0,
            (
            previous,
            day,
            ) {
          final dynamic rawStops =
          day['stops'];

          if (rawStops
          is List) {
            return previous +
                rawStops.length;
          }

          return previous;
        },
      );

      if (totalStops ==
          0) {
        throw Exception(
          'No suitable places were available for the selected preferences.',
        );
      }

      debugPrint(
        'GENERATED DAYS = ${generatedItinerary.length}',
      );

      debugPrint(
        'GENERATED STOPS = $totalStops',
      );

      if (!mounted) {
        return;
      }

      // ========================================================
      // GO TO AI ITINERARY
      // ========================================================

      await Navigator.push(
        context,

        MaterialPageRoute(
          builder:
              (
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
      if (!mounted) {
        return;
      }

      debugPrint(
        'ITINERARY GENERATION ERROR = $e',
      );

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
          isGenerating =
          false;
        });
      }
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  double? _toNullableDouble(
      dynamic value,
      ) {
    if (value ==
        null) {
      return null;
    }

    if (value
    is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    );
  }

  String _databaseDate(
      DateTime date,
      ) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _displayDate(
      DateTime date,
      ) {
    const List<String> weekdays = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    const List<String> months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${weekdays[date.weekday - 1]}, '
        '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(
      String message,
      ) {
    ScaffoldMessenger.of(
      context,
    ).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content:
        Text(
          message,
        ),

        backgroundColor:
        const Color(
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
      color:
      Colors.white,

      padding:
      const EdgeInsets.fromLTRB(
        14,
        8,
        14,
        12,
      ),

      child: SafeArea(
        top:
        false,

        child: SizedBox(
          width:
          double.infinity,

          height:
          58,

          child:
          ElevatedButton(
            onPressed:
            isGenerating
                ? null
                : _generateItinerary,

            style:
            ElevatedButton.styleFrom(
              elevation:
              5,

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

              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  30,
                ),
              ),

              padding:
              const EdgeInsets.symmetric(
                horizontal:
                13,
              ),
            ),

            child:
            isGenerating
                ? const Row(
              mainAxisAlignment:
              MainAxisAlignment.center,

              children: [
                SizedBox(
                  width:
                  23,

                  height:
                  23,

                  child:
                  CircularProgressIndicator(
                    color:
                    Colors.white,

                    strokeWidth:
                    3,
                  ),
                ),

                SizedBox(
                  width:
                  13,
                ),

                Text(
                  'Optimizing your trip...',

                  style:
                  TextStyle(
                    fontSize:
                    14,

                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ],
            )
                : Row(
              children: [
                const SizedBox(
                  width:
                  10,
                ),

                const Icon(
                  Icons
                      .auto_awesome_rounded,

                  size:
                  26,
                ),

                const Expanded(
                  child:
                  Text(
                    'Generate AI Itinerary',

                    textAlign:
                    TextAlign.center,

                    style:
                    TextStyle(
                      fontSize:
                      16,

                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),

                Container(
                  width:
                  42,

                  height:
                  42,

                  decoration:
                  const BoxDecoration(
                    color:
                    Colors.white,

                    shape:
                    BoxShape.circle,
                  ),

                  child:
                  const Icon(
                    Icons
                        .arrow_forward_rounded,

                    color:
                    primaryBlue,

                    size:
                    27,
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

class _ProgressSegment
    extends StatelessWidget {
  final bool active;

  const _ProgressSegment({
    required this.active,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      width:
      27,

      height:
      5,

      decoration:
      BoxDecoration(
        color:
        active
            ? _CreateNewTripPageState
            .primaryBlue
            : const Color(
          0xFFDCE5F2,
        ),

        borderRadius:
        BorderRadius.circular(
          20,
        ),
      ),
    );
  }
}
