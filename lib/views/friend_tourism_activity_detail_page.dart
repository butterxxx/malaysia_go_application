import 'package:flutter/material.dart';

import '../models/friends_model.dart';

class FriendTourismActivityDetailPage extends StatelessWidget {
  final FriendTourismActivity activity;

  const FriendTourismActivityDetailPage({super.key, required this.activity});

  static const Color navy = Color(0xFF102257);
  static const Color deepBlue = Color(0xFF064A86);
  static const Color grey = Color(0xFF75809D);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FD),
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heroCard(),
                    const SizedBox(height: 18),
                    _informationCard(),
                    if (activity.description != null && activity.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _descriptionCard(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: deepBlue),
            ),
          ),
          const Expanded(
            child: Text('Activity Details', textAlign: TextAlign.center,
                style: TextStyle(color: navy, fontSize: 21, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 46),
        ],
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _activityImage(),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _typeChip(),
                const SizedBox(height: 10),
                Text(activity.title,
                    style: const TextStyle(color: navy, fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(activity.subtitle,
                    style: const TextStyle(color: grey, fontSize: 12, height: 1.4, fontWeight: FontWeight.w500)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 18, color: _activityColor()),
                    const SizedBox(width: 7),
                    Text(_formatDateTime(activity.occurredAt),
                        style: const TextStyle(color: Color(0xFF51617E), fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityImage() {
    final image = activity.imageUrl?.trim() ?? '';
    if (image.startsWith('http://') || image.startsWith('https://')) {
      return Image.network(image, width: double.infinity, height: 190, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imageFallback());
    }
    return _imageFallback();
  }

  Widget _imageFallback() => Container(
    width: double.infinity,
    height: 170,
    decoration: const BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFE5F3FF), Color(0xFFF0ECFF)]),
    ),
    alignment: Alignment.center,
    child: Icon(_activityIcon(), size: 62, color: _activityColor()),
  );

  Widget _typeChip() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(color: _activityColor().withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_activityIcon(), size: 15, color: _activityColor()),
        const SizedBox(width: 5),
        Text(activity.typeLabel, style: TextStyle(color: _activityColor(), fontSize: 11, fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _informationCard() {
    final entries = activity.metadata.entries.where((e) => e.value.trim().isNotEmpty).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE7EBF3))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Activity Information', style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            const Text('No additional information is available for this activity.', style: TextStyle(color: grey, fontSize: 12, height: 1.5))
          else
            ...entries.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 118, child: Text(e.key, style: const TextStyle(color: grey, fontSize: 11, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.value, style: const TextStyle(color: navy, fontSize: 12, height: 1.35, fontWeight: FontWeight.w700))),
                ],
              ),
            )),
        ],
      ),
    );
  }

  Widget _descriptionCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE7EBF3))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('About this Activity', style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Text(activity.description!, style: const TextStyle(color: Color(0xFF5F6D87), fontSize: 12, height: 1.55)),
      ],
    ),
  );

  IconData _activityIcon() {
    switch (activity.type) {
      case FriendTourismActivityType.tripCheckIn:
        return Icons.location_on_rounded;
      case FriendTourismActivityType.eventAttendance:
        return Icons.celebration_rounded;
      case FriendTourismActivityType.nfcDiscovery:
        return Icons.contactless_rounded;
    }
  }

  Color _activityColor() {
    switch (activity.type) {
      case FriendTourismActivityType.tripCheckIn:
        return const Color(0xFF2E7CF6);
      case FriendTourismActivityType.eventAttendance:
        return const Color(0xFFFF8A34);
      case FriendTourismActivityType.nfcDiscovery:
        return const Color(0xFF6C55E8);
    }
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    final hour12 = local.hour == 0 ? 12 : (local.hour > 12 ? local.hour - 12 : local.hour);
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} · $hour12:${local.minute.toString().padLeft(2, '0')} $period';
  }
}
