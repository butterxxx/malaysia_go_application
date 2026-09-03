import 'package:flutter/material.dart';
import 'app_state.dart';

class RewardRedemptionPage extends StatefulWidget {
  const RewardRedemptionPage({super.key});

  @override
  State<RewardRedemptionPage> createState() => _RewardRedemptionPageState();
}

class _RewardRedemptionPageState extends State<RewardRedemptionPage> {
  final AppState state = AppState.instance;
  String selectedTab = 'Vouchers';

  // Primary Purple Theme Palette
  final Color primaryPurple = const Color(0xFF6D28D9);
  final Color gradientPurpleEnd = const Color(0xFF8B5CF6);
  final Color darkPurple = const Color(0xFF4C1D95);
  final Color lightPurpleBg = const Color(0xFFF3E8FF);

  final List<Map<String, dynamic>> vouchers = [
    {
      'id': 'v1',
      'title': '10% Off',
      'provider': 'OldTown White Coffee',
      'points': 2000,
      'code': 'OLDTOWN10',
      'category': 'Vouchers',
      'logoUrl': 'https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?w=150&q=80',
    },
    {
      'id': 'v2',
      'title': 'RM5 Off',
      'provider': 'Mydin Supermarket',
      'points': 1500,
      'code': 'MYDIN5OFF',
      'category': 'Vouchers',
      'logoUrl': 'https://images.unsplash.com/photo-1542838132-92c53300491e?w=150&q=80',
    },
    {
      'id': 'v3',
      'title': 'Buy 1 Free 1',
      'provider': 'Tealive Malaysia',
      'points': 2500,
      'code': 'TEALIVEBOGO',
      'category': 'Vouchers',
      'logoUrl': 'https://images.unsplash.com/photo-1558857563-b371033873b8?w=150&q=80',
    },
    {
      'id': 'v4',
      'title': '10% Off Ticket',
      'provider': 'TGV Cinemas',
      'points': 2000,
      'code': 'TGV10PCT',
      'category': 'Vouchers',
      'logoUrl': 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=150&q=80',
    },
    {
      'id': 'v5',
      'title': 'RM10 Off Crafts',
      'provider': 'Chow Kit Market',
      'points': 1800,
      'code': 'CHOWKIT10',
      'category': 'Vouchers',
      'logoUrl': 'https://images.unsplash.com/photo-1534447677768-be436bb09401?w=150&q=80',
    },
  ];

  final List<Map<String, dynamic>> redemptionHistory = [];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final List<Map<String, dynamic>> displayedItems = selectedTab == 'History'
            ? redemptionHistory
            : vouchers;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('Rewards', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: darkPurple,
            elevation: 0,
          ),
          body: Column(
            children: [
              // Purple Points Summary Banner
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryPurple, gradientPurpleEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("My Points", style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 4),
                        Text(
                          "${state.userPoints} PTS",
                          style: const TextStyle(color: Color(0xFFFFB800), fontSize: 26, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 36),
                    ),
                  ],
                ),
              ),

              // Purple Filter Chips
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: ['All Rewards', 'Vouchers', 'History'].map((tab) {
                    final isSelected = selectedTab == tab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: ChoiceChip(
                        label: Text(tab),
                        selected: isSelected,
                        onSelected: (_) => setState(() => selectedTab = tab),
                        selectedColor: primaryPurple,
                        backgroundColor: const Color(0xFFF1F5F9),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFF0F172A),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Rewards List View
              Expanded(
                child: displayedItems.isEmpty
                    ? Center(
                  child: Text(
                    selectedTab == 'History' ? "No redeemed vouchers yet." : "No rewards available.",
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                )
                    : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: displayedItems.length,
                  itemBuilder: (context, index) {
                    final item = displayedItems[index];
                    final bool isHistory = selectedTab == 'History';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          // Logo Image
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              item['logoUrl'],
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 52,
                                height: 52,
                                color: lightPurpleBg,
                                child: Icon(Icons.store_rounded, color: primaryPurple),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Offer Info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['title'],
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "at ${item['provider']}",
                                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "${item['points']} PTS",
                                  style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ],
                            ),
                          ),

                          // Action Button
                          if (!isHistory)
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryPurple,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              onPressed: () {
                                if (state.redeemVoucher(item['points'])) {
                                  setState(() {
                                    redemptionHistory.add(item);
                                  });
                                  _showClaimModal(context, item);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Insufficient Points! Complete more trails to earn XP."),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              },
                              child: const Text("Redeem", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                "Redeemed",
                                style: TextStyle(color: Color(0xFF16A34A), fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Claim Modal with Custom QR Code Generation
  void _showClaimModal(BuildContext context, Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 40),
            ),
            const SizedBox(height: 12),
            const Text("Voucher Claimed!", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 4),
            Text("${item['title']} at ${item['provider']}", style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            const SizedBox(height: 16),

            // Generated QR Code Container
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CustomPaint(
                      painter: QrCodePainter(code: item['code'], color: darkPurple),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text("Present QR to cashier or use code:", style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: lightPurpleBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      item['code'],
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryPurple, letterSpacing: 2),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text("Done", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Canvas Painter for Rendering Deterministic QR Matrix from Voucher Code
class QrCodePainter extends CustomPainter {
  final String code;
  final Color color;

  QrCodePainter({required this.code, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final double tileSize = size.width / 15;

    // Draw standard QR finder patterns at top-left, top-right, bottom-left
    _drawFinderPattern(canvas, paint, Offset(0, 0), tileSize * 5);
    _drawFinderPattern(canvas, paint, Offset(size.width - tileSize * 5, 0), tileSize * 5);
    _drawFinderPattern(canvas, paint, Offset(0, size.height - tileSize * 5), tileSize * 5);

    // Generate inner grid data dynamically based on character bytes
    final bytes = code.codeUnits;
    for (int r = 0; r < 15; r++) {
      for (int c = 0; c < 15; c++) {
        // Skip corner finder pattern areas
        if ((r < 5 && c < 5) || (r < 5 && c >= 10) || (r >= 10 && c < 5)) continue;

        int hashVal = (r * 15 + c + bytes[r % bytes.length] + bytes[c % bytes.length]);
        if (hashVal % 2 == 0) {
          canvas.drawRect(
            Rect.fromLTWH(c * tileSize, r * tileSize, tileSize * 0.9, tileSize * 0.9),
            paint,
          );
        }
      }
    }
  }

  void _drawFinderPattern(Canvas canvas, Paint paint, Offset offset, double size) {
    // Outer Box
    canvas.drawRect(Rect.fromLTWH(offset.dx, offset.dy, size, size), paint);

    // Inner White Square
    final whitePaint = Paint()..color = Colors.white;
    double innerMargin = size * 0.2;
    canvas.drawRect(
      Rect.fromLTWH(offset.dx + innerMargin, offset.dy + innerMargin, size - (innerMargin * 2), size - (innerMargin * 2)),
      whitePaint,
    );

    // Inner Solid Center Square
    double centerMargin = size * 0.35;
    canvas.drawRect(
      Rect.fromLTWH(offset.dx + centerMargin, offset.dy + centerMargin, size - (centerMargin * 2), size - (centerMargin * 2)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}