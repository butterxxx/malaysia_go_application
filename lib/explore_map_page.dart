import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/place_explore_service.dart';
import '../place_detail_page.dart';

class ExploreMapPage extends StatefulWidget {
  final String initialSearch;

  const ExploreMapPage({
    super.key,
    this.initialSearch = '',
  });

  @override
  State<ExploreMapPage> createState() => _ExploreMapPageState();
}

class _ExploreMapPageState extends State<ExploreMapPage> {
  static const navy = Color(0xFF07195B);
  static const blue = Color(0xFF1478F2);
  static const purple = Color(0xFF9C5CFF);
  static const orange = Color(0xFFFF9D37);
  static const green = Color(0xFF42B84F);
  static const grey = Color(0xFF74809D);

  final service = PlaceExploreService();
  final controller = MapController();
  final searchController = TextEditingController();

  Timer? _debounce;

  bool loading = true;
  bool searching = false;
  bool locationAvailable = false;
  String? error;

  double? currentLat;
  double? currentLng;

  ExploreFilterState filters = const ExploreFilterState();

  List<ExplorePlace> curatedPlaces = [];
  List<ExplorePlace> livePlaces = [];
  List<ExplorePlace> searchPlaces = [];
  List<ExplorePlace> visiblePlaces = [];

  String get _geoapifyKey =>
      (dotenv.env['GEOAPIFY_API_KEY'] ?? '').trim();

