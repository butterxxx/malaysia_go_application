import 'package:flutter/material.dart';
import '../database/database_link.dart';
import 'favourite_button.dart';

class FavoritePlacesPage extends StatefulWidget {
  const FavoritePlacesPage({super.key});

  @override
  State<FavoritePlacesPage> createState() => _FavoritePlacesPageState();
}

class _FavoritePlacesPageState extends State<FavoritePlacesPage> {
  static const Color deepBlue = Color(0xFF064A86);
  static const Color navy = Color(0xFF102257);
  static const Color greyText = Color(0xFF7A8499);
  static const Color softBlue = Color(0xFFF3F8FF);

  bool _isLoading = true;
  List<Map<String, dynamic>> _favorites = [];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    setState(() => _isLoading = true);

    final userId = DatabaseLink.client.auth.currentUser?.id;
    if (userId == null) {
      if (!mounted) return;
      setState(() {
        _favorites = [];
        _isLoading = false;
      });
      return;
    }

    try {
      final rows = await DatabaseLink.client
          .from('favorite_places')
          .select(
        'id, place_id, created_at, '
            'places(id, name, city, image_url, rating, entry_fee)',
      )
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _favorites = List<Map<String, dynamic>>.from(rows);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Favorites load error: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  margin: const EdgeInsets.only(left: 20),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.07),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded, color: deepBlue),
                  ),
                ),
                const Expanded(
                  child: Text(
                    'Favourite Places',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: navy,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 46 + 20),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: _isLoading
                  ? const Center(
                child: CircularProgressIndicator(color: deepBlue),
              )
                  : _favorites.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                color: deepBlue,
                onRefresh: _loadFavorites,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: _favorites.length,
                  separatorBuilder: (_, __) =>
                  const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _buildPlaceCard(_favorites[index]);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: softBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.favorite_border_rounded,
                color: deepBlue,
                size: 40,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No favourites yet',
              style: TextStyle(
                color: navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap the heart icon on any place to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: greyText, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceCard(Map<String, dynamic> favorite) {
    final place = favorite['places'] as Map<String, dynamic>?;
    final String name = place?['name']?.toString() ?? 'Unknown place';
    final String city = place?['city']?.toString() ?? '';
    final String? imageUrl = place?['image_url']?.toString();
    final dynamic ratingValue = place?['rating'];
    final String rating = ratingValue == null
        ? '—'
        : double.tryParse(ratingValue.toString())?.toStringAsFixed(1) ?? '—';
    final String placeId = favorite['place_id'].toString();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5EAF1)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 64,
                height: 64,
                child: (imageUrl != null && imageUrl.trim().isNotEmpty)
                    ? Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: softBlue,
                    child: const Icon(Icons.place_rounded,
                        color: deepBlue),
                  ),
                )
                    : Container(
                  color: softBlue,
                  child: const Icon(Icons.place_rounded, color: deepBlue),
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: navy,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (city.isNotEmpty) ...[
                        const Icon(Icons.location_on_rounded,
                            size: 13, color: greyText),
                        const SizedBox(width: 2),
                        Text(city,
                            style: const TextStyle(
                                color: greyText, fontSize: 11.5)),
                        const SizedBox(width: 10),
                      ],
                      const Icon(Icons.star_rounded,
                          size: 14, color: Color(0xFFFFB51B)),
                      const SizedBox(width: 2),
                      Text(rating,
                          style: const TextStyle(
                              color: greyText, fontSize: 11.5)),
                    ],
                  ),
                ],
              ),
            ),
            FavoriteButton(
              placeId: placeId,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}