import 'package:flutter/material.dart';

class DigitalPassportScreen extends StatefulWidget {
  const DigitalPassportScreen({super.key});

  @override
  State<DigitalPassportScreen> createState() => _DigitalPassportScreenState();
}

class _DigitalPassportScreenState extends State<DigitalPassportScreen> {
  String selectedFilter = 'All';
  String searchQuery = '';

  // Data mapping for all 16 Malaysian States & Federal Territories
  final List<Map<String, dynamic>> stamps = [
    {
      'id': 'johor',
      'title': 'Sultan Ibrahim Building',
      'state': 'Johor',
      'category': 'Heritage',
      'dateUnlocked': '12 May 2026',
      'xpGained': 250,
      'isUnlocked': true,
      'icon': Icons.location_city_rounded,
      'imageAsset': 'assets/images/johor.png',
      'description': 'Verified visit to Bukit Timbalan & royal heritage trail in Johor Bahru.',
    },
    {
      'id': 'kedah',
      'title': 'Mount Jerai & Padi Fields',
      'state': 'Kedah',
      'category': 'Nature',
      'dateUnlocked': '08 Apr 2026',
      'xpGained': 200,
      'isUnlocked': true,
      'icon': Icons.landscape_rounded,
      'imageAsset': 'assets/images/kedah.png',
      'description': 'Explored the rice bowl of Malaysia & ancient Bujang Valley ruins.',
    },
    {
      'id': 'kelantan',
      'title': 'Siti Khadijah Market',
      'state': 'Kelantan',
      'category': 'Culture',
      'dateUnlocked': null,
      'xpGained': 300,
      'isUnlocked': false,
      'icon': Icons.storefront_rounded,
      'imageAsset': 'assets/images/kelantan.png',
      'description': 'Discover traditional Wau Bulan kite making and vibrant local bazaars.',
    },
    {
      'id': 'melaka',
      'title': 'A Famosa & Stadthuys',
      'state': 'Melaka',
      'category': 'Heritage',
      'dateUnlocked': '04 Apr 2026',
      'xpGained': 350,
      'isUnlocked': true,
      'icon': Icons.fort_rounded,
      'imageAsset': 'assets/images/Melaka.png',
      'description': 'Historical UNESCO world heritage check-in at Bandar Hilir.',
    },
    {
      'id': 'negeri_sembilan',
      'title': 'Istana Seri Menanti',
      'state': 'Negeri Sembilan',
      'category': 'Culture',
      'dateUnlocked': null,
      'xpGained': 200,
      'isUnlocked': false,
      'icon': Icons.house_rounded,
      'imageAsset': 'assets/images/N9.png',
      'description': 'Famous timber palace built without a single metal nail.',
    },
    {
      'id': 'pahang',
      'title': 'Cameron Tea Plantations',
      'state': 'Pahang',
      'category': 'Nature',
      'dateUnlocked': '18 Feb 2026',
      'xpGained': 250,
      'isUnlocked': true,
      'icon': Icons.local_florist_rounded,
      'imageAsset': 'assets/images/pahang.png',
      'description': 'Toured rolling green tea hills and mossy forest trails.',
    },
    {
      'id': 'perak',
      'title': 'Ipoh Railway Station',
      'state': 'Perak',
      'category': 'Heritage',
      'dateUnlocked': '20 Jan 2026',
      'xpGained': 300,
      'isUnlocked': true,
      'icon': Icons.train_rounded,
      'imageAsset': 'assets/images/Perak.png',
      'description': 'Checked in at the Taj Mahal of Ipoh & historic cave temples.',
    },
    {
      'id': 'perlis',
      'title': 'Gua Kelam Cave',
      'state': 'Perlis',
      'category': 'Nature',
      'dateUnlocked': null,
      'xpGained': 200,
      'isUnlocked': false,
      'icon': Icons.terrain_rounded,
      'imageAsset': 'assets/images/perlis.png',
      'description': 'Traversed the limestone cave suspension bridge in Kaki Bukit.',
    },
    {
      'id': 'penang',
      'title': 'George Town Street Art',
      'state': 'Penang',
      'category': 'Culture',
      'dateUnlocked': '18 Mar 2026',
      'xpGained': 400,
      'isUnlocked': true,
      'icon': Icons.palette_rounded,
      'imageAsset': 'assets/images/PP.png',
      'description': 'Scanned Kids on Bicycle mural in UNESCO heritage zone.',
    },
    {
      'id': 'sabah',
      'title': 'Mount Kinabalu Summit',
      'state': 'Sabah',
      'category': 'Nature',
      'dateUnlocked': '10 Jun 2026',
      'xpGained': 500,
      'isUnlocked': true,
      'icon': Icons.filter_hdr_rounded,
      'imageAsset': 'assets/images/sabah.png',
      'description': 'Reached summit trail point at Malaysia\'s highest mountain park.',
    },
    {
      'id': 'sarawak',
      'title': 'Sarawak Cultural Village',
      'state': 'Sarawak',
      'category': 'Culture',
      'dateUnlocked': null,
      'xpGained': 450,
      'isUnlocked': false,
      'icon': Icons.deck_rounded,
      'imageAsset': 'assets/images/sarawak.png',
      'description': 'Experience living museum longhouses beneath Mount Santubong.',
    },
    {
      'id': 'selangor',
      'title': 'Batu Caves Sanctuary',
      'state': 'Selangor',
      'category': 'Culture',
      'dateUnlocked': '22 Jun 2026',
      'xpGained': 200,
      'isUnlocked': true,
      'icon': Icons.temple_hindu_rounded,
      'imageAsset': 'assets/images/selangor.png',
      'description': 'Completed 272 colorful steps check-in at Lord Murugan shrine.',
    },
    {
      'id': 'terengganu',
      'title': 'Crystal Mosque',
      'state': 'Terengganu',
      'category': 'Culture',
      'dateUnlocked': null,
      'xpGained': 300,
      'isUnlocked': false,
      'icon': Icons.mosque_rounded,
      'imageAsset': 'assets/images/terengganu.png',
      'description': 'Visited Islamic Heritage Park along Terengganu Riverbank.',
    },
    {
      'id': 'kl',
      'title': 'Petronas Twin Towers',
      'state': 'Wilayah Persekutuan',
      'category': 'Landmark',
      'dateUnlocked': '01 Jan 2026',
      'xpGained': 300,
      'isUnlocked': true,
      'icon': Icons.apartment_rounded,
      'imageAsset': 'assets/images/wilayah_persekutuan.png',
      'description': 'Verified visit to Skybridge & observation deck in KL city center.',
    },
    {
      'id': 'labuan',
      'title': 'Labuan Chimney',
      'state': 'Labuan',
      'category': 'Landmark',
      'dateUnlocked': null,
      'xpGained': 250,
      'isUnlocked': false,
      'icon': Icons.anchor_rounded,
      'imageAsset': 'assets/images/labuan.png',
      'description': 'Explored historic coal mining tower & WWII Peace Park.',
    },
    {
      'id': 'putrajaya',
      'title': 'Putra Mosque & Bridge',
      'state': 'Putrajaya',
      'category': 'Landmark',
      'dateUnlocked': '15 Jul 2026',
      'xpGained': 200,
      'isUnlocked': true,
      'icon': Icons.account_balance_rounded,
      'imageAsset': 'assets/images/putrajaya.png',
      'description': 'Cruised past pink-domed mosque & modern Seri Wawasan bridge.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF1E60AD);
    const bgLight = Color(0xFFF8FAFC);
    const darkText = Color(0xFF0F172A);

    final filteredStamps = stamps.where((s) {
      final matchesFilter = selectedFilter == 'All' ||
          (selectedFilter == 'Unlocked' && s['isUnlocked'] == true) ||
          (selectedFilter == 'Locked' && s['isUnlocked'] == false) ||
          (s['state'] == selectedFilter);
      final matchesSearch = s['title'].toString().toLowerCase().contains(searchQuery.toLowerCase()) ||
          s['state'].toString().toLowerCase().contains(searchQuery.toLowerCase());
      return matchesFilter && matchesSearch;
    }).toList();

    final unlockedCount = stamps.where((s) => s['isUnlocked'] == true).length;

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        title: const Text(
          'Digital Passport',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: darkText),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded, color: darkText),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined, color: darkText),
            onPressed: () {},
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // White Header Section with Shadowed Card
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB800).withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const CircleAvatar(
                            radius: 22,
                            backgroundColor: Color(0xFFFFB800),
                            child: Icon(Icons.emoji_events_rounded, color: Colors.white, size: 24),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'Good day, Traveler! 👋',
                                style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Heritage Explorer',
                                style: TextStyle(color: darkText, fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: primaryBlue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_user_rounded, color: primaryBlue, size: 14),
                              SizedBox(width: 4),
                              Text('LVL 14', style: TextStyle(color: primaryBlue, fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Passport Stamp Completion', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                        Text('$unlockedCount/16 States', style: const TextStyle(color: darkText, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: unlockedCount / stamps.length,
                        minHeight: 8,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFB800)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildHeaderStatChip('Stamps', '$unlockedCount/16', Icons.bookmark_rounded),
                        _buildHeaderStatChip('Total XP', '3,250', Icons.stars_rounded),
                        _buildHeaderStatChip('Rank', '#12 Global', Icons.leaderboard_rounded),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Search Input Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TextField(
                  onChanged: (val) {
                    setState(() {
                      searchQuery = val;
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'Where would you like to explore?',
                    hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                    prefixIcon: Icon(Icons.search_rounded, color: primaryBlue),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                ),
              ),
            ),
          ),

          // Filter Chips Carousel
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  'All',
                  'Unlocked',
                  'Locked',
                  'Johor',
                  'Kedah',
                  'Kelantan',
                  'Melaka',
                  'Negeri Sembilan',
                  'Pahang',
                  'Perak',
                  'Perlis',
                  'Penang',
                  'Sabah',
                  'Sarawak',
                  'Selangor',
                  'Terengganu',
                  'Wilayah Persekutuan',
                  'Labuan',
                  'Putrajaya',
                ].map((filter) {
                  final isSelected = selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          selectedFilter = filter;
                        });
                      },
                      selectedColor: primaryBlue,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : const Color(0xFF475569),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                      backgroundColor: Colors.white,
                      elevation: isSelected ? 2 : 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isSelected ? primaryBlue : const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Stamp Cards Grid
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 14,
                childAspectRatio: 0.78,
              ),
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final stamp = filteredStamps[index];
                  return _buildFigmaStampCard(stamp, primaryBlue);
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

  Widget _buildHeaderStatChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFFB800), size: 16),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10)),
              Text(value, style: const TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFigmaStampCard(Map<String, dynamic> stamp, Color primaryBlue) {
    final bool isUnlocked = stamp['isUnlocked'];

    return GestureDetector(
      onTap: () => _showStampDetailModal(stamp, primaryBlue),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isUnlocked ? primaryBlue.withOpacity(0.08) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: isUnlocked
                            ? Image.asset(
                          stamp['imageAsset'],
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Center(
                            child: Icon(stamp['icon'] as IconData, size: 38, color: primaryBlue),
                          ),
                        )
                            : ColorFiltered(
                          colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                          child: Image.asset(
                            stamp['imageAsset'],
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Icon(Icons.lock_rounded, size: 34, color: Color(0xFF94A3B8)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          stamp['state'],
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: isUnlocked ? const Color(0xFF10B981) : const Color(0xFF64748B),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isUnlocked ? Icons.check_rounded : Icons.lock_rounded,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                stamp['title'],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isUnlocked ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    stamp['category'],
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB800).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '+${stamp['xpGained']} XP',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStampDetailModal(Map<String, dynamic> stamp, Color primaryBlue) {
    final bool isUnlocked = stamp['isUnlocked'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 140,
                  width: double.infinity,
                  child: Image.asset(
                    stamp['imageAsset'],
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: primaryBlue.withOpacity(0.1),
                      child: Icon(stamp['icon'] as IconData, size: 48, color: primaryBlue),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                stamp['title'],
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              Text(
                '${stamp['state']} • ${stamp['category']}',
                style: TextStyle(fontSize: 13, color: primaryBlue, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                stamp['description'],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildModalMetric('Status', isUnlocked ? 'Unlocked' : 'Locked', isUnlocked ? const Color(0xFF10B981) : const Color(0xFFEF4444)),
                    _buildModalMetric('Unlocked On', stamp['dateUnlocked'] ?? 'Not Yet', const Color(0xFF0F172A)),
                    _buildModalMetric('Reward', '+${stamp['xpGained']} XP', const Color(0xFFD97706)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    isUnlocked ? 'Done' : 'Navigate Location on Map',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalMetric(String title, String value, Color valueColor) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: valueColor)),
      ],
    );
  }
}