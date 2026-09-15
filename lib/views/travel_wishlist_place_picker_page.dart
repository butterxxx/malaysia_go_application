import 'package:flutter/material.dart';

import '../models/travel_wishlist_models.dart';
import '../services/travel_wishlist_service.dart';
import '../travel_wishlist_theme.dart';

class TravelWishlistPlacePickerPage extends StatefulWidget {
  const TravelWishlistPlacePickerPage({
    super.key,
    required this.tripId,
  });

  final String tripId;

  @override
  State<TravelWishlistPlacePickerPage> createState() =>
      _TravelWishlistPlacePickerPageState();
}

class _TravelWishlistPlacePickerPageState
    extends State<TravelWishlistPlacePickerPage> {
  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  String? _error;
  List<WishlistPlaceSearchResult> _places = [];
  final Set<String> _adding = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await TravelWishlistService.searchPlaces(
        _search.text,
      );

      if (!mounted) return;

      setState(() {
        _places = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _add(
      WishlistPlaceSearchResult place,
      ) async {
    setState(() => _adding.add(place.id));

    try {
      await TravelWishlistService.addPlace(
        tripId: widget.tripId,
        placeId: place.id,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            '${place.name} added to your wishlist.',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      final message = e.toString().contains(
        'PLACE_ALREADY_IN_WISHLIST',
      )
          ? 'This place is already in your wishlist.'
          : 'Unable to add place: $e';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _adding.remove(place.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WishlistTheme.background,
      appBar: AppBar(
        backgroundColor: WishlistTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Add a Place',
          style: WishlistTheme.title(size: 19),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: TextField(
              controller: _search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search place, city or type',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: WishlistTheme.blue,
                ),
                suffixIcon: IconButton(
                  onPressed: _load,
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    color: WishlistTheme.blue,
                  ),
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(
                    color: WishlistTheme.border,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(
                    color: WishlistTheme.border,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
              child: CircularProgressIndicator(
                color: WishlistTheme.blue,
              ),
            )
                : _error != null
                ? Center(
              child: Text(
                _error!,
                textAlign: TextAlign.center,
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                14,
                4,
                14,
                30,
              ),
              itemCount: _places.length,
              separatorBuilder: (_, __) =>
              const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final place = _places[index];
                return _PlaceCard(
                  place: place,
                  adding: _adding.contains(place.id),
                  onAdd: () => _add(place),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.adding,
    required this.onAdd,
  });

  final WishlistPlaceSearchResult place;
  final bool adding;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: WishlistTheme.cardDecoration(),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 82,
              height: 82,
              color: const Color(0xFFE4EFFF),
              child: place.imageUrl.trim().isNotEmpty
                  ? Image.network(
                place.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    _fallback(),
              )
                  : _fallback(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: WishlistTheme.title(size: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (place.city.isNotEmpty) place.city,
                    if (place.state.isNotEmpty) place.state,
                  ].join(', '),
                  style: WishlistTheme.body.copyWith(
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${place.averageVisitMinutes} min · '
                      'RM ${place.entryFee.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: WishlistTheme.blue,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: adding ? null : onAdd,
            style: FilledButton.styleFrom(
              backgroundColor: WishlistTheme.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
              ),
            ),
            child: adding
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : const Text(
              'Add',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback() {
    return const Center(
      child: Icon(
        Icons.place_rounded,
        color: WishlistTheme.blue,
        size: 34,
      ),
    );
  }
}