  String get _tileUrl => _geoapifyKey.isNotEmpty
      ? 'https://maps.geoapify.com/v1/tile/osm-bright/{z}/{x}/{y}.png?apiKey=$_geoapifyKey'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  @override
  void initState() {
    super.initState();
    searchController.text = widget.initialSearch;
    searchController.addListener(_onSearchChanged);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.removeListener(_onSearchChanged);
    searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final position = await service.getCurrentPosition();

      currentLat = position?.latitude;
      currentLng = position?.longitude;
      locationAvailable = position != null;

      final fallback = const LatLng(
        5.4162,
        100.3360,
      );

      final centerLat = currentLat ?? fallback.latitude;
      final centerLng = currentLng ?? fallback.longitude;

      curatedPlaces = await service.loadCuratedPlaces(
        currentLatitude: centerLat,
        currentLongitude: centerLng,
      );

      livePlaces = await service.loadLivePlaces(
        centerLat: centerLat,
        centerLng: centerLng,
        filters: filters,
      );

      if (widget.initialSearch.trim().isNotEmpty) {
        await _runTextSearch(widget.initialSearch);
      } else {
        _rebuildVisible();
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        controller.move(
          LatLng(centerLat, centerLng),
          13.2,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  void _onSearchChanged() {
    _debounce?.cancel();

    _debounce = Timer(
      const Duration(milliseconds: 550),
          () async {
        if (!mounted) return;
        final q = searchController.text.trim();

        if (q.isEmpty) {
          searchPlaces = [];
          _rebuildVisible();
          return;
        }

        await _runTextSearch(q);
      },
    );
  }

  Future<void> _runTextSearch(String query) async {
    if (!mounted) return;

    setState(() {
      searching = true;
      error = null;
    });

    final fallback = const LatLng(
      5.4162,
      100.3360,
    );

    final centerLat = currentLat ?? fallback.latitude;
    final centerLng = currentLng ?? fallback.longitude;

    try {
      // This returns many branch locations, e.g. multiple "ZUS Coffee" outlets.
      searchPlaces = await service.searchLiveByText(
        query: query,
        centerLat: centerLat,
        centerLng: centerLng,
        radiusKm: filters.radiusKm < 30 ? 50 : filters.radiusKm,
        limit: 60,
      );

      final localMatches = service.applyFilters(
        places: curatedPlaces,
        filters: filters.copyWith(
          categories: const {},
        ),
        query: query,
      );

      final merged = service.mergeAndDedupe(
        localMatches,
        searchPlaces,
      );

      merged.sort((a, b) =>
          (a.distanceKm ?? double.infinity)
              .compareTo(b.distanceKm ?? double.infinity));

      if (!mounted) return;

      setState(() {
        visiblePlaces = merged;
      });

      if (merged.isNotEmpty) {
        final first = merged.first;
        if (first.latitude != null && first.longitude != null) {
          controller.move(
            LatLng(first.latitude!, first.longitude!),
            12.5,
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => searching = false);
      }
    }
  }

  Future<void> _reloadLiveForFilters() async {
    final fallback = const LatLng(
      5.4162,
      100.3360,
    );

    final centerLat = currentLat ?? fallback.latitude;
    final centerLng = currentLng ?? fallback.longitude;

    setState(() => loading = true);

    try {
      livePlaces = await service.loadLivePlaces(
        centerLat: centerLat,
        centerLng: centerLng,
        filters: filters,
      );

      if (searchController.text.trim().isNotEmpty) {
        await _runTextSearch(searchController.text.trim());
      } else {
        _rebuildVisible();
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _rebuildVisible() {
    final merged = service.mergeAndDedupe(
      curatedPlaces,
      livePlaces,
    );

    final result = service.applyFilters(
      places: merged,
      filters: filters,
      query: searchController.text,
    );

    if (!mounted) return;

    setState(() {
      visiblePlaces = result;
    });
  }

  LatLng get _mapCenter {
    if (currentLat != null && currentLng != null) {
      return LatLng(currentLat!, currentLng!);
    }

    if (visiblePlaces.isNotEmpty &&
        visiblePlaces.first.latitude != null &&
        visiblePlaces.first.longitude != null) {
      return LatLng(
        visiblePlaces.first.latitude!,
        visiblePlaces.first.longitude!,
      );
    }

    return const LatLng(
      5.4162,
      100.3360,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFCFF),
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            _searchRow(),
            _quickCategoryRow(),
            Expanded(
              child: loading
                  ? const Center(
                child: CircularProgressIndicator(),
              )
                  : error != null && visiblePlaces.isEmpty
                  ? _errorState()
                  : _mapAndRecommendations(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        18,
        12,
        18,
        12,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: navy,
              side: const BorderSide(
                color: Color(0xFFE7EBF3),
              ),
            ),
            icon: const Icon(
              Icons.arrow_back_rounded,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Explore Map',
                  style: TextStyle(
                    color: navy,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Discover places around you ✨',
                  style: TextStyle(
                    color: grey,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${visiblePlaces.length} places',
              style: const TextStyle(
                color: blue,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        18,
        0,
        18,
        12,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText:
                'Search attractions, food, places...',
                hintStyle: const TextStyle(
                  color: grey,
                  fontSize: 13,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: navy,
                ),
                suffixIcon: searching
                    ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  ),
                )
                    : searchController.text.isEmpty
                    ? null
                    : IconButton(
                  onPressed: () {
                    searchController.clear();
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                  ),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 17,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(
                    color: Color(0xFFE6EBF3),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(
                    color: Color(0xFFE6EBF3),
                  ),
                ),
              ),
              onSubmitted: (value) async {
                final q = value.trim();
                if (q.isNotEmpty) {
                  await _runTextSearch(q);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _showFilters,
              icon: const Icon(
                Icons.tune_rounded,
              ),
              label: const Text('Filters'),
              style: OutlinedButton.styleFrom(
                foregroundColor: blue,
                side: const BorderSide(
                  color: Color(0xFFDCE7F8),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickCategoryRow() {
    const values = [
      ('Attraction', Icons.account_balance_rounded),
      ('Food', Icons.restaurant_rounded),
      ('Shopping', Icons.shopping_bag_rounded),
      ('Nature', Icons.park_rounded),
      ('Culture', Icons.museum_rounded),
      ('Transport', Icons.directions_bus_rounded),
    ];

    return SizedBox(
      height: 53,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
        ),
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final item = values[index];
          final selected = filters.categories.contains(item.$1);

          return FilterChip(
            selected: selected,
            showCheckmark: false,
            avatar: Icon(
              item.$2,
              size: 17,
              color: selected ? Colors.white : navy,
            ),
            label: Text(item.$1),
            onSelected: (value) {
              final next = {...filters.categories};

              if (value) {
                next.add(item.$1);
              } else {
                next.remove(item.$1);
              }

              if (next.isEmpty) {
                next.add('Attraction');
              }

              setState(() {
                filters = filters.copyWith(
                  categories: next,
                );
              });

              _reloadLiveForFilters();
            },
            selectedColor: blue,
            backgroundColor: Colors.white,
            side: BorderSide(
              color: selected
                  ? blue
                  : const Color(0xFFE2E7F0),
            ),
            labelStyle: TextStyle(
              color: selected ? Colors.white : navy,
              fontWeight: FontWeight.w700,
            ),
          );
        },
      ),
    );
  }

  Widget _mapAndRecommendations() {
    return Stack(
      children: [
        FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: _mapCenter,
            initialZoom: 13.2,
            minZoom: 3,
            maxZoom: 19,
          ),
          children: [
            TileLayer(
              urlTemplate: _tileUrl,
              userAgentPackageName:
              'com.malaysiago.malaysia_go_application',
              maxZoom: 20,
            ),
            MarkerLayer(
              markers: [
                if (currentLat != null && currentLng != null)
                  Marker(
                    point: LatLng(
                      currentLat!,
                      currentLng!,
                    ),
                    width: 50,
                    height: 50,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: blue,
                          width: 3,
                        ),
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: blue,
                      ),
                    ),
                  ),

                // Intentionally much higher than the previous 80-marker cap.
                ...visiblePlaces
                    .where((p) =>
                p.latitude != null && p.longitude != null)
                    .take(250)
                    .map(
                      (place) => Marker(
                    point: LatLng(
                      place.latitude!,
                      place.longitude!,
                    ),
                    width: 42,
                    height: 42,
                    child: GestureDetector(
                      onTap: () => _openPlace(place),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(.14),
                              blurRadius: 7,
                            ),
                          ],
                        ),
                        child: Icon(
                          _iconFor(place),
                          color: _colorFor(place),
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

        Positioned(
          left: 14,
          top: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.94),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.08),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Text(
              searchController.text.trim().isEmpty
                  ? '${visiblePlaces.length} nearby places'
                  : '${visiblePlaces.length} results for "${searchController.text.trim()}"',
              style: const TextStyle(
                color: navy,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),

        Positioned(
          right: 16,
          bottom: 208,
          child: FloatingActionButton.small(
            heroTag: 'explore-current-location-v2',
            onPressed: () {
              if (currentLat != null && currentLng != null) {
                controller.move(
                  LatLng(
                    currentLat!,
                    currentLng!,
                  ),
                  14,
                );
              }
            },
            backgroundColor: Colors.white,
            foregroundColor: navy,
            child: const Icon(
              Icons.my_location_rounded,
            ),
          ),
        ),

        Positioned(
          left: 16,
          right: 16,
          bottom: 14,
          child: _recommendations(),
        ),

        if (!locationAvailable)
          Positioned(
            left: 18,
            right: 18,
            top: 48,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Location unavailable — using Penang centre for discovery.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: navy,
                  fontSize: 10,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _recommendations() {
    final recommendations = visiblePlaces.take(12).toList();

    return Container(
      height: 180,
      padding: const EdgeInsets.fromLTRB(
        12,
        12,
        12,
        10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Nearby Recommendations',
                style: TextStyle(
                  color: navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '${visiblePlaces.length} found',
                style: const TextStyle(
                  color: blue,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: recommendations.isEmpty
                ? const Center(
              child: Text(
                'No places match your search/filter.',
                style: TextStyle(
                  color: grey,
                  fontSize: 11,
                ),
              ),
            )
                : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recommendations.length,
              separatorBuilder: (_, __) =>
              const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final place = recommendations[index];
                return _placeCard(place);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeCard(ExplorePlace place) {
    return GestureDetector(
      onTap: () => _openPlace(place),
      child: SizedBox(
        width: 170,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFBFCFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE7EBF3),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: double.infinity,
                child: ClipRRect(
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(15),
                  ),
                  child: place.imageUrl.isNotEmpty
                      ? Image.network(
                    place.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _imageFallback(place),
                  )
                      : _imageFallback(place),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        place.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: navy,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        place.categoryLabel,
                        style: const TextStyle(
                          color: grey,
                          fontSize: 9.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.distanceKm != null
                            ? '${place.distanceKm!.toStringAsFixed(1)} km'
                            : place.source == 'supabase'
                            ? 'Curated'
                            : 'Live result',
                        style: const TextStyle(
                          color: blue,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageFallback(ExplorePlace place) {
    return Container(
      color: const Color(0xFFEAF2FF),
      alignment: Alignment.center,
      child: Icon(
        _iconFor(place),
        color: _colorFor(place),
        size: 30,
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.redAccent,
              size: 40,
            ),
            const SizedBox(height: 10),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 11,
              ),
            ),
            TextButton(
              onPressed: _load,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPlace(ExplorePlace place) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaceDetailPage(
          place: place,
          currentLatitude: currentLat,
          currentLongitude: currentLng,
        ),
      ),
    );
  }

  Future<void> _showFilters() async {
    var draft = filters;

    final result = await showModalBottomSheet<ExploreFilterState>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            const allCategories = [
              'Attraction',
              'Food',
              'Shopping',
              'Nature',
              'Culture',
              'Entertainment',
              'Transport',
              'Accommodation',
            ];

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Explore Filters',
                        style: TextStyle(
                          color: navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Place Types',
                        style: TextStyle(
                          color: navy,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: allCategories.map((category) {
                          final selected =
                          draft.categories.contains(category);

                          return FilterChip(
                            selected: selected,
                            label: Text(category),
                            onSelected: (value) {
                              final next = {...draft.categories};

                              if (value) {
                                next.add(category);
                              } else {
                                next.remove(category);
                              }

                              setSheetState(() {
                                draft = draft.copyWith(
                                  categories: next,
                                );
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Search Radius',
                        style: TextStyle(
                          color: navy,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [2.0, 5.0, 10.0, 20.0, 50.0].map((km) {
                          return ChoiceChip(
                            selected: draft.radiusKm == km,
                            label: Text('${km.toInt()} km'),
                            onSelected: (_) {
                              setSheetState(() {
                                draft = draft.copyWith(
                                  radiusKm: km,
                                );
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Include live places from Geoapify',
                          style: TextStyle(
                            color: navy,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: const Text(
                          'Adds many places that are not yet saved in Supabase.',
                          style: TextStyle(
                            color: grey,
                            fontSize: 10.5,
                          ),
                        ),
                        value: draft.includeLivePlaces,
                        onChanged: (value) {
                          setSheetState(() {
                            draft = draft.copyWith(
                              includeLivePlaces: value,
                            );
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                              draft,
                            );
                          },
                          child: const Text(
                            'Apply Filters',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null) return;

    setState(() {
      filters = result;
    });

    await _reloadLiveForFilters();
  }

  IconData _iconFor(ExplorePlace place) {
    switch (place.categoryLabel) {
      case 'Food':
        return Icons.restaurant_rounded;
      case 'Transport':
        return Icons.directions_bus_rounded;
      case 'Shopping':
        return Icons.shopping_bag_rounded;
      case 'Nature':
        return Icons.park_rounded;
      case 'Culture':
        return Icons.museum_rounded;
      case 'Entertainment':
        return Icons.attractions_rounded;
      case 'Accommodation':
        return Icons.hotel_rounded;
      default:
        return Icons.location_on_rounded;
    }
  }

  Color _colorFor(ExplorePlace place) {
    switch (place.categoryLabel) {
      case 'Food':
        return orange;
      case 'Transport':
        return green;
      case 'Shopping':
        return const Color(0xFFE84E8A);
      case 'Nature':
        return const Color(0xFF43A047);
      case 'Culture':
        return purple;
      case 'Entertainment':
        return const Color(0xFFE53935);
      case 'Accommodation':
        return const Color(0xFF6D4C41);
      default:
        return blue;
    }
  }
}
