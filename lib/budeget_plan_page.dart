import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class BudgetPlanPage extends StatefulWidget {
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  const BudgetPlanPage({
    super.key,
    required this.preferences,
    required this.itinerary,
  });

  @override
  State<BudgetPlanPage> createState() => _BudgetPlanPageState();
}

class _BudgetPlanPageState extends State<BudgetPlanPage> {
  // ============================================================
  // COLORS
  // ============================================================

  static const Color darkBlue = Color(0xFF07195B);
  static const Color textGrey = Color(0xFF75809E);

  static const Color foodColor = Color(0xFFFF5D96);
  static const Color ticketColor = Color(0xFFFFAA17);
  static const Color transportColor = Color(0xFF4D93F7);

  static const Color foodBackground = Color(0xFFFFF1F6);
  static const Color ticketBackground = Color(0xFFFFF7E7);
  static const Color transportBackground = Color(0xFFEEF6FF);

  // ============================================================
  // EXPANSION
  // ============================================================

  bool foodExpanded = true;
  bool ticketExpanded = true;
  bool transportExpanded = true;

  // ============================================================
  // PREFERENCES
  // ============================================================

  double get totalBudget {
    return _toDouble(
      widget.preferences['budget_max'],
    );
  }

  int get durationDays {
    return _toInt(
      widget.preferences['duration_days'],
    );
  }

  String get destination {
    return widget.preferences['destination']?.toString() ?? '';
  }

  String get travelStyle {
    return widget.preferences['travel_style']?.toString() ?? '';
  }

  // ============================================================
  // ENTRY TICKETS
  // ============================================================

  double get entryTickets {
    double total = 0;

    for (final day in widget.itinerary) {
      final stops = List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        total += _toDouble(
          stop['entry_fee'],
        );
      }
    }

