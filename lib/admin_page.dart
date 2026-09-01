import 'package:flutter/material.dart';

class DigitalPassportScreen extends StatefulWidget {
  const DigitalPassportScreen({super.key});

  @override
  State<DigitalPassportScreen> createState() => _DigitalPassportScreenState();
}

class _DigitalPassportScreenState extends State<DigitalPassportScreen> {
  String selectedFilter = 'All';

  final List<Map<String, dynamic>> stamps = [
    {
      'id': '1',
      'title': 'Petronas Twin Towers',
      'state': 'Kuala Lumpur',
      'category': 'Landmark',
      'dateUnlocked': '12 May 2026',
      'xpGained': 250,
      'isUnlocked': true,
      'icon': Icons.apartment_rounded,
      'description': 'Verified visit to KLCC Plaza & Observation Deck.',
    },
    {
      'id': '2',
      'title': 'A Famosa Fortress',
      'state': 'Melaka',
      'category': 'Heritage',
      'dateUnlocked': '04 Apr 2026',
      'xpGained': 300,
      'isUnlocked': true,
      'icon': Icons.fort_rounded,
      'description': 'Historical landmark check-in at Bandar Hilir.',
    },
    {
      'id': '3',
      'title': 'Penang Street Art',
      'state': 'Penang',
      'category': 'Culture',
      'dateUnlocked': '18 Mar 2026',
      'xpGained': 200,
      'isUnlocked': true,
      'icon': Icons.palette_rounded,
      'description': 'Scanned Kids on Bicycle mural in George Town.',
    },
    {
      'id': '4',
      'title': 'Mount Kinabalu',
      'state': 'Sabah',
      'category': 'Nature',
      'dateUnlocked': null,
      'xpGained': 500,
      'isUnlocked': false,
      'icon': Icons.landscape_rounded,
      'description': 'Reach Low\'s Peak Summit Trail point.',
    },
    {
      'id': '5',
      'title': 'Batu Caves',
      'state': 'Selangor',
      'category': 'Culture',
      'dateUnlocked': '22 Jun 2026',
      'xpGained': 200,
      'isUnlocked': true,
      'icon': Icons.temple_hindu_rounded,
      'description': 'Completed 272 colorful steps check-in.',
    },
    {
      'id': '6',
      'title': 'Bako National Park',
      'state': 'Sarawak',
      'category': 'Nature',
      'dateUnlocked': null,
      'xpGained': 450,
      'isUnlocked': false,
      'icon': Icons.forest_rounded,
      'description': 'Explore Sea Stack trail at Bako.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filteredStamps = selectedFilter == 'All'
        ? stamps
        : stamps.where((s) => s['state'] == selectedFilter || (selectedFilter == 'Unlocked' && s['isUnlocked'])).toList();

    final unlockedCount = stamps.where((s) => s['isUnlocked']).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Digital Travel Passport',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF059669),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Passport Summary Header
          SliverToBoxAdapter(
            child: Container(
              color: const Color(0xFF059669),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF047857),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 20,
                              backgroundColor: Color(0xFFF59E0B),
                              child: Icon(Icons.menu_book_rounded, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'MALAYSIA PASSPORT',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                Text(
                                  'Heritage Explorer',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'NO. MY-2026-88',
                            style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'State Discovery Progress',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: unlockedCount / stamps.length,
                        minHeight: 8,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildHeaderStat('Stamps Earned', '$unlockedCount / ${stamps.length}'),
                        _buildHeaderStat('States Explored', '5 / 13'),
                        _buildHeaderStat('Passport Tier', 'Gold'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // State Filter Chips
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: ['All', 'Unlocked', 'Kuala Lumpur', 'Melaka', 'Penang', 'Selangor', 'Sabah', 'Sarawak']
                    .map((filter) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(filter),
                    selected: selectedFilter == filter,
                    onSelected: (selected) {
                      setState(() {
                        selectedFilter = filter;
                      });
                    },
                    selectedColor: const Color(0xFF059669).withValues(alpha: 0.15),
                    checkmarkColor: const Color(0xFF059669),
                    labelStyle: TextStyle(
                      color: selectedFilter == filter ? const Color(0xFF059669) : const Color(0xFF64748B),
                      fontWeight: selectedFilter == filter ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: selectedFilter == filter ? const Color(0xFF059669) : const Color(0xFFE2E8F0),
                    ),
                  ),
                ))
                    .toList(),
              ),
            ),
          ),

          // Stamp Gallery Grid
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final stamp = filteredStamps[index];
                  return _buildStampCard(stamp);
                },
                childCount: filteredStamps.length,
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }

  Widget _buildHeaderStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStampCard(Map<String, dynamic> stamp) {
    final bool isUnlocked = stamp['isUnlocked'];

    return GestureDetector(
      onTap: () => _showStampDetailModal(stamp),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isUnlocked ? const Color(0xFF059669).withValues(alpha: 0.3) : const Color(0xFFE2E8F0),
            width: isUnlocked ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Circular Decorative Stamp Border
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isUnlocked ? const Color(0xFF059669).withValues(alpha: 0.1) : const Color(0xFFF1F5F9),
                  border: Border.all(
                    color: isUnlocked ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                    width: 2,
                    style: isUnlocked ? BorderStyle.solid : BorderStyle.solid,
                  ),
                ),
                child: Icon(
                  stamp['icon'] as IconData,
                  size: 36,
                  color: isUnlocked ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                stamp['title'],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isUnlocked ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                stamp['state'],
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isUnlocked ? const Color(0xFFF59E0B).withValues(alpha: 0.15) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isUnlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                      size: 12,
                      color: isUnlocked ? const Color(0xFFD97706) : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isUnlocked ? '+${stamp['xpGained']} XP' : 'Locked',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isUnlocked ? const Color(0xFFD97706) : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStampDetailModal(Map<String, dynamic> stamp) {
    final bool isUnlocked = stamp['isUnlocked'];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              CircleAvatar(
                radius: 40,
                backgroundColor: isUnlocked ? const Color(0xFF059669).withValues(alpha: 0.1) : const Color(0xFFF1F5F9),
                child: Icon(
                  stamp['icon'] as IconData,
                  size: 44,
                  color: isUnlocked ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                stamp['title'],
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              Text(
                '${stamp['state']} • ${stamp['category']}',
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              Text(
                stamp['description'],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('Status', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const SizedBox(height: 2),
                        Text(
                          isUnlocked ? 'Unlocked' : 'Locked',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isUnlocked ? const Color(0xFF059669) : const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        const Text('Date Collected', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const SizedBox(height: 2),
                        Text(
                          stamp['dateUnlocked'] ?? 'N/A',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        const Text('XP Reward', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const SizedBox(height: 2),
                        Text(
                          '+${stamp['xpGained']} XP',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFD97706)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(isUnlocked ? 'Close' : 'Find Location on Map'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}