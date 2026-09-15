import 'package:flutter/material.dart';

import '../models/travel_wishlist_models.dart';
import '../services/travel_wishlist_service.dart';
import '../travel_wishlist_theme.dart';

/// Call this from an existing Place Detail / Explore page:
///
/// await showTravelWishlistAddPlaceSheet(
///   context,
///   placeId: place.id,
///   placeName: place.name,
/// );
Future<bool> showTravelWishlistAddPlaceSheet(
    BuildContext context, {
      required String placeId,
      required String placeName,
    }) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddPlaceToWishlistSheet(
      placeId: placeId,
      placeName: placeName,
    ),
  );

  return result == true;
}

class _AddPlaceToWishlistSheet extends StatefulWidget {
  const _AddPlaceToWishlistSheet({
    required this.placeId,
    required this.placeName,
  });

  final String placeId;
  final String placeName;

  @override
  State<_AddPlaceToWishlistSheet> createState() =>
      _AddPlaceToWishlistSheetState();
}

class _AddPlaceToWishlistSheetState
    extends State<_AddPlaceToWishlistSheet> {
  bool _loading = true;
  String? _addingId;
  List<TravelWishlist> _wishlists = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data =
      await TravelWishlistService.loadMyWishlists();

      if (!mounted) return;

      setState(() {
        _wishlists = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _add(TravelWishlist wishlist) async {
    setState(() => _addingId = wishlist.id);

    try {
      await TravelWishlistService.addPlace(
        tripId: wishlist.id,
        placeId: widget.placeId,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      final msg = e.toString().contains(
        'PLACE_ALREADY_IN_WISHLIST',
      )
          ? '${widget.placeName} is already in ${wishlist.title}.'
          : 'Unable to add place: $e';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(msg),
        ),
      );

      setState(() => _addingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(14),
        constraints: BoxConstraints(
          maxHeight:
          MediaQuery.sizeOf(context).height * 0.72,
        ),
        decoration: BoxDecoration(
          color: WishlistTheme.background,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFC9D4E5),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                18,
                18,
                18,
                10,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.playlist_add_rounded,
                    color: WishlistTheme.blue,
                    size: 31,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add to Wishlist',
                          style: WishlistTheme.title(
                            size: 18,
                          ),
                        ),
                        Text(
                          widget.placeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: WishlistTheme.body,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: _loading
                  ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(
                    color: WishlistTheme.blue,
                  ),
                ),
              )
                  : _wishlists.isEmpty
                  ? Padding(
                padding: const EdgeInsets.all(26),
                child: Text(
                  'Create a Travel Wishlist first, then add this place.',
                  textAlign: TextAlign.center,
                  style: WishlistTheme.body,
                ),
              )
                  : ListView.separated(
                shrinkWrap: true,
                padding:
                const EdgeInsets.fromLTRB(
                  14,
                  4,
                  14,
                  18,
                ),
                itemCount: _wishlists.length,
                separatorBuilder: (_, __) =>
                const SizedBox(height: 9),
                itemBuilder: (context, index) {
                  final wishlist =
                  _wishlists[index];

                  return Material(
                    color: Colors.white,
                    borderRadius:
                    BorderRadius.circular(18),
                    child: ListTile(
                      onTap: _addingId == null
                          ? () =>
                          _add(wishlist)
                          : null,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          18,
                        ),
                      ),
                      leading: CircleAvatar(
                        backgroundColor:
                        const Color(
                          0xFFE5EFFF,
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color:
                          WishlistTheme.blue,
                        ),
                      ),
                      title: Text(
                        wishlist.title,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color:
                          WishlistTheme.navy,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${wishlist.placeCount} places · ${wishlist.locationLabel}',
                        style: WishlistTheme.body
                            .copyWith(
                          fontSize: 10,
                        ),
                      ),
                      trailing:
                      _addingId ==
                          wishlist.id
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                        CircularProgressIndicator(
                          strokeWidth:
                          2,
                          color:
                          WishlistTheme
                              .blue,
                        ),
                      )
                          : const Icon(
                        Icons
                            .add_circle_rounded,
                        color:
                        WishlistTheme
                            .blue,
                      ),
                    ),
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