    return total;
  }

  // ============================================================
  // DISTANCE
  // ============================================================

  double get totalDistanceKm {
    double total = 0;

    for (final day in widget.itinerary) {
      final stops = List<Map<String, dynamic>>.from(
        day['stops'] ?? [],
      );

      for (final stop in stops) {
        total += _toDouble(
          stop['distance_km'],
        );
      }
    }

    return total;
  }

  // ============================================================
  // TRANSPORTATION
  // ============================================================

  double get transportation {
    if (totalBudget <= 0) {
      return 0;
    }

    // Planning estimate:
    // distance-based transport allocation.
    //
    // This is a rule, not a hardcoded final amount.
    double estimated = totalDistanceKm * 1.20;

    // Give each travel day a small transport allowance.
    estimated += durationDays * 15;

    // Prevent transport consuming too much of total budget.
    final maxTransport = totalBudget * 0.35;

    return estimated.clamp(
      0,
      maxTransport,
    );
  }

  // ============================================================
  // FOOD
  // ============================================================

  double get foodAndDrinks {
    final remaining =
        totalBudget -
            entryTickets -
            transportation;

    if (remaining <= 0) {
      return 0;
    }

    return remaining;
  }

  // ============================================================
  // PERCENTAGES
  // ============================================================

  double _percentage(double amount) {
    if (totalBudget <= 0) {
      return 0;
    }

    return (amount / totalBudget) * 100;
  }

  double get foodPercentage {
    return _percentage(
      foodAndDrinks,
    );
  }

  double get ticketPercentage {
    return _percentage(
      entryTickets,
    );
  }

  double get transportPercentage {
    return _percentage(
      transportation,
    );
  }

  // ============================================================
  // FOOD DETAIL
  // ============================================================

  double get mealsBudget {
    return foodAndDrinks * 0.60;
  }

  double get snacksBudget {
    return foodAndDrinks * 0.25;
  }

  double get otherFoodBudget {
    return foodAndDrinks -
        mealsBudget -
        snacksBudget;
  }

  // ============================================================
  // TICKET DETAIL
  // ============================================================

  double get attractionTicketBudget {
    return entryTickets * 0.75;
  }

  double get experienceBudget {
    return entryTickets -
        attractionTicketBudget;
  }

  // ============================================================
  // TRANSPORT DETAIL
  // ============================================================

  double get publicTransportBudget {
    return transportation * 0.60;
  }

  double get rideParkingBudget {
    return transportation -
        publicTransportBudget;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          padding: const EdgeInsets.fromLTRB(
            18,
            12,
            18,
            24,
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================================================
              // HEADER
              // ==================================================

              _buildHeader(),

              const SizedBox(height: 25),

              // ==================================================
              // TOTAL BUDGET
              // ==================================================

              _buildTotalBudgetCard(),

              const SizedBox(height: 18),

              // ==================================================
              // BREAKDOWN
              // ==================================================

              _buildBreakdownCard(),

              const SizedBox(height: 21),

              // ==================================================
              // DETAILS TITLE
              // ==================================================

              const Row(
                children: [
                  Text(
                    '📋',
                    style: TextStyle(
                      fontSize: 21,
                    ),
                  ),

                  SizedBox(width: 8),

                  Text(
                    'Breakdown Details',
                    style: TextStyle(
                      color: darkBlue,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 13),

              // ==================================================
              // FOOD
              // ==================================================

              _buildFoodDetails(),

              const SizedBox(height: 10),

              // ==================================================
              // TICKETS
              // ==================================================

              _buildTicketDetails(),

              const SizedBox(height: 10),

              // ==================================================
              // TRANSPORT
              // ==================================================

              _buildTransportDetails(),

              const SizedBox(height: 18),

              // ==================================================
              // TIP
              // ==================================================

              _buildTipCard(),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return SizedBox(
      height: 82,

      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 0,
            top: 5,
            child: _circleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () {
                Navigator.pop(context);
              },
            ),
          ),

          const Positioned(
            left: 70,
            right: 70,
            top: 4,
            child: Column(
              children: [
                Text(
                  'Budget Plan',
                  style: TextStyle(
                    color: darkBlue,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                  ),
                ),

                SizedBox(height: 5),

                Text(
                  'See where your money goes ✨',
                  style: TextStyle(
                    color: Color(0xFF687394),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            right: 0,
            top: 5,
            child: _circleButton(
              icon: Icons.ios_share_rounded,
              onTap: _shareBudget,
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: Colors.black.withOpacity(.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          18,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(
          18,
        ),
        onTap: onTap,
        child: SizedBox(
          width: 54,
          height: 54,
          child: Icon(
            icon,
            color: darkBlue,
            size: 27,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TOTAL BUDGET CARD
  // ============================================================

  Widget _buildTotalBudgetCard() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.fromLTRB(
        18,
        17,
        18,
        17,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          24,
        ),
        border: Border.all(
          color: const Color(
            0xFFE8ECF5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              .045,
            ),
            blurRadius: 18,
            offset: const Offset(
              0,
              6,
            ),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Budget',
                      style: TextStyle(
                        color: Color(
                          0xFF687394,
                        ),
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      _moneyLarge(
                        totalBudget,
                      ),
                      style: const TextStyle(
                        color: Color(
                          0xFF6A38F4,
                        ),
                        fontSize: 37,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                width: 118,
                height: 82,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    20,
                  ),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFFFF1FA),
                      Color(0xFFF4FFF2),
                    ],
                  ),
                ),
                child: const Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: 14,
                      top: 15,
                      child: Text(
                        '🧮',
                        style: TextStyle(
                          fontSize: 40,
                        ),
                      ),
                    ),

                    Positioned(
                      right: 10,
                      bottom: 8,
                      child: Text(
                        '💵',
                        style: TextStyle(
                          fontSize: 42,
                        ),
                      ),
                    ),

                    Positioned(
                      left: 57,
                      bottom: 5,
                      child: Text(
                        '🪙',
                        style: TextStyle(
                          fontSize: 29,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: _topBudgetCategory(
                  icon: '🍴',
                  title: 'Food & Drinks',
                  amount: foodAndDrinks,
                  percentage: foodPercentage,
                  color: foodColor,
                  background: foodBackground,
                ),
              ),

              const SizedBox(width: 7),

              Expanded(
                child: _topBudgetCategory(
                  icon: '🎟️',
                  title: 'Entry Tickets',
                  amount: entryTickets,
                  percentage: ticketPercentage,
                  color: ticketColor,
                  background: ticketBackground,
                ),
              ),

              const SizedBox(width: 7),

              Expanded(
                child: _topBudgetCategory(
                  icon: '🚌',
                  title: 'Transportation',
                  amount: transportation,
                  percentage: transportPercentage,
                  color: transportColor,
                  background: transportBackground,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _topBudgetCategory({
    required String icon,
    required String title,
    required double amount,
    required double percentage,
    required Color color,
    required Color background,
  }) {
    return Container(
      height: 103,

      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 9,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          16,
        ),
        border: Border.all(
          color: const Color(
            0xFFE9EDF4,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(
                    11,
                  ),
                ),
                child: Text(
                  icon,
                  style: const TextStyle(
                    fontSize: 20,
                  ),
                ),
              ),

              const SizedBox(width: 6),

              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  style: const TextStyle(
                    color: darkBlue,
                    fontSize: 10.5,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const Spacer(),

          Text(
            _money(amount),
            style: const TextStyle(
              color: darkBlue,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),

          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${percentage.round()}%',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BREAKDOWN
  // ============================================================

  Widget _buildBreakdownCard() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.fromLTRB(
        17,
        15,
        17,
        17,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          24,
        ),
        border: Border.all(
          color: const Color(
            0xFFE8ECF5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              .04,
            ),
            blurRadius: 17,
            offset: const Offset(
              0,
              5,
            ),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text(
                '◔',
                style: TextStyle(
                  color: Color(
                    0xFF8254F3,
                  ),
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                ),
              ),

              SizedBox(width: 8),

              Text(
                'Budget Breakdown',
                style: TextStyle(
                  color: darkBlue,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),

              Spacer(),

              Text(
                '✨',
                style: TextStyle(
                  fontSize: 22,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                flex: 5,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: BudgetDonutPainter(
                      foodAmount: foodAndDrinks,
                      ticketAmount: entryTickets,
                      transportAmount:
                      transportation,
                      totalBudget: totalBudget,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Text(
                            _moneyLarge(
                              totalBudget,
                            ),
                            textAlign:
                            TextAlign.center,
                            style:
                            const TextStyle(
                              color: darkBlue,
                              fontSize: 17,
                              fontWeight:
                              FontWeight.w900,
                            ),
                          ),

                          const SizedBox(height: 2),

                          const Text(
                            'Total',
                            style: TextStyle(
                              color: textGrey,
                              fontSize: 10,
                              fontWeight:
                              FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 15),

              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    _breakdownLegend(
                      icon: '🍴',
                      title: 'Food & Drinks',
                      amount: foodAndDrinks,
                      percentage:
                      foodPercentage,
                      color: foodColor,
                      background:
                      foodBackground,
                    ),

                    _legendDivider(),

                    _breakdownLegend(
                      icon: '🎟️',
                      title: 'Entry Tickets',
                      amount: entryTickets,
                      percentage:
                      ticketPercentage,
                      color: ticketColor,
                      background:
                      ticketBackground,
                    ),

                    _legendDivider(),

                    _breakdownLegend(
                      icon: '🚌',
                      title: 'Transportation',
                      amount: transportation,
                      percentage:
                      transportPercentage,
                      color: transportColor,
                      background:
                      transportBackground,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _breakdownLegend({
    required String icon,
    required String title,
    required double amount,
    required double percentage,
    required Color color,
    required Color background,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 9,
      ),

      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(
                13,
              ),
            ),
            child: Text(
              icon,
              style: const TextStyle(
                fontSize: 23,
              ),
            ),
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: darkBlue,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          Column(
            crossAxisAlignment:
            CrossAxisAlignment.end,
            children: [
              Text(
                _money(
                  amount,
                ),
                style: const TextStyle(
                  color: darkBlue,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                '${percentage.round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(width: 7),

          const Icon(
            Icons.chevron_right_rounded,
            color: darkBlue,
            size: 22,
          ),
        ],
      ),
    );
  }

  Widget _legendDivider() {
    return const Divider(
      height: 1,
      color: Color(
        0xFFEEF1F5,
      ),
    );
  }

  // ============================================================
  // FOOD DETAILS
  // ============================================================

  Widget _buildFoodDetails() {
    return _detailsCard(
      icon: '🍴',
      title: 'Food & Drinks',
      subtitle: 'Meals, snacks & beverages',
      amount: foodAndDrinks,
      color: foodColor,
      background: foodBackground,
      expanded: foodExpanded,
      trailingIllustration: '🍔🥤',
      onToggle: () {
        setState(() {
          foodExpanded =
          !foodExpanded;
        });
      },
      details: [
        _DetailItem(
          title:
          'Meals (Lunch & Dinner)',
          amount: mealsBudget,
        ),
        _DetailItem(
          title:
          'Snacks & Beverages',
          amount: snacksBudget,
        ),
        _DetailItem(
          title: 'Others',
          amount: otherFoodBudget,
        ),
      ],
    );
  }

  // ============================================================
  // TICKET DETAILS
  // ============================================================

  Widget _buildTicketDetails() {
    return _detailsCard(
      icon: '🎟️',
      title: 'Entry Tickets',
      subtitle:
      'Attractions & activities',
      amount: entryTickets,
      color: ticketColor,
      background: ticketBackground,
      expanded: ticketExpanded,
      trailingIllustration: '🎡',
      onToggle: () {
        setState(() {
          ticketExpanded =
          !ticketExpanded;
        });
      },
      details: [
        _DetailItem(
          title:
          'Popular Attractions',
          amount:
          attractionTicketBudget,
        ),
        _DetailItem(
          title:
          'Experiences & Activities',
          amount:
          experienceBudget,
        ),
      ],
    );
  }

  // ============================================================
  // TRANSPORT DETAILS
  // ============================================================

  Widget _buildTransportDetails() {
    return _detailsCard(
      icon: '🚌',
      title: 'Transportation',
      subtitle: 'Public transport / rides',
      amount: transportation,
      color: transportColor,
      background:
      transportBackground,
      expanded:
      transportExpanded,
      trailingIllustration:
      '🚌📍',
      onToggle: () {
        setState(() {
          transportExpanded =
          !transportExpanded;
        });
      },
      details: [
        _DetailItem(
          title:
          'Public Transport (Bus, LRT, MRT)',
          amount:
          publicTransportBudget,
        ),
        _DetailItem(
          title:
          'Rides & Parking',
          amount:
          rideParkingBudget,
        ),
      ],
    );
  }

  // ============================================================
  // DETAILS CARD
  // ============================================================

  Widget _detailsCard({
    required String icon,
    required String title,
    required String subtitle,
    required double amount,
    required Color color,
    required Color background,
    required bool expanded,
    required String trailingIllustration,
    required VoidCallback onToggle,
    required List<_DetailItem> details,
  }) {
    return AnimatedContainer(
      duration: const Duration(
        milliseconds: 180,
      ),

      width: double.infinity,

      padding: const EdgeInsets.fromLTRB(
        13,
        12,
        13,
        11,
      ),

      decoration: BoxDecoration(
        color: background.withOpacity(
          .65,
        ),
        borderRadius: BorderRadius.circular(
          19,
        ),
        border: Border.all(
          color: color.withOpacity(
            .16,
          ),
        ),
      ),

      child: Column(
        children: [
          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Container(
                width: 47,
                height: 47,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
                child: Text(
                  icon,
                  style: const TextStyle(
                    fontSize: 25,
                  ),
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: darkBlue,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: textGrey,
                        fontSize: 11,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Row(
                      children: [
                        const Text(
                          'Estimated: ',
                          style: TextStyle(
                            color: textGrey,
                            fontSize: 11,
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),
                        Text(
                          _money(
                            amount,
                          ),
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight:
                            FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Text(
                trailingIllustration,
                style: const TextStyle(
                  fontSize: 31,
                ),
              ),

              IconButton(
                visualDensity:
                VisualDensity.compact,
                onPressed: onToggle,
                icon: AnimatedRotation(
                  turns:
                  expanded ? 0 : .5,
                  duration: const Duration(
                    milliseconds: 180,
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_up_rounded,
                    color: darkBlue,
                    size: 28,
                  ),
                ),
              ),
            ],
          ),

          if (expanded) ...[
            const SizedBox(height: 9),

            ...List.generate(
              details.length,
                  (
                  index,
                  ) {
                final item =
                details[index];

                return Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    vertical: 3,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.title,
                                style:
                                const TextStyle(
                                  color:
                                  Color(
                                    0xFF485675,
                                  ),
                                  fontSize:
                                  10.5,
                                  fontWeight:
                                  FontWeight
                                      .w600,
                                ),
                              ),
                            ),

                            const SizedBox(width: 6),

                            Expanded(
                              child: Container(
                                height: 1,
                                decoration:
                                BoxDecoration(
                                  border:
                                  Border(
                                    bottom:
                                    BorderSide(
                                      color: color
                                          .withOpacity(
                                        .18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 7),

                      Text(
                        _money(
                          item.amount,
                        ),
                        style: const TextStyle(
                          color: Color(
                            0xFF485675,
                          ),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // TIP
  // ============================================================

  Widget _buildTipCard() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),

      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(
              0xFFFFF4FB,
            ),
            Color(
              0xFFF5F0FF,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(
          18,
        ),
        border: Border.all(
          color: const Color(
            0xFFE7DDFB,
          ),
        ),
      ),

      child: const Row(
        children: [
          Text(
            '🐷',
            style: TextStyle(
              fontSize: 42,
            ),
          ),

          SizedBox(width: 11),

          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Tip: ',
                    style: TextStyle(
                      color: Color(
                        0xFF8A44F2,
                      ),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(
                    text:
                    'Use public transport and buy tickets online to save more!',
                    style: TextStyle(
                      color: Color(
                        0xFF65708F,
                      ),
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          SizedBox(width: 8),

          Text(
            '🎟️',
            style: TextStyle(
              fontSize: 34,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SHARE
  // ============================================================

  Future<void> _shareBudget() async {
    final text = '''
Malaysia Go Budget Plan

Destination: $destination
Travel Style: $travelStyle

Total Budget: ${_money(totalBudget)}
Food & Drinks: ${_money(foodAndDrinks)}
Entry Tickets: ${_money(entryTickets)}
Transportation: ${_money(transportation)}
''';

    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject:
        'Malaysia Go Budget Plan',
      ),
    );
  }

  // ============================================================
  // FORMAT
  // ============================================================

  String _money(double value) {
    return 'RM ${value.toStringAsFixed(0)}';
  }

  String _moneyLarge(double value) {
    return 'RM ${value.toStringAsFixed(0)}';
  }

  double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  int _toInt(dynamic value) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}

// ============================================================
// DETAIL ITEM
// ============================================================

class _DetailItem {
  final String title;
  final double amount;

  const _DetailItem({
    required this.title,
    required this.amount,
  });
}

// ============================================================
// DONUT CHART
// ============================================================

class BudgetDonutPainter extends CustomPainter {
  final double foodAmount;
  final double ticketAmount;
  final double transportAmount;
  final double totalBudget;

  BudgetDonutPainter({
    required this.foodAmount,
    required this.ticketAmount,
    required this.transportAmount,
    required this.totalBudget,
  });

  static const Color foodColor =
  Color(0xFFFF5D96);

  static const Color ticketColor =
  Color(0xFFFFAA17);

  static const Color transportColor =
  Color(0xFF4D93F7);

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final Offset center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final double radius =
        math.min(
          size.width,
          size.height,
        ) /
            2;

    final Rect rect = Rect.fromCircle(
      center: center,
      radius: radius * .86,
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .35
      ..strokeCap = StrokeCap.butt;

    if (totalBudget <= 0) {
      paint.color = const Color(
        0xFFE9EDF4,
      );

      canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        paint,
      );

      return;
    }

    final List<_ChartSegment> segments = [
      _ChartSegment(
        value: foodAmount,
        color: foodColor,
      ),
      _ChartSegment(
        value: ticketAmount,
        color: ticketColor,
      ),
      _ChartSegment(
        value: transportAmount,
        color: transportColor,
      ),
    ];

    double startAngle =
        -math.pi / 2;

    for (final segment in segments) {
      if (segment.value <= 0) {
        continue;
      }

      final double fraction =
          segment.value /
              totalBudget;

      final double sweep =
          math.pi *
              2 *
              fraction;

      paint.color =
          segment.color;

      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        paint,
      );

      _drawPercentage(
        canvas: canvas,
        center: center,
        radius: radius,
        startAngle: startAngle,
        sweepAngle: sweep,
        percentage:
        fraction * 100,
      );

      startAngle += sweep;
    }
  }

  void _drawPercentage({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double startAngle,
    required double sweepAngle,
    required double percentage,
  }) {
    if (percentage < 7) {
      return;
    }

    final double middle =
        startAngle +
            sweepAngle / 2;

    final double labelRadius =
        radius * .70;

    final Offset position =
    Offset(
      center.dx +
          math.cos(
            middle,
          ) *
              labelRadius,
      center.dy +
          math.sin(
            middle,
          ) *
              labelRadius,
    );

    final TextPainter painter =
    TextPainter(
      text: TextSpan(
        text:
        '${percentage.round()}%',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection:
      TextDirection.ltr,
    )..layout();

    painter.paint(
      canvas,
      Offset(
        position.dx -
            painter.width / 2,
        position.dy -
            painter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(
      covariant BudgetDonutPainter oldDelegate,
      ) {
    return oldDelegate.foodAmount !=
        foodAmount ||
        oldDelegate.ticketAmount !=
            ticketAmount ||
        oldDelegate.transportAmount !=
            transportAmount ||
        oldDelegate.totalBudget !=
            totalBudget;
  }
}

class _ChartSegment {
  final double value;
  final Color color;

  const _ChartSegment({
    required this.value,
    required this.color,
  });
}