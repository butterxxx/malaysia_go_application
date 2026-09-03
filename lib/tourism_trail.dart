import 'package:flutter/material.dart';
import 'app_state.dart';

class TourismTrailTrackingPage extends StatefulWidget {
  const TourismTrailTrackingPage({super.key});

  @override
  State<TourismTrailTrackingPage> createState() => _TourismTrailTrackingPageState();
}

class _TourismTrailTrackingPageState extends State<TourismTrailTrackingPage> {
  String selectedCat = 'All';
  final Color primaryPurple = const Color(0xFF6D28D9);

  final List<Map<String, dynamic>> trails = [
    {
      'title': 'Kuala Lumpur Heritage Trail',
      'category': 'Heritage',
      'progress': 0.75,
      'stops': 5,
      'visited': 4,
      'imageUrl': 'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?w=500&q=80',
    },
    {
      'title': 'Malacca Heritage Trail',
      'category': 'Heritage',
      'progress': 0.40,
      'stops': 5,
      'visited': 2,
      'imageUrl': 'https://images.unsplash.com/photo-1590059301828-56eb0c242050?w=500&q=80',
    },
    {
      'title': 'Penang Heritage Trail',
      'category': 'Street Art',
      'progress': 1.00,
      'stops': 6,
      'visited': 6,
      'imageUrl': 'https://images.unsplash.com/photo-1562678685-586316403223?w=500&q=80',
    },
    {
      'title': 'Johor Heritage Trail',
      'category': 'Heritage',
      'progress': 0.20,
      'stops': 5,
      'visited': 1,
      'imageUrl': 'https://images.unsplash.com/photo-1584282479200-244222080f4f?w=500&q=80',
    },
    {
      'title': 'Perak Heritage Trail',
      'category': 'Food',
      'progress': 0.00,
      'stops': 5,
      'visited': 0,
      'imageUrl': 'https://images.unsplash.com/photo-1541085388206-896898b1509a?w=500&q=80',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = selectedCat == 'All'
        ? trails
        : trails.where((t) => t['category'] == selectedCat).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('My Trails', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: primaryPurple,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: ['All', 'Heritage', 'Food', 'Cultural', 'Nature', 'Street Art'].map((cat) {
                final isSelected = selectedCat == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (_) => setState(() => selectedCat = cat),
                    selectedColor: primaryPurple,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final trail = filtered[index];
                final double prog = trail['progress'];
                final bool done = prog >= 1.0;

                return _TrailCardWithImage(
                  trail: trail,
                  prog: prog,
                  done: done,
                  primaryColor: primaryPurple,
                  onCheckIn: () {
                    setState(() {
                      if (trail['visited'] < trail['stops']) {
                        trail['visited'] += 1;
                        trail['progress'] = trail['visited'] / trail['stops'];
                      }
                    });
                    AppState.instance.addXp(100);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Checked in at ${trail['title']}! +100 XP Earned 🎉"),
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailCardWithImage extends StatefulWidget {
  final Map<String, dynamic> trail;
  final double prog;
  final bool done;
  final Color primaryColor;
  final VoidCallback onCheckIn;

  const _TrailCardWithImage({
    required this.trail,
    required this.prog,
    required this.done,
    required this.primaryColor,
    required this.onCheckIn,
  });

  @override
  State<_TrailCardWithImage> createState() => _TrailCardWithImageState();
}

class _TrailCardWithImageState extends State<_TrailCardWithImage> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        transform: Matrix4.identity()..translate(0.0, _isHovered ? -3.0 : 0.0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered ? widget.primaryColor : const Color(0xFFE2E8F0),
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered ? Colors.black.withOpacity(0.08) : Colors.black.withOpacity(0.02),
              blurRadius: _isHovered ? 12 : 4,
              offset: Offset(0, _isHovered ? 6 : 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  widget.trail['imageUrl'],
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 80,
                    height: 80,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(Icons.photo_rounded, color: Color(0xFF94A3B8)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.trail['title'],
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          widget.done ? "Completed" : "${(widget.prog * 100).toInt()}%",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: widget.done ? const Color(0xFF16A34A) : widget.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${widget.trail['category']} • ${widget.trail['visited']}/${widget.trail['stops']} Stops",
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: widget.prog,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFF1F5F9),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          widget.done ? const Color(0xFF16A34A) : widget.primaryColor,
                        ),
                      ),
                    ),
                    if (!widget.done) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: widget.primaryColor,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            minimumSize: Size.zero,
                          ),
                          onPressed: widget.onCheckIn,
                          icon: const Icon(Icons.add_location_alt_outlined, size: 12),
                          label: const Text("Check In Stop", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}