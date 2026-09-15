import 'package:flutter/material.dart';

import 'travel_wishlist_detail_page.dart';
import '../models/travel_wishlist_models.dart';
import '../services/travel_wishlist_service.dart';
import '../travel_wishlist_theme.dart';

class TravelWishlistPage extends StatefulWidget {
  const TravelWishlistPage({
    super.key,
    this.initialTab = 0,
  });

  final int initialTab;

  @override
  State<TravelWishlistPage> createState() =>
      _TravelWishlistPageState();
}

class _TravelWishlistPageState extends State<TravelWishlistPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController =
  TextEditingController();

  bool _loading = true;
  String? _error;

  List<TravelWishlist> _my = [];
  List<TravelWishlist> _saved = [];
  List<TravelWishlist> _explore = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2).toInt(),
    );
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        TravelWishlistService.loadMyWishlists(),
        TravelWishlistService.loadSavedWishlists(),
        TravelWishlistService.loadExploreWishlists(),
      ]);

      if (!mounted) return;

      setState(() {
        _my = results[0];
        _saved = results[1];
        _explore = results[2];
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

  Future<void> _open(TravelWishlist wishlist) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TravelWishlistDetailPage(
          tripId: wishlist.id,
        ),
      ),
    );

    await _load();
  }

  List<TravelWishlist> _filter(
      List<TravelWishlist> input,
      ) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return input;

    return input.where((w) {
      return [
        w.title,
        w.locationLabel,
        w.creatorName,
        w.description,
        w.shareCode,
      ].join(' ').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WishlistTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildSearch(),
            const SizedBox(height: 10),
            _buildTabs(),
            Expanded(
              child: _loading
                  ? const Center(
                child: CircularProgressIndicator(
                  color: WishlistTheme.blue,
                ),
              )
                  : _error != null
                  ? _buildError()
                  : TabBarView(
                controller: _tabController,
                children: [
                  _WishlistList(
                    items: _filter(_my),
                    emptyTitle: 'No travel plans yet',
                    emptyMessage:
                    'Your existing trip plans will automatically appear here.',
                    onOpen: _open,
                  ),
                  _WishlistList(
                    items: _filter(_saved),
                    emptyTitle: 'No saved travel plans yet',
                    emptyMessage:
                    'Save public travel plans from Explore, just like saving a playlist.',
                    onOpen: _open,
                  ),
                  _WishlistList(
                    items: _filter(_explore),
                    emptyTitle: 'No shared travel plans yet',
                    emptyMessage:
                    'Trips shared by other users will appear here. Save them or copy one into your own plan.',
                    onOpen: _open,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        gradient: WishlistTheme.headerGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x261155F5),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Material(
            color: Colors.white.withValues(alpha: 0.16),
            shape: const CircleBorder(),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Travel Wishlist',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Plan · Save · Copy · Share',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Color(0xFFE8F3FF),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.favorite_rounded,
            color: Color(0xFFFFD45E),
            size: 30,
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(
          fontFamily: 'Poppins',
          color: WishlistTheme.navy,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: 'Search title, city or share code',
          hintStyle: const TextStyle(
            fontFamily: 'Poppins',
            color: Color(0xFF8B98B2),
            fontSize: 12,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: WishlistTheme.blue,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
            onPressed: () {
              _searchController.clear();
              setState(() {});
            },
            icon: const Icon(Icons.close_rounded),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
          const EdgeInsets.symmetric(vertical: 14),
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
    );
  }

  Widget _buildTabs() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: WishlistTheme.blue,
          borderRadius: BorderRadius.circular(14),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: WishlistTheme.navy,
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        tabs: const [
          Tab(text: 'My Plans'),
          Tab(text: 'Saved Plans'),
          Tab(text: 'Explore'),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: WishlistTheme.blue,
              size: 58,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load wishlists',
              style: WishlistTheme.title(size: 18),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: WishlistTheme.body,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                backgroundColor: WishlistTheme.blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishlistList extends StatelessWidget {
  const _WishlistList({
    required this.items,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onOpen,
  });

  final List<TravelWishlist> items;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<TravelWishlist> onOpen;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 86,
                height: 86,
                decoration: const BoxDecoration(
                  color: Color(0xFFE6F0FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.luggage_rounded,
                  size: 42,
                  color: WishlistTheme.blue,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                emptyTitle,
                textAlign: TextAlign.center,
                style: WishlistTheme.title(size: 18),
              ),
              const SizedBox(height: 7),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: WishlistTheme.body,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: WishlistTheme.blue,
      onRefresh: () async {},
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 30),
        itemCount: items.length,
        separatorBuilder: (_, __) =>
        const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return _WishlistCard(
            item: item,
            onTap: () => onOpen(item),
          );
        },
      ),
    );
  }
}

class _WishlistCard extends StatelessWidget {
  const _WishlistCard({
    required this.item,
    required this.onTap,
  });

  final TravelWishlist item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: WishlistTheme.cardDecoration(),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _cover(),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: WishlistTheme.title(size: 15.5),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          item.isPublic
                              ? Icons.public_rounded
                              : Icons.lock_rounded,
                          size: 17,
                          color: item.isPublic
                              ? WishlistTheme.green
                              : const Color(0xFF8A96AE),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.isMine
                          ? item.locationLabel
                          : '${item.creatorName} · ${item.locationLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: WishlistTheme.body.copyWith(
                        fontSize: 10.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        _chip(
                          Icons.place_rounded,
                          '${item.placeCount} places',
                        ),
                        _chip(
                          Icons.schedule_rounded,
                          item.visitTimeLabel,
                        ),
                        _chip(
                          Icons.bookmark_rounded,
                          '${item.saveCount} saves',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.chevron_right_rounded,
                color: WishlistTheme.blue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cover() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 92,
        height: 92,
        color: const Color(0xFFE4EFFF),
        child: item.coverImageUrl.trim().isNotEmpty
            ? Image.network(
          item.coverImageUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return const Center(
      child: Icon(
        Icons.travel_explore_rounded,
        size: 40,
        color: WishlistTheme.blue,
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F6FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: WishlistTheme.blue,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: WishlistTheme.navy,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}