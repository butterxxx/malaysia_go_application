import 'package:flutter/material.dart';

import 'trip_invite_page.dart';
import 'upcoming_trip_detail_page.dart';

class TripConfirmedPage extends StatelessWidget {
  final Map<String, dynamic> trip;
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  const TripConfirmedPage({
    super.key,
    required this.trip,
    required this.preferences,
    required this.itinerary,
  });

  static const Color darkBlue = Color(0xFF07195B);
  static const Color primaryBlue = Color(0xFF1478F2);
  static const Color textGrey = Color(0xFF74809D);
  static const Color green = Color(0xFF29B94B);
  static const Color border = Color(0xFFE8ECF5);

  // ============================================================
  // DATA
  // ============================================================

  String get tripId =>
      (trip['id'] ?? '').toString();

  String get destination {
    return (
        trip['destination_city'] ??
            trip['destination'] ??
            preferences['destination'] ??
            'Penang'
    ).toString();
  }

  int get durationDays {
    final raw =
        trip['duration_days'] ??
            preferences['duration_days'] ??
            itinerary.length;

    if (raw is num) return raw.toInt();

    return int.tryParse(raw?.toString() ?? '') ??
        (itinerary.isEmpty ? 1 : itinerary.length);
  }

  String get durationText {
    if (durationDays <= 1) return '1 Day';
    return '$durationDays Days ${durationDays - 1} Nights';
  }

  String get travelStyle {
    final raw = (
        trip['travel_style'] ??
            preferences['travel_style'] ??
            'solo'
    ).toString().trim().toLowerCase();

    switch (raw) {
      case 'couple':
        return 'Couple';
      case 'family':
        return 'Family';
      case 'friends':
        return 'Friends';
      case 'solo':
      default:
        return 'Solo';
    }
  }

  int get attractionCount {
    int count = 0;

    for (final day in itinerary) {
      final stops = day['stops'];
      if (stops is List) {
        count += stops.length;
      }
    }

    return count;
  }

  double get budgetMax {
    final raw =
        trip['budget_max'] ??
            preferences['budget_max'];

    if (raw is num) return raw.toDouble();

    return double.tryParse(
      raw?.toString() ?? '',
    ) ??
        0;
  }

  String get budgetText {
    if (budgetMax <= 0) {
      return 'View Budget';
    }

    if ((budgetMax - budgetMax.round()).abs() < 0.005) {
      return 'RM ${budgetMax.round()}';
    }

    return 'RM ${budgetMax.toStringAsFixed(2)}';
  }

  String get startDateText {
    final raw =
        trip['start_date'] ??
            preferences['start_date'];

    if (raw == null) {
      return 'Not set';
    }

    final parsed = raw is DateTime
        ? raw
        : DateTime.tryParse(
      raw.toString(),
    );

    if (parsed == null) {
      return raw.toString();
    }

    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${parsed.day} '
        '${months[parsed.month - 1]} '
        '${parsed.year}';
  }

  // ============================================================
  // PAGE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // ====================================================
            // HERO + SUCCESS OVERLAP
            // ====================================================

            _buildHeroAndSuccess(context),

            // ====================================================
            // CONTENT
            // ====================================================

