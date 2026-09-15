import 'package:flutter/material.dart';

import '../models/travel_wishlist_models.dart';
import '../services/travel_wishlist_service.dart';
import '../travel_wishlist_theme.dart';

class TravelWishlistEditorPage extends StatefulWidget {
  const TravelWishlistEditorPage({
    super.key,
    this.existing,
  });

  final TravelWishlist? existing;

  @override
  State<TravelWishlistEditorPage> createState() =>
      _TravelWishlistEditorPageState();
}

class _TravelWishlistEditorPageState
    extends State<TravelWishlistEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;

  bool _isPublic = false;
  bool _saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();

    final existing = widget.existing;

    _titleController = TextEditingController(
      text: existing?.title ?? '',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _cityController = TextEditingController(
      text: existing?.destinationCity ?? '',
    );
    _stateController = TextEditingController(
      text: existing?.destinationState ?? '',
    );
    _isPublic = existing?.isPublic ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();

    if (title.isEmpty) {
      _message('Please enter a wishlist title.');
      return;
    }

    setState(() => _saving = true);

    try {
      String id;

      if (_editing) {
        id = widget.existing!.id;

        await TravelWishlistService.updateWishlist(
          tripId: id,
          title: title,
          description: _descriptionController.text.trim(),
          destinationCity: _cityController.text.trim(),
          destinationState: _stateController.text.trim(),
          isPublic: _isPublic,
        );
      } else {
        id = await TravelWishlistService.createWishlist(
          title: title,
          description: _descriptionController.text.trim(),
          destinationCity: _cityController.text.trim(),
          destinationState: _stateController.text.trim(),
          isPublic: _isPublic,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, id);
    } catch (e) {
      _message('Unable to save wishlist: $e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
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
      appBar: AppBar(
        backgroundColor: WishlistTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _editing ? 'Edit Wishlist' : 'Create Wishlist',
          style: WishlistTheme.title(size: 19),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: WishlistTheme.headerGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.playlist_add_rounded,
                    size: 42,
                    color: Colors.white,
                  ),
                  SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      'Build your travel playlist.\nAdd places now or later.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _field(
              controller: _titleController,
              label: 'Wishlist title',
              hint: 'Penang Heritage Weekend',
              icon: Icons.favorite_rounded,
              maxLength: 80,
            ),
            const SizedBox(height: 13),
            _field(
              controller: _descriptionController,
              label: 'Description',
              hint: 'A relaxed food and heritage plan...',
              icon: Icons.notes_rounded,
              maxLines: 4,
              maxLength: 200,
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: _field(
                    controller: _cityController,
                    label: 'City',
                    hint: 'George Town',
                    icon: Icons.location_city_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    controller: _stateController,
                    label: 'State',
                    hint: 'Penang',
                    icon: Icons.map_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              decoration: WishlistTheme.cardDecoration(),
              child: SwitchListTile(
                value: _isPublic,
                onChanged: (value) {
                  setState(() => _isPublic = value);
                },
                activeThumbColor: WishlistTheme.blue,
                title: const Text(
                  'Public wishlist',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: WishlistTheme.navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  _isPublic
                      ? 'Other users can view, save and copy it.'
                      : 'Only you can view this wishlist.',
                  style: WishlistTheme.body.copyWith(
                    fontSize: 10.8,
                  ),
                ),
                secondary: Icon(
                  _isPublic
                      ? Icons.public_rounded
                      : Icons.lock_rounded,
                  color: WishlistTheme.blue,
                ),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: WishlistTheme.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.4,
                  ),
                )
                    : Text(
                  _editing
                      ? 'Save Changes'
                      : 'Create Wishlist',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      style: const TextStyle(
        fontFamily: 'Poppins',
        color: WishlistTheme.navy,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          color: WishlistTheme.blue,
        ),
        filled: true,
        fillColor: Colors.white,
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: WishlistTheme.muted,
        ),
        hintStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: Color(0xFFA0ABC0),
          fontSize: 11.5,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(
            color: WishlistTheme.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(
            color: WishlistTheme.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(
            color: WishlistTheme.blue,
            width: 1.8,
          ),
        ),
      ),
    );
  }
}