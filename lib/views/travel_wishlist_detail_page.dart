import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/travel_wishlist_models.dart';
import '../services/travel_wishlist_service.dart';
import '../travel_wishlist_theme.dart';

import '../upcoming_trip_detail_page.dart';

class TravelWishlistDetailPage extends StatefulWidget {
  const TravelWishlistDetailPage({
    super.key,
    required this.tripId,
  });

  final String tripId;

  @override
  State<TravelWishlistDetailPage> createState() =>
      _TravelWishlistDetailPageState();
}

class _TravelWishlistDetailPageState
    extends State<TravelWishlistDetailPage> {
  bool _loading = true;
  String? _error;
  WishlistDetailData? _data;
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await TravelWishlistService.loadDetail(
        widget.tripId,
      );

      if (!mounted) return;

      setState(() {
        _data = data;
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

  Future<void> _openTripPreparation() async {
    if (_actionBusy) return;

    setState(() => _actionBusy = true);

    try {
      // Load the original trip row because UpcomingTripDetailPage
      // expects the trip fields used by the existing trip module.
      final rawTrip = await Supabase.instance.client
          .from('trips')
          .select()
          .eq('id', widget.tripId)
          .single();

      final trip = Map<String, dynamic>.from(rawTrip);

      final preferences = <String, dynamic>{
        'destination':
        trip['destination_city']?.toString() ?? '',
        'destination_state':
        trip['destination_state']?.toString() ?? '',
        'duration_days':
        trip['duration_days'],
        'travel_style':
        trip['travel_style'],
        'start_date':
        trip['start_date'],
        'end_date':
        trip['end_date'],
        'budget_min':
        trip['budget_min'],
        'budget_max':
        trip['budget_max'],
      };

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UpcomingTripDetailPage(
            trip: trip,
            preferences: preferences,
            // Figure 4 reloads the saved itinerary itself by trip id.
            itinerary: const <Map<String, dynamic>>[],
          ),
        ),
      );

      if (!mounted) return;
      await _load();
    } catch (e) {
      _message(
        'Unable to open trip preparation: '
            '${e.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() => _actionBusy = false);
      }
    }
  }

  Future<void> _toggleSave() async {
    if (_actionBusy || _data == null) return;

    setState(() => _actionBusy = true);

    try {
      final saved = await TravelWishlistService.toggleSave(
        widget.tripId,
      );

      if (!mounted) return;

      setState(() {
        _data = WishlistDetailData(
          wishlist: _data!.wishlist.copyWith(
            isSavedByMe: saved,
            saveCount: (_data!.wishlist.saveCount +
                (saved ? 1 : -1))
                .clamp(0, 999999)
                .toInt(),
          ),
          days: _data!.days,
        );
      });
    } catch (e) {
      _message('Unable to update saved wishlist: $e');
    } finally {
      if (mounted) {
        setState(() => _actionBusy = false);
      }
    }
  }

  Future<void> _copy() async {
    if (_actionBusy) return;

    setState(() => _actionBusy = true);

    try {
      final newTripId =
      await TravelWishlistService.copyWishlist(
        widget.tripId,
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            icon: const Icon(
              Icons.library_add_check_rounded,
              color: WishlistTheme.blue,
              size: 46,
            ),
            title: const Text(
              'Copied to My Wishlist',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                color: WishlistTheme.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: const Text(
              'You now own an editable copy. Changes to your copy will not affect the original.',
              textAlign: TextAlign.center,
              style: WishlistTheme.body,
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TravelWishlistDetailPage(
                            tripId: newTripId,
                          ),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: WishlistTheme.blue,
                ),
                child: const Text('View My Copy'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      _message('Unable to copy wishlist: $e');
    } finally {
      if (mounted) {
        setState(() => _actionBusy = false);
      }
    }
  }

  Future<void> _share() async {
    final data = _data;
    if (data == null) return;

    try {
      var code = data.wishlist.shareCode;

      if (!data.wishlist.isPublic) {
        code = await TravelWishlistService.setPublic(
          data.wishlist.id,
          true,
        );
        await _load();
      }

      if (!mounted) return;

      final shareText =
          'Malaysia GO Travel Wishlist\n'
          '${data.wishlist.title}\n'
          'Share Code: $code';

      await Clipboard.setData(
        ClipboardData(text: shareText),
      );

      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return SafeArea(
            child: Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.ios_share_rounded,
                    size: 42,
                    color: WishlistTheme.blue,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Wishlist Ready to Share',
                    style: WishlistTheme.title(size: 19),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'The share code has been copied. Other users can paste it into Travel Wishlist search.',
                    textAlign: TextAlign.center,
                    style: WishlistTheme.body,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      code,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        color: WishlistTheme.blue,
                        fontSize: 20,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.pop(sheetContext),
                      style: FilledButton.styleFrom(
                        backgroundColor: WishlistTheme.blue,
                      ),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      _message('Unable to share wishlist: $e');
    }
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(text),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WishlistTheme.background,
      body: SafeArea(
        child: _loading
            ? const Center(
          child: CircularProgressIndicator(
            color: WishlistTheme.blue,
          ),
        )
            : _error != null
            ? _errorView()
            : _content(),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: WishlistTheme.blue,
              size: 55,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to open wishlist',
              style: WishlistTheme.title(size: 18),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: WishlistTheme.body,
            ),
            const SizedBox(height: 15),
            FilledButton(
              onPressed: _load,
              style: FilledButton.styleFrom(
                backgroundColor: WishlistTheme.blue,
              ),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    final data = _data!;
    final wishlist = data.wishlist;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _hero(wishlist),
        ),
        SliverToBoxAdapter(
          child: _summary(data),
        ),
        if (data.allItems.isEmpty)
          SliverToBoxAdapter(
            child: _emptyPlaces(wishlist.isMine),
          )
        else
          for (final day in data.days)
            ..._daySlivers(day, wishlist.isMine),
        const SliverToBoxAdapter(
          child: SizedBox(height: 36),
        ),
      ],
    );
  }

  Widget _hero(TravelWishlist wishlist) {
    return Container(
      margin: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: WishlistTheme.headerGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x281155F5),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: wishlist.coverImageUrl.trim().isNotEmpty
                    ? Image.network(
                  wishlist.coverImageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _heroFallback(),
                )
                    : _heroFallback(),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: _roundButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => Navigator.maybePop(context),
                ),
              ),
              Positioned(
                right: 12,
                top: 12,
                child: _roundButton(
                  icon: Icons.ios_share_rounded,
                  onTap: _share,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              18,
              16,
              18,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        wishlist.title,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.white,
                          fontSize: 23,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  wishlist.description.isEmpty
                      ? 'A Malaysia GO travel wishlist.'
                      : wishlist.description,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Color(0xFFE6F2FF),
                    fontSize: 11.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.white,
                      backgroundImage:
                      wishlist.creatorAvatarUrl.trim().isNotEmpty
                          ? NetworkImage(
                        wishlist.creatorAvatarUrl,
                      )
                          : null,
                      child: wishlist.creatorAvatarUrl.trim().isEmpty
                          ? const Icon(
                        Icons.person_rounded,
                        color: WishlistTheme.blue,
                        size: 18,
                      )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'by ${wishlist.creatorName}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (wishlist.isMine) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                      _actionBusy ? null : _openTripPreparation,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: WishlistTheme.blue,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(
                        Icons.luggage_rounded,
                      ),
                      label: const Text(
                        'Manage This Trip',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],

                if (!wishlist.isMine) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                          _actionBusy ? null : _toggleSave,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(
                              color: Colors.white,
                            ),
                            minimumSize:
                            const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(16),
                            ),
                          ),
                          icon: Icon(
                            wishlist.isSavedByMe
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                          ),
                          label: Text(
                            wishlist.isSavedByMe
                                ? 'Saved'
                                : 'Save',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _actionBusy ? null : _copy,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: WishlistTheme.blue,
                            minimumSize:
                            const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(
                            Icons.library_add_rounded,
                          ),
                          label: const Text(
                            'Copy',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFB9D9FF),
            Color(0xFFEAF4FF),
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.travel_explore_rounded,
          size: 80,
          color: WishlistTheme.blue,
        ),
      ),
    );
  }

  Widget _roundButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.93),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(
          icon,
          color: WishlistTheme.blue,
        ),
      ),
    );
  }

  Widget _summary(WishlistDetailData data) {
    final totalCost = data.allItems.fold<double>(
      0,
          (sum, item) => sum + item.entryFee,
    );
    final totalMinutes = data.allItems.fold<int>(
      0,
          (sum, item) => sum + item.visitMinutes,
    );
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    final time = hours == 0
        ? '${mins}m'
        : mins == 0
        ? '${hours}h'
        : '${hours}h ${mins}m';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ),
      decoration: WishlistTheme.cardDecoration(),
      child: Row(
        children: [
          _stat(
            Icons.place_rounded,
            '${data.allItems.length}',
            'Places',
          ),
          _divider(),
          _stat(
            Icons.schedule_rounded,
            time,
            'Visit time',
          ),
          _divider(),
          _stat(
            Icons.payments_rounded,
            'RM${totalCost.toStringAsFixed(0)}',
            'Entry fees',
          ),
          _divider(),
          _stat(
            Icons.bookmark_rounded,
            '${data.wishlist.saveCount}',
            'Saves',
          ),
        ],
      ),
    );
  }

  Widget _stat(
      IconData icon,
      String value,
      String label,
      ) {
    return Expanded(
      child: Column(
        children: [
          Icon(
            icon,
            size: 20,
            color: WishlistTheme.blue,
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: WishlistTheme.navy,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: WishlistTheme.muted,
              fontSize: 8.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 36,
      color: WishlistTheme.border,
    );
  }

  List<Widget> _daySlivers(
      WishlistDay day,
      bool isMine,
      ) {
    if (day.items.isEmpty) return [];

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            10,
            16,
            8,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: WishlistTheme.blue,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'DAY ${day.dayNumber}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  day.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WishlistTheme.title(size: 15),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverList.separated(
        itemCount: day.items.length,
        separatorBuilder: (_, __) =>
        const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = day.items[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _placeCard(
              item,
              index + 1,
              isMine,
            ),
          );
        },
      ),
    ];
  }

  Widget _placeCard(
      WishlistPlaceItem item,
      int number,
      bool isMine,
      ) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: WishlistTheme.cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: WishlistTheme.blue,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 74,
              height: 74,
              color: const Color(0xFFE4EFFF),
              child: item.imageUrl.trim().isNotEmpty
                  ? Image.network(
                item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                const Icon(
                  Icons.place_rounded,
                  color: WishlistTheme.blue,
                ),
              )
                  : const Icon(
                Icons.place_rounded,
                color: WishlistTheme.blue,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: WishlistTheme.title(size: 13.5),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (item.city.isNotEmpty) item.city,
                    if (item.state.isNotEmpty) item.state,
                  ].join(', '),
                  style: WishlistTheme.body.copyWith(
                    fontSize: 10.2,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.visitMinutes} min · '
                      'RM${item.entryFee.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: WishlistTheme.blue,
                    fontSize: 10.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyPlaces(bool isMine) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const Icon(
            Icons.playlist_add_rounded,
            size: 56,
            color: WishlistTheme.blue,
          ),
          const SizedBox(height: 10),
          Text(
            isMine
                ? 'No places in this trip yet'
                : 'No places added yet',
            style: WishlistTheme.title(size: 17),
          ),
          const SizedBox(height: 5),
          Text(
            isMine
                ? 'This wishlist reads places directly from the existing itinerary table.'
                : 'The creator has not added any places yet.',
            textAlign: TextAlign.center,
            style: WishlistTheme.body,
          ),
        ],
      ),
    );
  }
}