import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'database/database_link.dart';
import 'event_card.dart';
import 'event_details_page.dart';
import 'event_model.dart';
import 'nfc_game.dart';
import 'festival_culture.dart';
import 'festival_food_trail_page.dart';
import 'package:geolocator/geolocator.dart';

class KyExplorePage extends StatefulWidget {
  final bool showNfcCheckpoints;
  final String? focusNfcCheckpointCode;

  const KyExplorePage({
    super.key,
    this.showNfcCheckpoints = false,
    this.focusNfcCheckpointCode,
  });

  @override
  State<KyExplorePage> createState() => _KyExplorePageState();
}

class _KyExplorePageState extends State<KyExplorePage> {
  static const Color kyBlue = Color(0xFF1155F5);
  static const Color kyNavy = Color(0xFF07156A);

  // ============================================================
  // CONTROLLERS
  // ============================================================

  final MapController _mapController = MapController();

  final DraggableScrollableController _sheetController =
  DraggableScrollableController();

  final TextEditingController _searchController =
  TextEditingController();

  // ============================================================
  // STATE
  // ============================================================

  // Default:
  // Map 40%
  // Recommendation 60%
  double _sheetSize = 0.60;

  // Kept for the existing search / NFC interaction behaviour.
  bool _showWelcomeCard = true;

  // Festival Spotlight loaded from Supabase.
  FestivalCulture? _currentFestival;
  bool _isLoadingFestival = true;
  String? _festivalLoadError;

  String _selectedCategory = 'All';

  final List<KyEventModel> _events = [];
  List<KyEventModel> _visibleEvents = [];

  bool _isLoadingEvents = true;
  String? _eventLoadError;

  Position? _currentPosition;
  bool _isLocatingUser = false;

  final Set<String> _wishlistIds =
  <String>{};

  final Set<String> _wishlistBusyIds =
  <String>{};

  bool _isLoadingWishlist = false;

  bool _hasFocusedRequestedNfcCheckpoint = false;

  // Search suggestion panel
  bool _showSearchSuggestions = false;

  // Keep the latest 3 searches during this app session.
  // If there are fewer than 3 histories, nearby events fill the remaining rows.
  final List<String> _searchHistory = [];

  // George Town
  static const LatLng _georgeTown = LatLng(
    5.4141,
    100.3288,
  );


  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _searchController.addListener(_applyFilter);

    _loadEvents();

    if (widget.showNfcCheckpoints) {
      _loadNfcCheckpoints();
    }

    _loadUserLocation();
    _loadWishlist();
    _loadCurrentFestival();

    // ----------------------------------------------------------
    // DRAGGABLE SHEET LISTENER
    // ----------------------------------------------------------