            Padding(
              padding: const EdgeInsets.fromLTRB(
                18,
                0,
                18,
                32,
              ),
              child: Column(
                children: [
                  _buildTripSummary(),

                  const SizedBox(height: 14),

                  _buildGetReadyCard(),

                  const SizedBox(height: 18),

                  _buildInviteButton(context),

                  const SizedBox(height: 10),

                  _buildContinueButton(context),

                  const SizedBox(height: 8),

                  _buildHomeButton(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HERO + SUCCESS
  // ============================================================

  Widget _buildHeroAndSuccess(
      BuildContext context,
      ) {
    return SizedBox(
      height: 392,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ------------------------------------------------------
          // HERO IMAGE - BACK LAYER
          // ------------------------------------------------------

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 290,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
              child: Container(
                color: Colors.white,
                child: Image.asset(
                  'assets/images/trip_confirm_tiger.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  errorBuilder: (
                      context,
                      error,
                      stackTrace,
                      ) {
                    return Container(
                      color: const Color(0xFFF5FAFF),
                      alignment: Alignment.center,
                      child: const Text(
                        'Missing:\n'
                            'assets/images/trip_confirm_tiger.png',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textGrey,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // ------------------------------------------------------
          // BACK BUTTON - ABOVE HERO
          // ------------------------------------------------------

          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 18,
            child: _buildCircleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () {
                Navigator.of(context).pop();
              },
            ),
          ),

          // ------------------------------------------------------
          // SUCCESS CARD - TOP FOREGROUND LAYER
          // ------------------------------------------------------

          Positioned(
            top: 238,
            left: 18,
            right: 18,
            child: _buildSuccessCard(),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessCard() {
    return Material(
      elevation: 8,
      shadowColor: Colors.black.withOpacity(.12),
      borderRadius: BorderRadius.circular(28),
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          18,
          58,
          18,
          22,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFFF2FFF3),
              Color(0xFFF9FFF5),
            ],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: const Color(0xFFD8F0DA),
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            // ----------------------------------------------------
            // CHECK CIRCLE - ABOVE THE CARD
            // ----------------------------------------------------

            Positioned(
              top: -98,
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: const Color(0xFF43C95D),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                      Colors.black.withOpacity(.13),
                      blurRadius: 13,
                      offset: const Offset(
                        0,
                        5,
                      ),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 50,
                ),
              ),
            ),

            // ----------------------------------------------------
            // TEXT
            // ----------------------------------------------------

            const Column(
              children: [
                Text(
                  'Success!',
                  style: TextStyle(
                    color: green,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                SizedBox(height: 8),

                Text(
                  'Your trip is saved and ready '
                      'for final preparation. 💗',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 13.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TRIP SUMMARY
  // ============================================================

  Widget _buildTripSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        18,
        12,
        18,
        32,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: border,
        ),
        boxShadow: [
          BoxShadow(
            color: darkBlue.withOpacity(.05),
            blurRadius: 18,
            offset: const Offset(
              0,
              7,
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Text(
                '📋',
                style: TextStyle(
                  fontSize: 27,
                ),
              ),

              SizedBox(width: 9),

              Text(
                'Trip Summary',
                style: TextStyle(
                  color: darkBlue,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),

              Spacer(),

              Text(
                '🗺️',
                style: TextStyle(
                  fontSize: 32,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(
                20,
              ),
              border: Border.all(
                color: const Color(
                  0xFFF0F2F7,
                ),
              ),
            ),
            child: Column(
              children: [
                _summaryRow(
                  icon:
                  Icons.location_on_rounded,
                  iconColor:
                  const Color(
                    0xFFFF5B8E,
                  ),
                  iconBackground:
                  const Color(
                    0xFFFFEAF1,
                  ),
                  label:
                  'Destination',
                  value:
                  destination,
                ),

                _summaryRow(
                  icon:
                  Icons.calendar_month_rounded,
                  iconColor:
                  const Color(
                    0xFF8A5CF6,
                  ),
                  iconBackground:
                  const Color(
                    0xFFF0EAFE,
                  ),
                  label:
                  'Duration',
                  value:
                  durationText,
                ),

                _summaryRow(
                  icon:
                  Icons.people_alt_rounded,
                  iconColor:
                  const Color(
                    0xFFFFA916,
                  ),
                  iconBackground:
                  const Color(
                    0xFFFFF1D9,
                  ),
                  label:
                  'Travel Style',
                  value:
                  travelStyle,
                ),

                _summaryRow(
                  icon:
                  Icons.photo_camera_rounded,
                  iconColor:
                  const Color(
                    0xFF2D98F5,
                  ),
                  iconBackground:
                  const Color(
                    0xFFE6F3FF,
                  ),
                  label:
                  'Attractions',
                  value:
                  '$attractionCount Places',
                ),

                _summaryRow(
                  icon:
                  Icons.account_balance_wallet_rounded,
                  iconColor:
                  const Color(
                    0xFF2EB84E,
                  ),
                  iconBackground:
                  const Color(
                    0xFFE7F8E9,
                  ),
                  label:
                  'Trip Budget',
                  value:
                  budgetText,
                  valueColor:
                  budgetMax > 0
                      ? green
                      : darkBlue,
                ),

                _summaryRow(
                  icon:
                  Icons.event_available_rounded,
                  iconColor:
                  const Color(
                    0xFFFF5C89,
                  ),
                  iconBackground:
                  const Color(
                    0xFFFFEAF0,
                  ),
                  label:
                  'Start Date',
                  value:
                  startDateText,
                  showDivider:
                  false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required String label,
    required String value,
    Color valueColor = darkBlue,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 10,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ICON COLUMN
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconBackground,
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 22,
                ),
              ),

              const SizedBox(width: 12),

              // LABEL COLUMN
              // Every label uses the same width, so values align perfectly.
              SizedBox(
                width: 78,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              const SizedBox(width: 14),

              // VALUE COLUMN
              // All values start from the exact same x-position.
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.left,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (showDivider)
          const Divider(
            height: 1,
            color: Color(
              0xFFF0F2F7,
            ),
          ),
      ],
    );
  }

  // ============================================================
  // GET READY
  // ============================================================

  Widget _buildGetReadyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        14,
        14,
        14,
        14,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFF3FAFF),
            Color(0xFFEEF7FF),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(
            0xFFDDEBFA,
          ),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 76,
            height: 72,
            child: Center(
              child: Text(
                '🧳📷',
                style: TextStyle(
                  fontSize: 34,
                ),
              ),
            ),
          ),

          const SizedBox(width: 8),

          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'Get Ready! ✨',
                  style: TextStyle(
                    color: primaryBlue,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                SizedBox(height: 4),

                Text(
                  'Invite friends or keep editing. '
                      'When everything looks good, '
                      'mark the trip as ready.',
                  style: TextStyle(
                    color: Color(
                      0xFF566584,
                    ),
                    fontSize: 11.5,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUTTONS - CURRENT FLOW
  // ============================================================

  Widget _buildInviteButton(
      BuildContext context,
      ) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton.icon(
        onPressed: tripId.isEmpty
            ? null
            : () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  TripInvitePage(
                    tripId: tripId,
                    destination: destination,
                  ),
            ),
          );
        },
        icon: const Icon(
          Icons.group_add_rounded,
          size: 22,
        ),
        label: const Text(
          'Invite Friends',
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              27,
            ),
          ),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildContinueButton(
      BuildContext context,
      ) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context)
              .pushReplacement(
            MaterialPageRoute(
              builder: (_) =>
                  UpcomingTripDetailPage(
                    trip: trip,
                    preferences: preferences,
                    itinerary: itinerary,
                  ),
            ),
          );
        },
        icon: const Icon(
          Icons.tune_rounded,
          size: 20,
        ),
        label: const Text(
          'Continue Preparing Trip',
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryBlue,
          side: const BorderSide(
            color: primaryBlue,
            width: 1.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              25,
            ),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildHomeButton(
      BuildContext context,
      ) {
    return SizedBox(
      height: 50,
      child: TextButton.icon(
        onPressed: () {
          Navigator.of(context)
              .popUntil(
                (route) => route.isFirst,
          );
        },
        icon: const Icon(
          Icons.home_rounded,
          size: 19,
        ),
        label: const Text(
          'Back to Home',
        ),
        style: TextButton.styleFrom(
          foregroundColor: primaryBlue,
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BACK BUTTON
  // ============================================================

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor:
      Colors.black.withOpacity(.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder:
        const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 50,
          height: 50,
          child: Icon(
            icon,
            color: darkBlue,
            size: 26,
          ),
        ),
      ),
    );
  }
}
