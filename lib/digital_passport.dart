import 'package:flutter/material.dart';
import 'app_state.dart';

class DigitalTravelPassportPage extends StatelessWidget {
  const DigitalTravelPassportPage({super.key});

  final Color primaryPurple = const Color(0xFF6D28D9);
  final Color darkPurple = const Color(0xFF4C1D95);
  final Color darkText = const Color(0xFF0F172A);
  final Color greyText = const Color(0xFF64748B);

  final List<Map<String, String>> recentlyVisited = const [
    {
      'title': 'Batu Caves',
      'state': 'Selangor',
      'image': 'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?w=400&q=80',
    },
    {
      'title': 'Jonker Street',
      'state': 'Melaka',
      'image': 'https://images.unsplash.com/photo-1590059301828-56eb0c242050?w=400&q=80',
    },
    {
      'title': 'Penang Street Art',
      'state': 'Penang',
      'image': 'https://images.unsplash.com/photo-1562678685-586316403223?w=400&q=80',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('Digital Travel Passport', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            backgroundColor: Colors.white,
            foregroundColor: darkPurple,
            elevation: 0,
            centerTitle: true,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. MY PASSPORT HEADER CARD
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('My Passport', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: darkText)),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Image.network(
                        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200&q=80',
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => CircleAvatar(
                          radius: 29,
                          backgroundColor: primaryPurple,
                          child: const Icon(Icons.person, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.userName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: darkText)),
                          const SizedBox(height: 2),
                          Text(state.userRole, style: TextStyle(color: greyText, fontSize: 12)),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryPurple,
                              foregroundColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                              minimumSize: Size.zero,
                            ),
                            onPressed: () => _showPassportBookletModal(context, state),
                            child: const Text('View Passport', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 58,
                      height: 76,
                      decoration: BoxDecoration(
                        color: darkPurple,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFFB800), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: darkPurple.withOpacity(0.35),
                            blurRadius: 10,
                            offset: const Offset(3, 4),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            top: 14,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFFFFB800), width: 1.5),
                              ),
                              child: const Icon(Icons.language_rounded, color: Color(0xFFFFB800), size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. STATS ROW
              Row(
                children: [
                  Expanded(child: _buildPassportStat("Attractions", "${state.visitedAttractionsCount}", "Visited")),
                  const SizedBox(width: 8),
                  Expanded(child: _buildPassportStat("Trails", "${state.completedTrailsCount}", "Completed")),
                  const SizedBox(width: 8),
                  Expanded(child: _buildPassportStat("States", "${state.visitedStatesCount}", "Visited")),
                  const SizedBox(width: 8),
                  Expanded(child: _buildPassportStat("Badges", "${state.unlockedBadgesCount}", "Unlocked")),
                ],
              ),
              const SizedBox(height: 22),

              // 3. RECENTLY VISITED
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text("Recently Visited", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: darkText)),
              ),
              Row(
                children: recentlyVisited.map((item) {
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                            child: Image.network(
                              item['image']!,
                              height: 82,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['title']!,
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: darkText),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  item['state']!,
                                  style: TextStyle(color: greyText, fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),

              // 4. TRAVEL MAP CARD WITH VECTOR MALAYSIA MAP
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text("Travel Map", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: darkText)),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Peninsular & East Malaysia Custom Painted Vector Map
                    Expanded(
                      flex: 7,
                      child: SizedBox(
                        height: 120,
                        child: CustomPaint(
                          painter: FullMalaysiaMapPainter(pinColor: primaryPurple),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("States Visited", style: TextStyle(color: greyText, fontSize: 11, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 4),
                          Text(
                            "${state.visitedStatesCount} / 16",
                            style: TextStyle(fontWeight: FontWeight.w800, color: darkText, fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPassportStat(String topLabel, String value, String bottomLabel) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(topLabel, style: TextStyle(fontSize: 10, color: greyText)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: darkText)),
          const SizedBox(height: 2),
          Text(bottomLabel, style: TextStyle(fontSize: 10, color: greyText)),
        ],
      ),
    );
  }

  void _showPassportBookletModal(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.70,
        decoration: BoxDecoration(
          color: darkPurple,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.shield_rounded, color: Color(0xFFFFB800), size: 24),
                    SizedBox(width: 8),
                    Text(
                      "PASPORT MALAYSIA GO",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(color: Colors.white24, height: 24),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: primaryPurple,
                          child: const Icon(Icons.person, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.userName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: darkText)),
                            const Text("Passport No: MY-GO-2026-88", style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                            Text("Rank: Level ${state.userLevel} ${state.userRole}", style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold, fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text("Official Stamps Unlocked:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: darkText)),
                    const SizedBox(height: 12),
                    Expanded(
                      child: GridView.count(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        children: [
                          _buildStamp('Melaka', 'VERIFIED'),
                          _buildStamp('Penang', 'VERIFIED'),
                          _buildStamp('Batu Caves', 'VERIFIED'),
                          _buildStamp('Kinabalu', 'VERIFIED'),
                          _buildStamp('Sarawak', 'VERIFIED'),
                          _buildStamp('Ipoh', 'LOCKED', isLocked: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStamp(String title, String status, {bool isLocked = false}) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isLocked ? const Color(0xFFF1F5F9) : const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isLocked ? const Color(0xFFCBD5E1) : primaryPurple, width: 1.2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isLocked ? Icons.lock_outline_rounded : Icons.verified_rounded,
            color: isLocked ? const Color(0xFF94A3B8) : primaryPurple,
            size: 18,
          ),
          const SizedBox(height: 2),
          Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isLocked ? const Color(0xFF94A3B8) : darkText), maxLines: 1),
          Text(status, style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: isLocked ? const Color(0xFF94A3B8) : primaryPurple)),
        ],
      ),
    );
  }
}

// CUSTOM VECTOR PAINTER: MALAYSIA MAP (PENINSULAR & EAST MALAYSIA)
class FullMalaysiaMapPainter extends CustomPainter {
  final Color pinColor;

  FullMalaysiaMapPainter({required this.pinColor});

  @override
  void paint(Canvas canvas, Size size) {
    final landPaint = Paint()
      ..color = const Color(0xFFD1FAE5)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = const Color(0xFFA7F3D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // West Malaysia (Peninsular)
    final Path westMalaysia = Path()
      ..moveTo(size.width * 0.12, size.height * 0.22)
      ..quadraticBezierTo(size.width * 0.22, size.height * 0.12, size.width * 0.32, size.height * 0.28)
      ..quadraticBezierTo(size.width * 0.38, size.height * 0.45, size.width * 0.35, size.height * 0.65)
      ..quadraticBezierTo(size.width * 0.28, size.height * 0.88, size.width * 0.20, size.height * 0.72)
      ..quadraticBezierTo(size.width * 0.08, size.height * 0.45, size.width * 0.12, size.height * 0.22)
      ..close();

    canvas.drawPath(westMalaysia, landPaint);
    canvas.drawPath(westMalaysia, borderPaint);

    // East Malaysia (Sabah & Sarawak)
    final Path eastMalaysia = Path()
      ..moveTo(size.width * 0.48, size.height * 0.70)
      ..quadraticBezierTo(size.width * 0.58, size.height * 0.50, size.width * 0.72, size.height * 0.32)
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.22, size.width * 0.86, size.height * 0.45)
      ..quadraticBezierTo(size.width * 0.88, size.height * 0.75, size.width * 0.68, size.height * 0.88)
      ..quadraticBezierTo(size.width * 0.52, size.height * 0.82, size.width * 0.48, size.height * 0.70)
      ..close();

    canvas.drawPath(eastMalaysia, landPaint);
    canvas.drawPath(eastMalaysia, borderPaint);

    // Purple Map Pins
    final List<Offset> pins = [
      Offset(size.width * 0.15, size.height * 0.28), // Penang
      Offset(size.width * 0.22, size.height * 0.52), // KL / Selangor
      Offset(size.width * 0.26, size.height * 0.68), // Melaka
      Offset(size.width * 0.30, size.height * 0.42), // Pahang
      Offset(size.width * 0.58, size.height * 0.70), // Sarawak
      Offset(size.width * 0.78, size.height * 0.35), // Sabah
    ];

    for (var pin in pins) {
      _drawMapPin(canvas, pin, pinColor);
    }
  }

  void _drawMapPin(Canvas canvas, Offset center, Color color) {
    final pinPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final innerCirclePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final Path pinPath = Path()
      ..moveTo(center.dx, center.dy)
      ..cubicTo(center.dx - 5, center.dy - 6, center.dx - 5, center.dy - 12, center.dx, center.dy - 12)
      ..cubicTo(center.dx + 5, center.dy - 12, center.dx + 5, center.dy - 6, center.dx, center.dy)
      ..close();

    canvas.drawPath(pinPath, pinPaint);
    canvas.drawCircle(Offset(center.dx, center.dy - 7.5), 1.8, innerCirclePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}