    _sheetController.addListener(
      _handleSheetSizeChanged,
    );
  }

  void _handleSheetSizeChanged() {
    if (!mounted ||
        !_sheetController.isAttached) {
      return;
    }

    final double value =
        _sheetController.size;

    if ((value - _sheetSize).abs() <=
        0.003) {
      return;
    }

    setState(() {
      _sheetSize = value;
    });
  }


  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _sheetController.removeListener(
      _handleSheetSizeChanged,
    );

    _searchController.removeListener(
      _applyFilter,
    );

    _searchController.dispose();
    _sheetController.dispose();

    super.dispose();
  }

  // ============================================================
  // FESTIVAL SPOTLIGHT
  // ============================================================

  Future<void> _loadCurrentFestival() async {
    if (mounted) {
      setState(() {
        _isLoadingFestival = true;
        _festivalLoadError = null;
      });
    }

    try {
      final FestivalCulture? festival =
      await FestivalCultureService.loadCurrentFestival();

      if (!mounted) {
        return;
      }

      setState(() {
        _currentFestival = festival;
        _isLoadingFestival = false;
      });

      debugPrint(
        'CURRENT FESTIVAL: '
            '${festival?.name ?? 'No active festival spotlight'}',
      );
    } catch (e, stackTrace) {
      debugPrint('FESTIVAL SPOTLIGHT LOAD ERROR: $e');
      debugPrint('FESTIVAL SPOTLIGHT STACK: $stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        _currentFestival = null;
        _isLoadingFestival = false;
        _festivalLoadError = e.toString();
      });
    }
  }

  Future<void> _openFestivalFoodTrail() async {
    final FestivalCulture? festival =
        _currentFestival;

    if (festival == null) {
      return;
    }

    setState(() {
      _showSearchSuggestions = false;
      _showWelcomeCard = false;
    });

    FocusScope.of(context).unfocus();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            FestivalFoodTrailPage(
              festival: festival,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _showWelcomeCard = true;
    });
  }

  // ============================================================
  // LOAD EVENTS FROM SUPABASE
  // ============================================================

  Future<void> _loadEvents() async {
    try {
      if (mounted) {
        setState(() {
          _isLoadingEvents = true;
          _eventLoadError = null;
        });
      }

      final List<dynamic> response =
      await DatabaseLink.client
          .from('events')
          .select()
          .eq('active', true)
          .order(
        'start_at',
        ascending: true,
      );

      debugPrint('SUPABASE RAW RESPONSE: $response');
      debugPrint('SUPABASE ROW COUNT: ${response.length}');

      final List<KyEventModel> loadedEvents =
      response
          .map(
            (item) => KyEventModel.fromMap(
          Map<String, dynamic>.from(
            item as Map,
          ),
        ),
      )
          .toList();

      debugPrint('PARSED EVENT COUNT: ${loadedEvents.length}');

      for (final event in loadedEvents) {
        debugPrint(
          'EVENT: ${event.id} | ${event.title} | ${event.category}',
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _events
          ..clear()
          ..addAll(loadedEvents);

        _isLoadingEvents = false;
      });

      _applyFilter();
    } catch (e, stackTrace) {
      debugPrint('EVENT LOAD ERROR: $e');
      debugPrint('EVENT LOAD STACK: $stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingEvents = false;
        _eventLoadError = e.toString();
        _visibleEvents = [];
      });
    }
  }

  // ============================================================
  // LOAD NFC CHECKPOINTS FROM SUPABASE
  // ============================================================

  Future<void> _loadNfcCheckpoints() async {
    try {
      await loadNfcGameCheckpoints();

      if (!mounted) {
        return;
      }

      setState(() {
        // Rebuild the map after Supabase NFC checkpoint data is loaded.
      });

      debugPrint(
        'EXPLORE NFC CHECKPOINT COUNT: '
            '${nfcGameCheckpoints.length}',
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusRequestedNfcCheckpoint();
      });
    } catch (e, stackTrace) {
      debugPrint('EXPLORE NFC CHECKPOINT LOAD ERROR: $e');
      debugPrint('EXPLORE NFC CHECKPOINT LOAD STACK: $stackTrace');

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Unable to load NFC checkpoints.',
          ),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: _loadNfcCheckpoints,
          ),
        ),
      );
    }
  }

  void _focusRequestedNfcCheckpoint() {
    if (!mounted ||
        !widget.showNfcCheckpoints ||
        _hasFocusedRequestedNfcCheckpoint) {
      return;
    }

    final String? requestedCode =
        widget.focusNfcCheckpointCode;

    if (requestedCode == null ||
        requestedCode.trim().isEmpty) {
      return;
    }

    Map<String, dynamic>? checkpoint;

    for (final Map<String, dynamic> item
    in nfcGameCheckpoints) {
      if (item['checkpointId']?.toString() ==
          requestedCode) {
        checkpoint = item;
        break;
      }
    }

    if (checkpoint == null) {
      debugPrint(
        'REQUESTED NFC CHECKPOINT NOT FOUND: '
            '$requestedCode',
      );
      return;
    }

    final double latitude =
        (checkpoint['latitude'] as num?)
            ?.toDouble() ??
            0.0;

    final double longitude =
        (checkpoint['longitude'] as num?)
            ?.toDouble() ??
            0.0;

    if (latitude == 0.0 &&
        longitude == 0.0) {
      return;
    }

    _hasFocusedRequestedNfcCheckpoint = true;

    _mapController.move(
      LatLng(
        latitude,
        longitude,
      ),
      17.0,
    );

    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        0.07,
        duration:
        const Duration(
          milliseconds: 420,
        ),
        curve:
        Curves.easeOutCubic,
      );
    }

    setState(() {
      _showWelcomeCard = false;
      _showSearchSuggestions = false;
    });

    Future.delayed(
      const Duration(
        milliseconds: 350,
      ),
          () {
        if (!mounted) {
          return;
        }

        showNfcCheckpointDialog(
          context,
          checkpoint!,
        );
      },
    );
  }

  // ============================================================
  // LOAD USER LOCATION
  // ============================================================

  Future<void> _loadUserLocation() async {
    try {
      if (mounted) {
        setState(() {
          _isLocatingUser = true;
        });
      }

      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) {
          return;
        }

        setState(() {
          _isLocatingUser = false;
        });

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission ==
          LocationPermission.denied ||
          permission ==
              LocationPermission.deniedForever) {
        if (!mounted) {
          return;
        }

        setState(() {
          _isLocatingUser = false;
        });

        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy:
          LocationAccuracy.high,
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _currentPosition = position;
        _isLocatingUser = false;
      });

      debugPrint(
        'HOME USER LOCATION: '
            '${position.latitude}, '
            '${position.longitude}',
      );

      _applyFilter();
    } catch (e, stackTrace) {
      debugPrint(
        'HOME LOCATION ERROR: $e',
      );

      debugPrint(
        'HOME LOCATION STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLocatingUser = false;
      });
    }
  }

  // ============================================================
  // DISTANCE FROM CURRENT USER LOCATION
  // ============================================================

  double _distanceToEvent(
      KyEventModel event,
      ) {
    final Position? position =
        _currentPosition;

    if (position == null) {
      return double.infinity;
    }

    if (event.latitude == 0 &&
        event.longitude == 0) {
      return double.infinity;
    }

    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      event.latitude,
      event.longitude,
    );
  }

  // ============================================================
  // MOVE MAP TO CURRENT USER LOCATION
  // ============================================================

  Future<void> _moveToUserLocation() async {
    if (_currentPosition == null) {
      await _loadUserLocation();
    }

    final Position? position =
        _currentPosition;

    if (position == null) {
      return;
    }

    _mapController.move(
      LatLng(
        position.latitude,
        position.longitude,
      ),
      14.8,
    );
  }
  // ============================================================
  // SEARCH HISTORY + SEARCH SUGGESTIONS
  // ============================================================

  void _saveSearchHistory(String value) {
    final String query = value.trim();

    if (query.isEmpty) {
      return;
    }

    setState(() {
      _searchHistory.removeWhere(
            (item) =>
        item.toLowerCase() ==
            query.toLowerCase(),
      );

      _searchHistory.insert(0, query);

      if (_searchHistory.length > 3) {
        _searchHistory.removeRange(
          3,
          _searchHistory.length,
        );
      }
    });
  }

  List<KyEventModel> _getNearbyRecommendations(
      int count,
      ) {
    if (count <= 0) {
      return [];
    }

    final Set<String> historyText =
    _searchHistory
        .map((item) => item.toLowerCase())
        .toSet();

    final List<KyEventModel> nearby =
    _events.where(
          (event) {
        // Avoid showing the exact same event title again when it is
        // already present as one of the recent searches.
        return !historyText.contains(
          event.title.toLowerCase(),
        );
      },
    ).toList();

    if (_currentPosition != null) {
      nearby.sort(
            (a, b) => _distanceToEvent(a)
            .compareTo(_distanceToEvent(b)),
      );
    }

    return nearby.take(count).toList();
  }

  List<KyEventModel> _getSearchMatches(
      String value, {
        int maxResults = 5,
      }) {
    final String query =
    value.trim().toLowerCase();

    if (query.isEmpty) {
      return [];
    }

    final List<KyEventModel> matches =
    _events.where((event) {
      return event.title
          .toLowerCase()
          .contains(query) ||
          event.category
              .toLowerCase()
              .contains(query) ||
          event.location
              .toLowerCase()
              .contains(query);
    }).toList();

    matches.sort((a, b) {
      final String aTitle =
      a.title.toLowerCase();
      final String bTitle =
      b.title.toLowerCase();

      // Exact title match first.
      final bool aExact = aTitle == query;
      final bool bExact = bTitle == query;

      if (aExact != bExact) {
        return aExact ? -1 : 1;
      }

      // Then title beginning with the query.
      final bool aStarts =
      aTitle.startsWith(query);
      final bool bStarts =
      bTitle.startsWith(query);

      if (aStarts != bStarts) {
        return aStarts ? -1 : 1;
      }

      // Then nearest event when location is available.
      if (_currentPosition != null) {
        final int distanceCompare =
        _distanceToEvent(a)
            .compareTo(_distanceToEvent(b));

        if (distanceCompare != 0) {
          return distanceCompare;
        }
      }

      return a.title.compareTo(b.title);
    });

    return matches.take(maxResults).toList();
  }

  Future<void> _openSearchEvent(
      KyEventModel event,
      ) async {
    _searchController.text = event.title;

    _searchController.selection =
        TextSelection.fromPosition(
          TextPosition(
            offset: _searchController.text.length,
          ),
        );

    _saveSearchHistory(
      event.title,
    );

    if (mounted) {
      setState(() {
        _showSearchSuggestions = false;
      });
    }

    FocusScope.of(context).unfocus();

    await _openEvent(event);

    if (!mounted) {
      return;
    }

    _searchController.clear();

    setState(() {
      _showSearchSuggestions = false;
    });
  }

  void _submitSearch(String value) {
    final String query = value.trim();

    if (query.isEmpty) {
      return;
    }

    final List<KyEventModel> matches =
    _getSearchMatches(
      query,
      maxResults: _events.length,
    );

    // Exact event title -> open directly.
    KyEventModel? exactMatch;

    for (final event in matches) {
      if (event.title.toLowerCase() ==
          query.toLowerCase()) {
        exactMatch = event;
        break;
      }
    }

    if (exactMatch != null) {
      _openSearchEvent(exactMatch);
      return;
    }

    // Only one matching event -> open directly.
    if (matches.length == 1) {
      _openSearchEvent(matches.first);
      return;
    }

    _saveSearchHistory(query);

    // Multiple matches stay visible so the user can choose one.
    setState(() {
      _showSearchSuggestions = true;
      _showWelcomeCard = false;
    });
  }

  void _useHistory(String history) {
    _searchController.text = history;
    _searchController.selection =
        TextSelection.fromPosition(
          TextPosition(
            offset: _searchController.text.length,
          ),
        );

    final List<KyEventModel> matches =
    _getSearchMatches(
      history,
      maxResults: _events.length,
    );

    KyEventModel? exactMatch;

    for (final event in matches) {
      if (event.title.toLowerCase() ==
          history.toLowerCase()) {
        exactMatch = event;
        break;
      }
    }

    if (exactMatch != null) {
      _openSearchEvent(exactMatch);
      return;
    }

    _saveSearchHistory(history);

    setState(() {
      _showSearchSuggestions = true;
      _showWelcomeCard = false;
    });
  }

  Widget _buildSearchSuggestions() {
    final String query =
    _searchController.text.trim();

    // ------------------------------------------------------------
    // USER IS TYPING:
    // Show matching events. Tapping any row opens Event Details.
    // ------------------------------------------------------------
    if (query.isNotEmpty) {
      final List<KyEventModel> matches =
      _getSearchMatches(query);

      return Material(
        color: Colors.transparent,
        elevation: 12,
        borderRadius:
        BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color:
              const Color(0xFFDCE5FA),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(0.10),
                blurRadius: 18,
                offset:
                const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              const _KySearchSectionTitle(
                text: 'Search Results',
              ),
              if (matches.isEmpty)
                const Padding(
                  padding:
                  EdgeInsets.fromLTRB(
                    15,
                    12,
                    15,
                    16,
                  ),
                  child: Align(
                    alignment:
                    Alignment.centerLeft,
                    child: Text(
                      'No matching events found.',
                      style: TextStyle(
                        color:
                        Color(0xFF7481A3),
                        fontSize: 11,
                        fontWeight:
                        FontWeight.w500,
                      ),
                    ),
                  ),
                )
              else
                ...matches.map(
                      (event) =>
                      _buildSearchEventRow(
                        event,
                      ),
                ),
            ],
          ),
        ),
      );
    }

    // ------------------------------------------------------------
    // EMPTY SEARCH BOX:
    // Keep your original recent-search + nearby behaviour.
    // ------------------------------------------------------------
    final List<String> histories =
    _searchHistory.take(3).toList();

    final int remaining =
        3 - histories.length;

    final List<KyEventModel> recommendations =
    _getNearbyRecommendations(remaining);

    return Material(
      color: Colors.transparent,
      elevation: 12,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFDCE5FA),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (histories.isNotEmpty) ...[
              const _KySearchSectionTitle(
                text: 'Recent Searches',
              ),
              ...histories.map(
                    (history) =>
                    _buildHistoryRow(history),
              ),
            ],

            if (recommendations.isNotEmpty) ...[
              _KySearchSectionTitle(
                text: 'Recommended Nearby',
                addTopDivider:
                histories.isNotEmpty,
              ),
              ...recommendations.map(
                    (event) => _buildNearbyRow(event),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryRow(String history) {
    return InkWell(
      onTap: () => _useHistory(history),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 11,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.history_rounded,
              size: 18,
              color: Color(0xFF7481A3),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                history,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: kyNavy,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.north_west_rounded,
              size: 15,
              color: Color(0xFF9AA6C0),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchEventRow(
      KyEventModel event,
      ) {
    return InkWell(
      onTap: () async {
        await _openSearchEvent(
          event,
        );
      },
      child: _buildEventSuggestionContent(
        event,
      ),
    );
  }

  Widget _buildNearbyRow(KyEventModel event) {
    return InkWell(
      onTap: () async {
        await _openSearchEvent(
          event,
        );
      },
      child: _buildEventSuggestionContent(
        event,
      ),
    );
  }

  Widget _buildEventSuggestionContent(
      KyEventModel event,
      ) {
    final double distanceKm =
        _distanceToEvent(event) / 1000;

    final bool canShowDistance =
        _currentPosition != null &&
            distanceKm.isFinite;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 11,
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: event.color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              event.icon,
              size: 16,
              color: event.color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: kyNavy,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  event.location,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    color:
                    Color(0xFF7481A3),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          if (canShowDistance) ...[
            const SizedBox(width: 8),
            Text(
              '${distanceKm.toStringAsFixed(1)} km',
              style: const TextStyle(
                color: Color(0xFF7481A3),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(width: 4),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: Color(0xFF9AA6C0),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // WISHLIST
  // ============================================================

  Future<void> _loadWishlist() async {
    if (_isLoadingWishlist) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() {
          _wishlistIds.clear();
        });

        _applyFilter();
      }

      return;
    }

    _isLoadingWishlist = true;

    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('event_wishlist')
          .select('event_id')
          .eq('user_id', user.id);

      final Set<String> loadedIds =
      response
          .map(
            (row) =>
            (row as Map<String, dynamic>)['event_id']
                ?.toString(),
      )
          .whereType<String>()
          .where(
            (id) =>
        id.trim().isNotEmpty,
      )
          .toSet();

      if (!mounted) {
        return;
      }

      setState(() {
        _wishlistIds
          ..clear()
          ..addAll(loadedIds);
      });

      _applyFilter();
    } catch (e, stackTrace) {
      debugPrint(
        'WISHLIST LOAD ERROR: $e',
      );
      debugPrint(
        'WISHLIST LOAD STACK: $stackTrace',
      );
    } finally {
      _isLoadingWishlist = false;
    }
  }

  Future<void> _toggleWishlist(
      KyEventModel event,
      ) async {
    if (_wishlistBusyIds.contains(
      event.id,
    )) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Please sign in to use Wishlist.',
          ),
        ),
      );

      return;
    }

    final bool wasWishlisted =
    _wishlistIds.contains(
      event.id,
    );

    _wishlistBusyIds.add(
      event.id,
    );

    if (mounted) {
      setState(() {
        if (wasWishlisted) {
          _wishlistIds.remove(
            event.id,
          );
        } else {
          _wishlistIds.add(
            event.id,
          );
        }
      });

      _applyFilter();
    }

    try {
      if (wasWishlisted) {
        await DatabaseLink.client
            .from('event_wishlist')
            .delete()
            .eq('user_id', user.id)
            .eq('event_id', event.id);
      } else {
        await DatabaseLink.client
            .from('event_wishlist')
            .upsert(
          {
            'user_id': user.id,
            'event_id': event.id,
          },
          onConflict:
          'user_id,event_id',
        );
      }

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          duration:
          const Duration(
            milliseconds:
            1200,
          ),
          content: Text(
            wasWishlisted
                ? 'Removed from Wishlist.'
                : 'Added to Wishlist.',
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'WISHLIST TOGGLE ERROR: $e',
      );
      debugPrint(
        'WISHLIST TOGGLE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (wasWishlisted) {
          _wishlistIds.add(
            event.id,
          );
        } else {
          _wishlistIds.remove(
            event.id,
          );
        }
      });

      _applyFilter();

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to update Wishlist right now.',
          ),
        ),
      );
    } finally {
      _wishlistBusyIds.remove(
        event.id,
      );
    }
  }

  // ============================================================
  // MAP CATEGORY LABEL
  //
  // The map only uses these 6 labels:
  // Heritage / Festivals / Arts / Workshops / Performances / Sports
  // ============================================================

  String _mapCategoryLabel(String category) {
    final String value =
    category.trim().toLowerCase();

    if (value.contains('heritage')) {
      return 'Heritage';
    }

    if (value.contains('festival')) {
      return 'Festivals';
    }

    if (value.contains('art')) {
      return 'Arts';
    }

    if (value.contains('workshop')) {
      return 'Workshops';
    }

    if (value.contains('performance') ||
        value.contains('theatre') ||
        value.contains('theater') ||
        value.contains('music')) {
      return 'Performances';
    }

    if (value.contains('sport')) {
      return 'Sports';
    }

    // Fallback so map labels never become random event categories.
    return 'Heritage';
  }


  IconData _mapCategoryIcon(String category) {
    switch (_mapCategoryLabel(category)) {
      case 'Heritage':
        return Icons.account_balance_rounded;
      case 'Festivals':
        return Icons.celebration_rounded;
      case 'Arts':
        return Icons.palette_rounded;
      case 'Workshops':
        return Icons.school_rounded;
      case 'Performances':
        return Icons.theater_comedy_rounded;
      case 'Sports':
        return Icons.sports_soccer_rounded;
      default:
        return Icons.place_rounded;
    }
  }

  Color _mapCategoryColor(String category) {
    switch (_mapCategoryLabel(category)) {
      case 'Heritage':
        return const Color(0xFF07966B);
      case 'Festivals':
        return const Color(0xFFE14A3B);
      case 'Arts':
        return const Color(0xFF9B4DCC);
      case 'Workshops':
        return const Color(0xFF2255C7);
      case 'Performances':
        return const Color(0xFFF28C28);
      case 'Sports':
        return const Color(0xFF1496D4);
      default:
        return const Color(0xFF64748B);
    }
  }

  // ============================================================
  // SEARCH + FILTER
  // ============================================================

  void _applyFilter() {
    final String query =
    _searchController.text.trim().toLowerCase();

    final List<KyEventModel>
    filteredEvents =
    _events.where(
          (event) {
        final bool searchMatched =
            query.isEmpty ||
                event.title
                    .toLowerCase()
                    .contains(
                  query,
                ) ||
                event.category
                    .toLowerCase()
                    .contains(
                  query,
                ) ||
                event.location
                    .toLowerCase()
                    .contains(
                  query,
                );

        final bool categoryMatched;

        if (_selectedCategory ==
            'Wishlist') {
          categoryMatched =
              _wishlistIds.contains(
                event.id,
              );
        } else {
          categoryMatched =
              _selectedCategory ==
                  'All' ||
                  event.category
                      .toLowerCase()
                      .contains(
                    _selectedCategory
                        .toLowerCase(),
                  );
        }

        return searchMatched &&
            categoryMatched;
      },
    ).toList();

    if (_currentPosition != null) {
      filteredEvents.sort(
            (
            KyEventModel a,
            KyEventModel b,
            ) {
          final double distanceA =
          _distanceToEvent(a);

          final double distanceB =
          _distanceToEvent(b);

          return distanceA.compareTo(
            distanceB,
          );
        },
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _visibleEvents =
          filteredEvents;
    });
  }

  void _selectCategory(String category) {
    _selectedCategory = category;

    _applyFilter();
  }

  // ============================================================
  // OPEN EVENT DETAILS
  // ============================================================

  Future<void> _openEvent(
      KyEventModel event,
      ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            KyEventDetailsPage(
              event: event,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    // Let the popped route finish its final frame before
    // rebuilding the map/recommendation subtree.
    await WidgetsBinding.instance.endOfFrame;

    if (!mounted) {
      return;
    }

    await _loadWishlist();
  }

  // ============================================================
  // OPEN SEE ALL
  // ============================================================

  Future<void> _openSeeAll() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            KyRecommendedFullPage(
              initialEvents:
              List<KyEventModel>.from(
                _events,
              ),
              initialWishlistIds:
              Set<String>.from(
                _wishlistIds,
              ),
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    await _loadWishlist();
  }

  // ============================================================
  // MOVE RECOMMENDATION SHEET
  // ============================================================

  Future<void> _moveSheet(double size) async {
    if (!_sheetController.isAttached) {
      return;
    }

    await _sheetController.animateTo(
      size,
      duration: const Duration(
        milliseconds: 420,
      ),
      curve: Curves.easeOutCubic,
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);

    // When pulled almost completely down,
    // only show the drag handle.
    final bool collapsedMode =
        _sheetSize <= 0.12;

    // Festival Spotlight stays available whenever enough map is visible.
    // It temporarily hides while search suggestions are open.
    final bool showFestivalSpotlight =
        _showWelcomeCard &&
            !_showSearchSuggestions &&
            _sheetSize <= 0.60;

    return Scaffold(
      backgroundColor: Colors.white,

      body: Stack(
        // IMPORTANT:
        // These major children use stable ValueKeys because loading/error/
        // festival/search layers appear and disappear dynamically. Without
        // keys, Flutter can reuse a Positioned element for the wrong child,
        // causing MapController / DraggableScrollableController to become
        // attached to two widget states during a rebuild.
        children: [
          if (_isLoadingEvents)
            const Positioned(
              key: ValueKey('explore_loading_bar'),
              left: 0,
              right: 0,
              top: 0,
              child: SafeArea(
                child: LinearProgressIndicator(
                  minHeight: 2,
                ),
              ),
            ),

          if (_eventLoadError != null)
            Positioned(
              key: const ValueKey('explore_event_error'),
              left: 16,
              right: 16,
              top: 74,
              child: Material(
                color: Colors.white,
                elevation: 6,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    14,
                    12,
                    10,
                    12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        color: Color(0xFFE05A4F),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Unable to load events from Supabase.',
                          style: TextStyle(
                            color: kyNavy,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _loadEvents,
                        child: const Text(
                          'Retry',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // ====================================================
          // OPEN STREET MAP
          //
          // No bottom navigation anymore.
          // Map now fills entire screen.
          // ====================================================

          Positioned.fill(
            key: const ValueKey('explore_map_layer'),
            child: ColoredBox(
              color: const Color(0xFFEAF4F8),
              child: FlutterMap(
                key: const ValueKey('explore_flutter_map'),
                mapController: _mapController,

                options: const MapOptions(
                  initialCenter: _georgeTown,
                  initialZoom: 13.4,
                  minZoom: 4,
                  maxZoom: 19,
                ),

                children: [
                  // ------------------------------------------------
                  // MAP TILE
                  // ------------------------------------------------

                  TileLayer(
                    // Standard OpenStreetMap tile endpoint.
                    // Keeping a valid User-Agent is important because
                    // public OSM tile servers may reject anonymous clients.
                    urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

                    userAgentPackageName:
                    'my.edu.tarumt.malaysia_go_application',

                    maxNativeZoom: 19,
                  ),

                  // ------------------------------------------------
                  // MARKERS
                  // ------------------------------------------------

                  MarkerLayer(
                    markers: [
                      // =============================================
                      // USER LOCATION
                      // =============================================

                      if (_currentPosition != null)
                        Marker(
                          point: LatLng(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                          ),

                          width: 32,
                          height: 32,

                          child: Container(
                            padding:
                            const EdgeInsets.all(
                              4,
                            ),

                            decoration:
                            BoxDecoration(
                              color:
                              Colors.white,

                              shape:
                              BoxShape.circle,

                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withOpacity(
                                    0.22,
                                  ),

                                  blurRadius:
                                  7,
                                ),
                              ],
                            ),

                            child: Container(
                              decoration:
                              const BoxDecoration(
                                color:
                                Color(
                                  0xFF2877FF,
                                ),

                                shape:
                                BoxShape.circle,
                              ),
                            ),
                          ),
                        ),

                      // =============================================
                      // EVENT MARKERS
                      // =============================================

                      ..._visibleEvents.map(
                            (event) {
                          return Marker(
                            point: LatLng(
                              event.latitude,
                              event.longitude,
                            ),

                            width: 54,
                            height: 62,

                            child: GestureDetector(
                              onTap: () {
                                _openEvent(
                                  event,
                                );
                              },

                              child: _KyMapMarker(
                                icon: _mapCategoryIcon(
                                  event.category,
                                ),
                                color: _mapCategoryColor(
                                  event.category,
                                ),
                              ),
                            ),
                          );
                        },
                      ),


                      // =============================================
                      // NFC GAME MARKERS
                      //
                      // Special marker style so NFC gameplay is clearly
                      // different from normal events on the Culture Map.
                      // =============================================

                      if (widget.showNfcCheckpoints &&
                          _selectedCategory == 'All' &&
                          _searchController.text.trim().isEmpty)
                        ...nfcGameCheckpoints.map(
                              (checkpoint) {
                            return Marker(
                              point: LatLng(
                                checkpoint['latitude'] as double,
                                checkpoint['longitude'] as double,
                              ),

                              // Larger than normal event markers because
                              // NFC markers include their own special label.
                              width: 132,
                              height: 88,

                              child: GestureDetector(
                                onTap: () {
                                  _showWelcomeCard = false;

                                  showNfcCheckpointDialog(
                                    context,
                                    checkpoint,
                                  );
                                },

                                child: NfcGameMapMarker(
                                  placeLabel:
                                  checkpoint['shortName'] as String,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),

                  // ------------------------------------------------
                  // OPENSTREETMAP ATTRIBUTION
                  // ------------------------------------------------

                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors',
                        onTap: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ====================================================
          // TOP CONTROLS
          //
          // Row 1: Back button + Search bar
          // Row 2: Filter button on the right
          // ====================================================

          SafeArea(
            key: const ValueKey('explore_top_controls'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                13,
                8,
                13,
                0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      // =============================================
                      // BACK BUTTON
                      // =============================================
                      Material(
                        color: Colors.white,
                        elevation: 4,
                        shadowColor:
                        Colors.black.withOpacity(
                          0.15,
                        ),
                        shape:
                        const CircleBorder(),
                        child: InkWell(
                          onTap: () {
                            Navigator.of(
                              context,
                            ).maybePop();
                          },
                          customBorder:
                          const CircleBorder(),
                          child: const SizedBox(
                            width: 46,
                            height: 46,
                            child: Icon(
                              Icons
                                  .arrow_back_rounded,
                              size: 25,
                              color: kyBlue,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        width: 9,
                      ),

                      // =============================================
                      // SEARCH BAR
                      // =============================================
                      Expanded(
                        child: Container(
                          height: 49,
                          decoration:
                          BoxDecoration(
                            color:
                            Colors.white,
                            borderRadius:
                            BorderRadius
                                .circular(
                              26,
                            ),
                            border:
                            Border.all(
                              color:
                              const Color(
                                0xFFC6D8FF,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                Colors.black
                                    .withOpacity(
                                  0.08,
                                ),
                                blurRadius:
                                13,
                                offset:
                                const Offset(
                                  0,
                                  4,
                                ),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller:
                            _searchController,
                            onTap: () {
                              setState(() {
                                _showSearchSuggestions =
                                true;
                                _showWelcomeCard =
                                false;
                              });
                            },
                            onChanged:
                                (value) {
                              setState(() {
                                _showSearchSuggestions =
                                true;
                                _showWelcomeCard =
                                false;
                              });
                            },
                            onSubmitted:
                            _submitSearch,
                            onTapOutside: (_) {
                              // Keep search suggestions visible here.
                              // A tap on a suggestion is also outside
                              // the TextField, so hiding the panel here
                              // can remove the result before its onTap
                              // opens Event Details.
                              FocusScope.of(
                                context,
                              ).unfocus();
                            },
                            textInputAction:
                            TextInputAction
                                .search,
                            style:
                            const TextStyle(
                              fontSize: 12,
                              color: kyNavy,
                            ),
                            decoration:
                            const InputDecoration(
                              hintText:
                              'Search places, events...',
                              hintStyle:
                              TextStyle(
                                fontSize: 12,
                                color: Color(
                                  0xFF7481A3,
                                ),
                              ),
                              prefixIcon:
                              Icon(
                                Icons
                                    .search_rounded,
                                color: kyNavy,
                                size: 21,
                              ),
                              border:
                              InputBorder
                                  .none,
                              contentPadding:
                              EdgeInsets
                                  .symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 9,
                  ),

                  Align(
                    alignment:
                    Alignment.centerRight,
                    child:
                    _KyRoundMapButton(
                      icon:
                      Icons.tune_rounded,
                      onTap:
                      _showFilterSheet,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ====================================================
          // FESTIVAL SPOTLIGHT
          //
          // Replaces the old "Let's explore Malaysia!" tiger card.
          // Festival content is loaded dynamically from Supabase.
          // ====================================================

          if (showFestivalSpotlight)
            Positioned(
              key: const ValueKey('explore_festival_spotlight'),
              left: 16,
              right: 16,
              top: 140,
              child: _isLoadingFestival
                  ? const FestivalSpotlightLoadingCard()
                  : _currentFestival != null
                  ? FestivalSpotlightCard(
                festival: _currentFestival!,
                onExplore: _openFestivalFoodTrail,
              )
                  : GestureDetector(
                onTap: _festivalLoadError == null
                    ? null
                    : _loadCurrentFestival,
                child: const FestivalSpotlightEmptyCard(),
              ),
            ),

          // ====================================================
          // MAP LOCATION BUTTONS
          // ====================================================

          Positioned(
            key: const ValueKey('explore_map_action_buttons'),
            right: 14,

            // Always remain above recommendation sheet
            bottom:
            (screen.height * _sheetSize) +
                15,

            child: Column(
              children: [
                _KyRoundMapButton(
                  icon:
                  Icons.my_location_rounded,

                  onTap:
                  _isLocatingUser
                      ? () {}
                      : _moveToUserLocation,
                ),

                const SizedBox(
                  height: 9,
                ),

                _KyRoundMapButton(
                  icon:
                  Icons.navigation_rounded,

                  onTap: () {
                    final Position?
                    position =
                        _currentPosition;

                    if (position != null) {
                      _mapController.move(
                        LatLng(
                          position.latitude,
                          position.longitude,
                        ),
                        15,
                      );
                    } else {
                      _mapController.move(
                        _georgeTown,
                        15,
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          // ====================================================
          // RECOMMENDED FOR YOU
          // DRAGGABLE SHEET
          // ====================================================

          DraggableScrollableSheet(
            key: const ValueKey('explore_recommendation_sheet'),
            controller:
            _sheetController,

            // --------------------------------------------------
            // DEFAULT
            //
            // Map approximately 40%
            // Recommended approximately 60%
            // --------------------------------------------------

            initialChildSize: 0.60,

            // --------------------------------------------------
            // MINIMUM
            //
            // Bottom nav has been removed,
            // therefore 0.07 gives about 50-60 px
            // so the pull handle remains clearly visible.
            // --------------------------------------------------

            minChildSize: 0.07,

            // Maximum map-page recommendation size
            maxChildSize: 0.82,

            snap: true,

            snapSizes: const [
              0.07,
              0.60,
              0.82,
            ],

            builder: (
                context,
                scrollController,
                ) {
              return Material(
                color: Colors.white,

                elevation: 15,

                borderRadius:
                const BorderRadius.vertical(
                  top:
                  Radius.circular(
                    23,
                  ),
                ),

                clipBehavior:
                Clip.antiAlias,

                // ================================================
                // COLLAPSED:
                // ONLY PULL HANDLE
                // ================================================

                child: collapsedMode
                    ? _CollapsedPullHandle(
                  scrollController:
                  scrollController,
                )

                // ================================================
                // NORMAL:
                // HEADER + EVENTS
                // ================================================

                    : CustomScrollView(
                  controller:
                  scrollController,

                  physics:
                  const ClampingScrollPhysics(),

                  slivers: [
                    // ----------------------------------------
                    // HANDLE
                    // ----------------------------------------

                    const SliverToBoxAdapter(
                      child:
                      _NormalDragHandle(),
                    ),

                    // ----------------------------------------
                    // HEADER
                    // ----------------------------------------

                    SliverToBoxAdapter(
                      child:
                      _KyCompactRecommendationHeader(
                        onSeeAll:
                        _openSeeAll,
                      ),
                    ),

                    // ----------------------------------------
                    // EMPTY
                    // ----------------------------------------

                    if (_visibleEvents
                        .isEmpty)
                      const SliverFillRemaining(
                        child: Center(
                          child: Text(
                            'No experiences found.',

                            style:
                            TextStyle(
                              color:
                              kyNavy,
                            ),
                          ),
                        ),
                      )

                    // ----------------------------------------
                    // EVENT LIST
                    // ----------------------------------------

                    else
                      SliverList(
                        delegate:
                        SliverChildBuilderDelegate(
                              (
                              context,
                              index,
                              ) {
                            final event =
                            _visibleEvents[
                            index];

                            return KyEventCard(
                              event:
                              event,

                              expandedMode:
                              false,

                              isWishlisted:
                              _wishlistIds.contains(
                                event.id,
                              ),

                              onWishlistTap:
                              _wishlistBusyIds.contains(
                                event.id,
                              )
                                  ? null
                                  : () {
                                _toggleWishlist(
                                  event,
                                );
                              },

                              onTap: () {
                                final String query =
                                _searchController.text.trim();

                                if (query.isNotEmpty) {
                                  _saveSearchHistory(query);
                                }

                                setState(() {
                                  _showSearchSuggestions = false;
                                });

                                _openEvent(
                                  event,
                                );
                              },
                            );
                          },

                          childCount:
                          _visibleEvents
                              .length,
                        ),
                      ),

                    // Bottom spacing
                    const SliverToBoxAdapter(
                      child: SizedBox(
                        height: 30,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // ====================================================
          // SEARCH HISTORY / NEARBY SUGGESTIONS
          // Always keep the panel to a maximum of 3 result rows:
          // 3 history, 2 history + 1 nearby, 1 history + 2 nearby,
          // or 3 nearby when there is no history.
          // ====================================================

          if (_showSearchSuggestions)
            Positioned(
              key: const ValueKey('explore_search_suggestions'),
              left: 68,
              right: 68,
              top: 86,
              child: _buildSearchSuggestions(),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER BOTTOM SHEET
  // ============================================================

  void _showFilterSheet() {
    final List<Map<String, dynamic>> filters = [
      {
        'label': 'All',
        'icon': Icons.apps_rounded,
      },
      {
        'label': 'Heritage',
        'icon': Icons.account_balance_rounded,
      },
      {
        'label': 'Festivals',
        'icon': Icons.celebration_rounded,
      },
      {
        'label': 'Arts',
        'icon': Icons.palette_rounded,
      },
      {
        'label': 'Workshops',
        'icon': Icons.school_rounded,
      },
      {
        'label': 'Performances',
        'icon': Icons.theater_comedy_rounded,
      },
      {
        'label': 'Sports',
        'icon': Icons.sports_soccer_rounded,
      },
      {
        'label': 'Wishlist',
        'icon': Icons.favorite_rounded,
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (
          context,
          ) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(34),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                22,
                10,
                22,
                26,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // ---------------------------------------------
                  // DRAG HANDLE
                  // ---------------------------------------------

                  Center(
                    child: Container(
                      width: 54,
                      height: 5,
                      decoration: BoxDecoration(
                        color:
                        const Color(
                          0xFFD8DDE8,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  // ---------------------------------------------
                  // TITLE + RESET
                  // ---------------------------------------------

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Filter Experiences',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight:
                                FontWeight.w800,
                                color:
                                Color(
                                  0xFF07156A,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 6,
                            ),
                            Text(
                              'Choose a category to personalise your event list',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color:
                                Color(
                                  0xFF6E7A96,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(
                        width: 14,
                      ),

                      Material(
                        color:
                        Colors.transparent,
                        child: InkWell(
                          borderRadius:
                          BorderRadius.circular(
                            14,
                          ),
                          onTap: () {
                            Navigator.pop(
                              context,
                            );

                            _selectCategory(
                              'All',
                            );
                          },
                          child: const Padding(
                            padding:
                            EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                FontWeight.w700,
                                color:
                                Color(
                                  0xFF1552EE,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  // ---------------------------------------------
                  // MODERN FILTER CHIPS
                  // ---------------------------------------------

                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: filters.map(
                          (filter) {
                        final String label =
                        filter['label']
                        as String;

                        final IconData icon =
                        filter['icon']
                        as IconData;

                        final bool isSelected =
                            _selectedCategory ==
                                label;

                        return _KyPrettyFilterChip(
                          label: label,
                          icon: icon,
                          isSelected:
                          isSelected,
                          onTap: () {
                            Navigator.pop(
                              context,
                            );

                            _selectCategory(
                              label,
                            );
                          },
                        );
                      },
                    ).toList(),
                  ),

                  const SizedBox(
                    height: 24,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

}

// =============================================================
// SEARCH SUGGESTION SECTION TITLE
// =============================================================

class _KySearchSectionTitle extends StatelessWidget {
  final String text;
  final bool addTopDivider;

  const _KySearchSectionTitle({
    required this.text,
    this.addTopDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (addTopDivider)
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFF0F3F9),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            15,
            10,
            15,
            4,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFF7481A3),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================
// COLLAPSED PULL HANDLE
//
// Recommendation is minimized,
// but user can still drag it upward.
// =============================================================

class _CollapsedPullHandle
    extends StatelessWidget {
  final ScrollController
  scrollController;

  const _CollapsedPullHandle({
    required this.scrollController,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return CustomScrollView(
      controller:
      scrollController,

      physics:
      const ClampingScrollPhysics(),

      slivers: [
        SliverToBoxAdapter(
          child: Container(
            height: 52,

            color: Colors.white,

            alignment:
            Alignment.topCenter,

            padding:
            const EdgeInsets.only(
              top: 11,
            ),

            child: Container(
              width: 48,
              height: 5,

              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFFBFC4CE,
                ),

                borderRadius:
                BorderRadius.circular(
                  20,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================
// NORMAL DRAG HANDLE
// =============================================================

class _NormalDragHandle
    extends StatelessWidget {
  const _NormalDragHandle();

  @override
  Widget build(
      BuildContext context,
      ) {
    return SizedBox(
      height: 20,

      child: Center(
        child: Container(
          width: 40,
          height: 4,

          decoration:
          BoxDecoration(
            color:
            const Color(
              0xFFD2D5DD,
            ),

            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// FULL RECOMMENDED PAGE
//
// This is Figure 3.
// Opened when user taps "See All".
// =============================================================

class KyRecommendedFullPage extends StatefulWidget {
  final List<KyEventModel> initialEvents;
  final Set<String> initialWishlistIds;

  const KyRecommendedFullPage({
    super.key,
    required this.initialEvents,
    this.initialWishlistIds =
    const <String>{},
  });

  @override
  State<KyRecommendedFullPage> createState() =>
      _KyRecommendedFullPageState();
}

class _KyRecommendedFullPageState
    extends State<KyRecommendedFullPage> {
  static const Color navy = Color(0xFF07156A);

  late List<KyEventModel> _sortedEvents;
  List<KyEventModel> events = [];

  final Set<String> _wishlistIds =
  <String>{};

  final Set<String> _wishlistBusyIds =
  <String>{};

  bool _isSortingByDistance = true;
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();

    _sortedEvents = List<KyEventModel>.from(
      widget.initialEvents,
    );

    events = List<KyEventModel>.from(
      widget.initialEvents,
    );

    _wishlistIds.addAll(
      widget.initialWishlistIds,
    );

    _sortEventsByCurrentLocation();
    _loadSeeAllWishlist();
  }

  // ============================================================
  // SORT EVENTS BY CURRENT USER LOCATION
  // ============================================================

  Future<void> _sortEventsByCurrentLocation() async {
    if (mounted) {
      setState(() {
        _isSortingByDistance = true;
      });
    }

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) {
          return;
        }

        setState(() {
          _isSortingByDistance = false;
        });

        _showLocationMessage(
          'Turn on location services to sort nearby events.',
        );

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission ==
          LocationPermission.denied) {
        permission =
        await Geolocator.requestPermission();
      }

      if (permission ==
          LocationPermission.denied) {
        if (!mounted) {
          return;
        }

        setState(() {
          _isSortingByDistance = false;
        });

        _showLocationMessage(
          'Location permission is needed to sort events near you.',
        );

        return;
      }

      if (permission ==
          LocationPermission.deniedForever) {
        if (!mounted) {
          return;
        }

        setState(() {
          _isSortingByDistance = false;
        });

        _showLocationMessage(
          'Location permission is permanently denied. Enable it in your phone settings to sort nearby events.',
        );

        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings:
        const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final List<KyEventModel> sortedEvents =
      List<KyEventModel>.from(
        widget.initialEvents,
      );

      sortedEvents.sort(
            (
            KyEventModel a,
            KyEventModel b,
            ) {
          final double distanceA =
          _distanceInMeters(
            position,
            a,
          );

          final double distanceB =
          _distanceInMeters(
            position,
            b,
          );

          return distanceA.compareTo(
            distanceB,
          );
        },
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _sortedEvents = sortedEvents;
        _isSortingByDistance = false;
      });

      _applySeeAllFilter();
    } catch (e, stackTrace) {
      debugPrint(
        'LOCATION SORT ERROR: $e',
      );

      debugPrint(
        'LOCATION SORT STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _sortedEvents =
        List<KyEventModel>.from(
          widget.initialEvents,
        );

        _isSortingByDistance = false;
      });

      _applySeeAllFilter();

      _showLocationMessage(
        'Unable to get your current location. Events will remain in the default order.',
      );
    }
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double _distanceInMeters(
      Position position,
      KyEventModel event,
      ) {
    if (event.latitude == 0 &&
        event.longitude == 0) {
      return double.infinity;
    }

    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      event.latitude,
      event.longitude,
    );
  }

  // ============================================================
  // LOCATION MESSAGE
  // ============================================================

  void _showLocationMessage(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
      ),
    );
  }

  // ============================================================
  // WISHLIST
  // ============================================================

  Future<void> _loadSeeAllWishlist() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      if (!mounted) {
        return;
      }

      setState(() {
        _wishlistIds.clear();
      });

      _applySeeAllFilter();
      return;
    }

    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('event_wishlist')
          .select('event_id')
          .eq('user_id', user.id);

      final Set<String> loadedIds =
      response
          .map(
            (row) =>
            (row as Map<String, dynamic>)['event_id']
                ?.toString(),
      )
          .whereType<String>()
          .where(
            (id) =>
        id.trim().isNotEmpty,
      )
          .toSet();

      if (!mounted) {
        return;
      }

      setState(() {
        _wishlistIds
          ..clear()
          ..addAll(loadedIds);
      });

      _applySeeAllFilter();
    } catch (e, stackTrace) {
      debugPrint(
        'SEE ALL WISHLIST LOAD ERROR: $e',
      );
      debugPrint(
        'SEE ALL WISHLIST LOAD STACK: $stackTrace',
      );
    }
  }

  Future<void> _toggleSeeAllWishlist(
      KyEventModel event,
      ) async {
    if (_wishlistBusyIds.contains(
      event.id,
    )) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Please sign in to use Wishlist.',
          ),
        ),
      );

      return;
    }

    final bool wasWishlisted =
    _wishlistIds.contains(
      event.id,
    );

    _wishlistBusyIds.add(
      event.id,
    );

    if (mounted) {
      setState(() {
        if (wasWishlisted) {
          _wishlistIds.remove(
            event.id,
          );
        } else {
          _wishlistIds.add(
            event.id,
          );
        }
      });

      _applySeeAllFilter();
    }

    try {
      if (wasWishlisted) {
        await DatabaseLink.client
            .from('event_wishlist')
            .delete()
            .eq('user_id', user.id)
            .eq('event_id', event.id);
      } else {
        await DatabaseLink.client
            .from('event_wishlist')
            .upsert(
          {
            'user_id': user.id,
            'event_id': event.id,
          },
          onConflict:
          'user_id,event_id',
        );
      }

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          duration:
          const Duration(
            milliseconds:
            1200,
          ),
          content: Text(
            wasWishlisted
                ? 'Removed from Wishlist.'
                : 'Added to Wishlist.',
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'SEE ALL WISHLIST TOGGLE ERROR: $e',
      );
      debugPrint(
        'SEE ALL WISHLIST TOGGLE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (wasWishlisted) {
          _wishlistIds.add(
            event.id,
          );
        } else {
          _wishlistIds.remove(
            event.id,
          );
        }
      });

      _applySeeAllFilter();

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to update Wishlist right now.',
          ),
        ),
      );
    } finally {
      _wishlistBusyIds.remove(
        event.id,
      );
    }
  }

  // ============================================================
  // FILTER
  // ============================================================

  void _applySeeAllFilter() {
    final List<KyEventModel> filtered =
    _sortedEvents.where(
          (event) {
        if (_selectedCategory == 'All') {
          return true;
        }

        if (_selectedCategory ==
            'Wishlist') {
          return _wishlistIds.contains(
            event.id,
          );
        }

        return event.category
            .toLowerCase()
            .contains(
          _selectedCategory
              .toLowerCase(),
        );
      },
    ).toList();

    if (!mounted) {
      return;
    }

    setState(() {
      events = filtered;
    });
  }

  void _selectSeeAllCategory(
      String category,
      ) {
    _selectedCategory = category;
    _applySeeAllFilter();
  }

  void _showSeeAllFilterSheet() {
    final List<Map<String, dynamic>> filters = [
      {
        'label': 'All',
        'icon': Icons.apps_rounded,
      },
      {
        'label': 'Heritage',
        'icon': Icons.account_balance_rounded,
      },
      {
        'label': 'Festivals',
        'icon': Icons.celebration_rounded,
      },
      {
        'label': 'Arts',
        'icon': Icons.palette_rounded,
      },
      {
        'label': 'Workshops',
        'icon': Icons.school_rounded,
      },
      {
        'label': 'Performances',
        'icon': Icons.theater_comedy_rounded,
      },
      {
        'label': 'Sports',
        'icon': Icons.sports_soccer_rounded,
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (
          context,
          ) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(34),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                22,
                10,
                22,
                26,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 54,
                      height: 5,
                      decoration: BoxDecoration(
                        color:
                        const Color(
                          0xFFD8DDE8,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Filter Experiences',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight:
                                FontWeight.w800,
                                color:
                                Color(
                                  0xFF07156A,
                                ),
                              ),
                            ),

                            SizedBox(
                              height: 6,
                            ),

                            Text(
                              'Choose a category to refine your nearby recommendations',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color:
                                Color(
                                  0xFF6E7A96,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(
                        width: 14,
                      ),

                      Material(
                        color:
                        Colors.transparent,
                        child: InkWell(
                          borderRadius:
                          BorderRadius.circular(
                            14,
                          ),
                          onTap: () {
                            Navigator.pop(
                              context,
                            );

                            _selectSeeAllCategory(
                              'All',
                            );
                          },
                          child: const Padding(
                            padding:
                            EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                FontWeight.w700,
                                color:
                                Color(
                                  0xFF1552EE,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: filters.map(
                          (filter) {
                        final String label =
                        filter['label']
                        as String;

                        final IconData icon =
                        filter['icon']
                        as IconData;

                        return _KyPrettyFilterChip(
                          label: label,
                          icon: icon,
                          isSelected:
                          _selectedCategory ==
                              label,
                          onTap: () {
                            Navigator.pop(
                              context,
                            );

                            _selectSeeAllCategory(
                              label,
                            );
                          },
                        );
                      },
                    ).toList(),
                  ),

                  const SizedBox(
                    height: 24,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // OPEN EVENT
  // ============================================================

  Future<void> _openEvent(
      KyEventModel event,
      ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            KyEventDetailsPage(
              event: event,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    await WidgetsBinding.instance.endOfFrame;

    if (!mounted) {
      return;
    }

    await _loadSeeAllWishlist();
  }

  // ============================================================
  // REFRESH LOCATION / SORT
  // ============================================================

  Future<void>
  _refreshRecommendations() async {
    await _sortEventsByCurrentLocation();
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
      const Color(
        0xFFFDFEFF,
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 145,
              child: Stack(
                clipBehavior:
                Clip.none,
                children: [
                  Positioned(
                    left: 5,
                    top: 4,
                    child: IconButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                        );
                      },
                      icon:
                      const Icon(
                        Icons
                            .arrow_back_ios_new_rounded,
                        color:
                        navy,
                        size:
                        19,
                      ),
                    ),
                  ),

                  Positioned(
                    left: 16,
                    top: 37,
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Recommended\nFor You',
                          style:
                          TextStyle(
                            color:
                            navy,
                            fontSize:
                            25,
                            height:
                            1.04,
                            fontWeight:
                            FontWeight.w800,
                          ),
                        ),

                        const SizedBox(
                          height: 8,
                        ),

                        Text(
                          _selectedCategory ==
                              'All'
                              ? 'Nearest experiences first'
                              : 'Nearest ${_selectedCategory.toLowerCase()} experiences first',
                          style:
                          const TextStyle(
                            color:
                            Color(
                              0xFF283B76,
                            ),
                            fontSize:
                            11.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Mascot moved to the left of the filter button.
                  Positioned(
                    right: 34,
                    top: 12,
                    width: 118,
                    height: 118,
                    child:
                    Image.asset(
                      'assets/images/ky/tiger_recommend_1.png',
                      fit:
                      BoxFit.contain,
                    ),
                  ),

                  // Filter button moved to the far right.
                  Positioned(
                    right: 10,
                    top: 15,
                    child: _KyHeaderCircleButton(
                      icon:
                      Icons.tune_rounded,
                      onTap:
                      _showSeeAllFilterSheet,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child:
              events.isEmpty
                  ? Center(
                child:
                Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal:
                    24,
                  ),
                  child:
                  Column(
                    mainAxisAlignment:
                    MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons
                            .travel_explore_rounded,
                        size:
                        42,
                        color:
                        Color(
                          0xFF9BA8C6,
                        ),
                      ),

                      const SizedBox(
                        height:
                        12,
                      ),

                      Text(
                        _selectedCategory ==
                            'Wishlist'
                            ? 'No saved experiences yet.\nTap the heart on an event to save it.'
                            : 'No experiences found for this filter.',
                        textAlign:
                        TextAlign.center,
                        style:
                        const TextStyle(
                          fontSize:
                          14,
                          fontWeight:
                          FontWeight.w700,
                          color:
                          navy,
                        ),
                      ),

                      const SizedBox(
                        height:
                        6,
                      ),

                      TextButton(
                        onPressed:
                            () {
                          _selectSeeAllCategory(
                            'All',
                          );
                        },
                        child:
                        const Text(
                          'Show all categories',
                        ),
                      ),
                    ],
                  ),
                ),
              )
                  : ListView.builder(
                padding:
                const EdgeInsets.only(
                  top:
                  2,
                  bottom:
                  20,
                ),
                itemCount:
                events.length,
                itemBuilder:
                    (
                    context,
                    index,
                    ) {
                  final KyEventModel
                  event =
                  events[
                  index];

                  return KyEventCard(
                    event:
                    event,
                    expandedMode:
                    true,
                    isWishlisted:
                    _wishlistIds.contains(
                      event.id,
                    ),
                    onWishlistTap:
                    _wishlistBusyIds.contains(
                      event.id,
                    )
                        ? null
                        : () {
                      _toggleSeeAllWishlist(
                        event,
                      );
                    },
                    onTap:
                        () {
                      _openEvent(
                        event,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================
// SEE ALL HEADER BUTTON
// =============================================================

class _KyHeaderCircleButton
    extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? child;

  const _KyHeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.child,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor:
      Colors.black.withOpacity(
        0.08,
      ),
      shape:
      const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder:
        const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(
            child:
            child ??
                Icon(
                  icon,
                  color:
                  const Color(
                    0xFF07156A,
                  ),
                  size:
                  21,
                ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// TIGER WELCOME CARD
//
// Small.
// Below search.
// Auto hidden after 10 seconds.
// =============================================================

class _KyTigerWelcomeCard
    extends StatelessWidget {
  const _KyTigerWelcomeCard();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      height: 82,

      padding:
      const EdgeInsets.symmetric(
        horizontal: 8,
      ),

      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF8FBFF,
        ),

        borderRadius:
        BorderRadius.circular(
          17,
        ),

        border:
        Border.all(
          color:
          const Color(
            0xFFC5D8FF,
          ),
        ),

        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              0.06,
            ),

            blurRadius: 12,

            offset:
            const Offset(
              0,
              4,
            ),
          ),
        ],
      ),

      child: Row(
        children: [
          // -----------------------------------------------
          // TIGER
          // -----------------------------------------------

          SizedBox(
            width: 78,
            height: 78,

            child: Image.asset(
              'assets/images/ky/tiger_map_1.png',

              fit:
              BoxFit.contain,
            ),
          ),

          const SizedBox(
            width: 8,
          ),

          // -----------------------------------------------
          // TEXT
          // -----------------------------------------------

          const Expanded(
            child: Padding(
              padding:
              EdgeInsets.only(
                right: 8,
              ),

              child: Column(
                mainAxisAlignment:
                MainAxisAlignment
                    .center,

                crossAxisAlignment:
                CrossAxisAlignment
                    .start,

                children: [
                  Text(
                    "Let's explore Malaysia!",

                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF07156A,
                      ),

                      fontSize:
                      11.5,

                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),

                  SizedBox(
                    height: 3,
                  ),

                  Text(
                    'Discover exciting cultural\nexperiences around you.',

                    style:
                    TextStyle(
                      fontSize:
                      9.3,

                      height:
                      1.25,

                      color:
                      Color(
                        0xFF2A3E7D,
                      ),
                    ),
                  ),

                  SizedBox(
                    height: 4,
                  ),

                  Text(
                    'See nearby picks →',

                    style:
                    TextStyle(
                      fontSize:
                      9.3,

                      color:
                      Color(
                        0xFF1155F5,
                      ),

                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// COMPACT RECOMMENDATION HEADER
// =============================================================

class _KyCompactRecommendationHeader
    extends StatelessWidget {
  final VoidCallback onSeeAll;

  const _KyCompactRecommendationHeader({
    required this.onSeeAll,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        13,
        3,
        13,
        10,
      ),

      child: Row(
        children: [
          // -----------------------------------------------
          // TIGER ICON
          // -----------------------------------------------

          CircleAvatar(
            radius: 17,

            backgroundColor:
            const Color(
              0xFFFFF3CB,
            ),

            child: Padding(
              padding:
              const EdgeInsets.all(
                1,
              ),

              child: Image.asset(
                'assets/images/ky/tiger_map_1.png',

                fit:
                BoxFit.contain,
              ),
            ),
          ),

          const SizedBox(
            width: 9,
          ),

          // -----------------------------------------------
          // TITLE
          // -----------------------------------------------

          const Expanded(
            child: Text(
              'Recommended For You',

              style: TextStyle(
                fontSize:
                14,

                color:
                Color(
                  0xFF07156A,
                ),

                fontWeight:
                FontWeight
                    .w700,
              ),
            ),
          ),

          // -----------------------------------------------
          // SEE ALL
          // -----------------------------------------------

          GestureDetector(
            behavior:
            HitTestBehavior
                .opaque,

            onTap:
            onSeeAll,

            child: const Padding(
              padding:
              EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 9,
              ),

              child: Text(
                'See All',

                style:
                TextStyle(
                  fontSize:
                  10.5,

                  color:
                  Color(
                    0xFF1155F5,
                  ),

                  fontWeight:
                  FontWeight
                      .w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// EVENT MAP MARKER
// =============================================================

class _KyMapMarker
    extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _KyMapMarker({
    required this.icon,
    required this.color,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return SizedBox(
      width: 54,
      height: 62,
      child: Stack(
        alignment:
        Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 1,
            child: Container(
              width: 43,
              height: 43,
              decoration:
              BoxDecoration(
                color: color,
                shape:
                BoxShape.circle,
                border:
                Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black
                        .withOpacity(
                      0.22,
                    ),
                    blurRadius: 7,
                    offset:
                    const Offset(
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
          ),

          Positioned(
            top: 38,
            child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                width: 14,
                height: 14,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// ROUND MAP BUTTON
// =============================================================

class _KyRoundMapButton
    extends StatelessWidget {
  final IconData icon;

  final VoidCallback onTap;

  const _KyRoundMapButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color:
      Colors.white,

      elevation:
      4,

      shadowColor:
      Colors.black.withOpacity(
        0.15,
      ),

      shape:
      const CircleBorder(),

      child: InkWell(
        onTap:
        onTap,

        customBorder:
        const CircleBorder(),

        child: SizedBox(
          width:
          46,

          height:
          46,

          child: Icon(
            icon,

            size:
            21,

            color:
            const Color(
              0xFF07156A,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// MODERN FILTER CHIP
// =============================================================

class _KyPrettyFilterChip
    extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _KyPrettyFilterChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        onTap: onTap,
        child: AnimatedContainer(
          duration:
          const Duration(
            milliseconds: 180,
          ),
          curve:
          Curves.easeOut,
          padding:
          const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 13,
          ),
          decoration:
          BoxDecoration(
            color: isSelected
                ? const Color(
              0xFF1552EE,
            )
                : const Color(
              0xFFF8FAFF,
            ),
            borderRadius:
            BorderRadius.circular(
              18,
            ),
            border:
            Border.all(
              color: isSelected
                  ? const Color(
                0xFF1552EE,
              )
                  : const Color(
                0xFFDCE3F2,
              ),
              width: 1,
            ),
            boxShadow:
            isSelected
                ? [
              BoxShadow(
                color:
                const Color(
                  0xFF1552EE,
                ).withOpacity(
                  0.22,
                ),
                blurRadius:
                14,
                offset:
                const Offset(
                  0,
                  5,
                ),
              ),
            ]
                : [
              BoxShadow(
                color:
                Colors.black
                    .withOpacity(
                  0.03,
                ),
                blurRadius:
                8,
                offset:
                const Offset(
                  0,
                  2,
                ),
              ),
            ],
          ),
          child: Row(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration:
                const Duration(
                  milliseconds: 160,
                ),
                child: Icon(
                  isSelected
                      ? Icons
                      .check_rounded
                      : icon,
                  key: ValueKey(
                    isSelected,
                  ),
                  size: 18,
                  color: isSelected
                      ? Colors.white
                      : const Color(
                    0xFF233B84,
                  ),
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              Text(
                label,
                style:
                TextStyle(
                  fontSize: 14,
                  fontWeight:
                  FontWeight.w700,
                  color: isSelected
                      ? Colors.white
                      : const Color(
                    0xFF07156A,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
