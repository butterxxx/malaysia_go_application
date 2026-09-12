import 'package:flutter/material.dart';
import '../../database/database_link.dart';
import 'storage_helper.dart';
import 'badge_gallery_screen.dart';
import 'redemption_reward.dart';
import 'manage_postcards_screen.dart';
import 'voucher_management.dart';

class RewardsAchievementsMenuScreen extends StatefulWidget {
  const RewardsAchievementsMenuScreen({super.key});

  @override
  State<RewardsAchievementsMenuScreen> createState() => _RewardsAchievementsMenuScreenState();
}

class _RewardsAchievementsMenuScreenState extends State<RewardsAchievementsMenuScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String currentUserId = DatabaseLink.client.auth.currentUser?.id ?? '';

    return Scaffold(
      appBar: AppBar(

          title: const Text(
            'Rewards & Gamification',
            style: TextStyle(
              color: Color(0xFF102257),
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Open Redemption Page',
              icon: const Icon(
                Icons.card_giftcard_rounded,
                color: Color(0xFF102257),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RewardRedemptionPage(),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Color(0xFF102257)),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: const Color(0xFF8E5BD9),
          unselectedLabelColor: const Color(0xFF7A8499),
          indicatorColor: const Color(0xFF8E5BD9),
          tabs: const [
            Tab(icon: Icon(Icons.bolt_rounded), text: 'XP Rules'),
            Tab(icon: Icon(Icons.military_tech_rounded), text: 'Badges'),
            Tab(
              icon: Icon(Icons.photo_library_rounded),
              text: 'Postcards',
            ),
            Tab(icon: Icon(Icons.confirmation_number_rounded), text: 'Vouchers'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const _ManageXpRulesTab(),
          BadgeGalleryScreen(userId: currentUserId),
          const ManageBadgesPostcardsScreen(),
          const ManageVouchersScreen(),
        ],
      ),
    );
  }
}

// ==========================================
// 1. XP RULES TAB
// ==========================================
class _ManageXpRulesTab extends StatefulWidget {
  const _ManageXpRulesTab();

  @override
  State<_ManageXpRulesTab> createState() => _ManageXpRulesTabState();
}

class _ManageXpRulesTabState extends State<_ManageXpRulesTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _rules = [];

  @override
  void initState() {
    super.initState();
    _fetchRules();
  }

  Future<void> _fetchRules() async {
    setState(() => _loading = true);
    final res = await DatabaseLink.client.from('xp_rules').select('*');
    setState(() {
      _rules = List<Map<String, dynamic>>.from(res);
      _loading = false;
    });
  }

  void _showRuleForm([Map<String, dynamic>? rule]) {
    final isEdit = rule != null;
    final nameCtrl = TextEditingController(text: rule?['activity_name'] ?? '');
    final xpCtrl = TextEditingController(text: (rule?['xp_value'] ?? 50).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit XP Rule' : 'Add XP Rule'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Activity Name')),
            TextField(controller: xpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'XP Reward Value')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final payload = {
                'activity_name': nameCtrl.text.trim(),
                'xp_value': int.tryParse(xpCtrl.text) ?? 0,
              };

              if (isEdit) {
                await DatabaseLink.client.from('xp_rules').update(payload).eq('id', rule['id']);
              } else {
                await DatabaseLink.client.from('xp_rules').insert(payload);
              }
              if (mounted) {
                Navigator.pop(ctx);
                _fetchRules();
              }
            },
            child: const Text('Save'),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showRuleForm(),
        backgroundColor: const Color(0xFF8E5BD9),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _rules.length,
        itemBuilder: (ctx, i) {
          final r = _rules[i];
          return Card(
            child: ListTile(
              title: Text(r['activity_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('+${r['xp_value']} XP Points', style: const TextStyle(color: Color(0xFF2E7CF6), fontWeight: FontWeight.bold)),
              trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _showRuleForm(r)),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// 2. BADGES GALLERY TAB (VISUAL GRID & ADMIN CRUD)
// ==========================================
class _ManageBadgesGalleryTab extends StatefulWidget {
  final String userId;

  const _ManageBadgesGalleryTab({required this.userId});

  @override
  State<_ManageBadgesGalleryTab> createState() => _ManageBadgesGalleryTabState();
}

class _ManageBadgesGalleryTabState extends State<_ManageBadgesGalleryTab> {
  bool _loading = true;
  List<String> _bucketImageUrls = [];

  @override
  void initState() {
    super.initState();
    _fetchBucketImages();
  }

  Future<void> _fetchBucketImages() async {
    setState(() {
      _loading = true;
    });

    try {
      final objects = await DatabaseLink.client.storage
          .from('Badges')
          .list();

      debugPrint('====================================');
      debugPrint('BADGES STORAGE TEST');
      debugPrint('Number of files: ${objects.length}');

      for (final file in objects) {
        debugPrint('FILE: ${file.name}');
      }

      debugPrint('====================================');

      if (!mounted) return;

      setState(() {
        _bucketImageUrls = objects
            .where((file) => file.name != '.emptyFolderPlaceholder')
            .map((file) => DatabaseLink.client.storage
            .from('Badges')
            .getPublicUrl(file.name))
            .toList();

        _loading = false;
      });
    } catch (e) {
      debugPrint('====================================');
      debugPrint('BADGES STORAGE ERROR');
      debugPrint(e.toString());
      debugPrint('====================================');

      if (!mounted) return;

      setState(() {
        _bucketImageUrls = [];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _fetchBucketImages,
        backgroundColor: const Color(0xFF8E5BD9),
        icon: const Icon(Icons.refresh, color: Colors.white),
        label: const Text('Refresh Bucket', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF8E5BD9)))
          : _bucketImageUrls.isEmpty
          ? const Center(
        child: Text(
          'No images found in your Supabase "Badges" bucket.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF7A8499)),
        ),
      )
          : RefreshIndicator(
        onRefresh: _fetchBucketImages,
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: _bucketImageUrls.length,
          itemBuilder: (ctx, i) {
            final String imageUrl = _bucketImageUrls[i];

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE7EBF1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFAF8FF),
                      ),
                      child: ClipOval(
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                          },
                          errorBuilder: (_, error, ___) {
                            debugPrint('Failed URL: $imageUrl | Error: $error');
                            return const Icon(
                              Icons.broken_image,
                              size: 40,
                              color: Colors.red,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0, left: 4.0, right: 4.0),
                    child: Text(
                      Uri.decodeFull(imageUrl.split('/').last),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, color: Color(0xFF7A8499)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}


