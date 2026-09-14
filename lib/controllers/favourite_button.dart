import 'package:flutter/material.dart';
import '../database/database_link.dart';

/// Drop this on any place card / place detail page.
/// Reads current favourite state on init, toggles on tap, and writes to
/// `favorite_places`. Silent no-op if the user isn't logged in.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.placeId,
    this.size = 22,
    this.activeColor = const Color(0xFFE0245E),
    this.inactiveColor = const Color(0xFFA2ACBA),
  });

  final String placeId;
  final double size;
  final Color activeColor;
  final Color inactiveColor;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool _isFavorite = false;
  bool _isLoading = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final userId = DatabaseLink.client.auth.currentUser?.id;
    if (userId == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final existing = await DatabaseLink.client
          .from('favorite_places')
          .select('id')
          .eq('user_id', userId)
          .eq('place_id', widget.placeId)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _isFavorite = existing != null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggle() async {
    final userId = DatabaseLink.client.auth.currentUser?.id;
    if (userId == null || _isBusy) return;

    setState(() => _isBusy = true);

    final wasFavorite = _isFavorite;

    // Optimistic UI update.
    setState(() => _isFavorite = !wasFavorite);

    try {
      if (wasFavorite) {
        await DatabaseLink.client
            .from('favorite_places')
            .delete()
            .eq('user_id', userId)
            .eq('place_id', widget.placeId);
      } else {
        await DatabaseLink.client.from('favorite_places').insert({
          'user_id': userId,
          'place_id': widget.placeId,
        });
      }
    } catch (_) {
      // Roll back on failure.
      if (!mounted) return;
      setState(() => _isFavorite = wasFavorite);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: const CircularProgressIndicator(strokeWidth: 2),
      );
    }

    return InkWell(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(widget.size),
      child: Icon(
        _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: _isFavorite ? widget.activeColor : widget.inactiveColor,
        size: widget.size,
      ),
    );
  }
}