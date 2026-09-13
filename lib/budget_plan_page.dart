import 'dart:math' as math;

import 'package:flutter/material.dart';

class BudgetPlanPage extends StatefulWidget {
  final String destination;
  final double budgetMin;
  final double budgetMax;
  final List<Map<String, dynamic>> days;

  const BudgetPlanPage({
    super.key,
    required this.destination,
    required this.budgetMin,
    required this.budgetMax,
    required this.days,
  });

  @override
  State<BudgetPlanPage> createState() => _BudgetPlanPageState();
}

class _BudgetPlanPageState extends State<BudgetPlanPage> {
  static const Color darkBlue = Color(0xFF07195B);
  static const Color purple = Color(0xFF7448FF);
  static const Color pink = Color(0xFFFF5C9C);
  static const Color orange = Color(0xFFFFB11B);
  static const Color blue = Color(0xFF5E9AF7);
  static const Color textGrey = Color(0xFF7C86A5);
  static const Color border = Color(0xFFE8ECF7);

  bool foodExpanded = true;
  bool ticketExpanded = true;
  bool transportExpanded = true;

  List<Map<String, dynamic>> get _allStops {
    final List<Map<String, dynamic>> result = [];

    for (final day in widget.days) {
      final dynamic rawStops = day['stops'];

      if (rawStops is! List) {
        continue;
      }

      for (final dynamic rawStop in rawStops) {
        if (rawStop is Map) {
          result.add(
            Map<String, dynamic>.from(rawStop),
          );
        }
      }
    }

    return result;
  }

  double get _ticketCost {
    double value = 0;

    for (final stop in _allStops) {
      value += _toDouble(stop['entry_fee']);
    }

    return value;
  }

  double get _transportCost {
    double value = 0;

    for (final stop in _allStops) {
      final dynamic raw = stop['estimated_transport_cost'];

      if (raw != null) {
        value += _toDouble(raw);
      }
    }

    return value;
  }

  int get _pendingPublicTransportLegs {
    int value = 0;

    for (final stop in _allStops) {
      final String mode =
          stop['transport_mode']?.toString().trim().toLowerCase() ?? '';

      final bool publicMode =
          mode == 'transit' ||
              mode == 'public_transport' ||
              mode == 'public transport' ||
              mode == 'bus' ||
              mode == 'ferry';

      if (publicMode && stop['estimated_transport_cost'] == null) {
        value++;
      }
    }

    return value;
  }

  int get _mealStopCount {
    int value = 0;

    for (final stop in _allStops) {
      final String type =
          stop['item_type']?.toString().trim().toLowerCase() ?? '';

      if (type == 'breakfast' ||
          type == 'lunch' ||
          type == 'dinner' ||
          type == 'meal') {
        value++;
      }
    }

    return value;
  }

  double get _knownFoodCost {
    double value = 0;

    for (final stop in _allStops) {
      final dynamic raw =
          stop['estimated_food_cost'] ??
              stop['estimated_meal_cost'] ??
              stop['meal_cost'];

      if (raw != null) {
        value += _toDouble(raw);
      }
    }

    return value;
  }

  /// Food pricing is often unavailable at place level.
  ///
  /// We deliberately do NOT invent a restaurant price. When exact/estimated
  /// meal prices exist in the data, they are used. Otherwise this is shown as
  /// a suggested reserve from the user's own trip budget, not as a factual
  /// restaurant price.
  double get _foodReserve {
    if (_knownFoodCost > 0) {
      return _knownFoodCost;
    }

    if (widget.budgetMax <= 0) {
      return 0;
    }

    final double remainingAfterKnown =
    math.max(
      0,
      widget.budgetMax - _ticketCost - _transportCost,
    ).toDouble();

    // A planning reserve only. It is capped by the remaining user budget.
    final double suggested =
        widget.budgetMax * 0.35;

    return math.min(
      remainingAfterKnown,
      suggested,
    );
  }

  double get _plannedSpend =>
      _foodReserve + _ticketCost + _transportCost;

  double get _displayBudget {
    if (widget.budgetMax > 0) {
      return widget.budgetMax;
    }

    if (widget.budgetMin > 0) {
      return math.max(
        widget.budgetMin,
        _plannedSpend,
      );
    }

    return _plannedSpend;
  }

  double get _remaining =>
      math.max(
        0,
        _displayBudget - _plannedSpend,
      ).toDouble();

  double _percentage(
      double value,
      ) {
    if (_plannedSpend <= 0) {
      return 0;
    }

    return value / _plannedSpend;
  }

  @override
  Widget build(BuildContext context) {
    final double food = _foodReserve;
    final double tickets = _ticketCost;
    final double transport = _transportCost;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFEFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        leadingWidth: 74,
        leading: Padding(
          padding: const EdgeInsets.only(
            left: 18,
            top: 6,
            bottom: 6,
          ),
          child: _roundIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
        ),
        title: Column(
          children: [
            const Text(
              'Budget Plan',
              style: TextStyle(
                color: darkBlue,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'See where your money goes ✨',
              style: TextStyle(
                color: darkBlue.withValues(alpha: 0.75),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(
              right: 18,
              top: 6,
              bottom: 6,
            ),
            child: _roundIconButton(
              icon: Icons.ios_share_rounded,
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Budget sharing can be connected to your share flow.',
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            28,
          ),
          children: [
            _buildHeroBudgetCard(
              food: food,
              tickets: tickets,
              transport: transport,
            ),
            const SizedBox(height: 18),
            _buildBreakdownCard(
              food: food,
              tickets: tickets,
              transport: transport,
            ),
            const SizedBox(height: 18),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Text(
                    '📋',
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(width: 9),
                  Text(
                    'Breakdown Details',
                    style: TextStyle(
                      color: darkBlue,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _buildDetailCard(
              type: _BudgetType.food,
              title: 'Food & Drinks',
              subtitle: _knownFoodCost > 0
                  ? 'Meal estimates from itinerary data'
                  : 'Suggested meal reserve',
              amount: food,
              expanded: foodExpanded,
              onTap: () {
                setState(() {
                  foodExpanded = !foodExpanded;
                });
              },
              children: _foodRows(),
            ),
            const SizedBox(height: 10),
            _buildDetailCard(
              type: _BudgetType.ticket,
              title: 'Entry Tickets',
              subtitle: 'Attractions & activities',
              amount: tickets,
              expanded: ticketExpanded,
              onTap: () {
                setState(() {
                  ticketExpanded = !ticketExpanded;
                });
              },
              children: _ticketRows(),
            ),
            const SizedBox(height: 10),
            _buildDetailCard(
              type: _BudgetType.transport,
              title: 'Transportation',
              subtitle: _pendingPublicTransportLegs > 0
                  ? '$_pendingPublicTransportLegs public fare(s) still pending'
                  : 'Known public transport / walking legs',
              amount: transport,
              expanded: transportExpanded,
              onTap: () {
                setState(() {
                  transportExpanded = !transportExpanded;
                });
              },
              children: _transportRows(),
            ),
            const SizedBox(height: 16),
            _buildTipCard(),
          ],
        ),
      ),
    );
  }

  Widget _roundIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Center(
          child: Icon(
            icon,
            color: darkBlue,
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBudgetCard({
    required double food,
    required double tickets,
    required double transport,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _whiteCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Budget',
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'RM ${_money(_displayBudget)}',
                      style: const TextStyle(
                        color: purple,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.2,
                      ),
                    ),
                    if (widget.destination.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        widget.destination,
                        style: const TextStyle(
                          color: textGrey,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: 122,
                height: 78,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFFFF0F7),
                      Color(0xFFF4F1FF),
                    ],
                  ),
                ),
                child: const Text(
                  '🧮  🪙\n   💵 ✨',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _summaryTile(
                  type: _BudgetType.food,
                  title: 'Food & Drinks',
                  amount: food,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryTile(
                  type: _BudgetType.ticket,
                  title: 'Entry Tickets',
                  amount: tickets,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryTile(
                  type: _BudgetType.transport,
                  title: 'Transportation',
                  amount: transport,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: purple,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Remaining after this plan',
                    style: TextStyle(
                      color: darkBlue,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  'RM ${_money(_remaining)}',
                  style: const TextStyle(
                    color: darkBlue,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryTile({
    required _BudgetType type,
    required String title,
    required double amount,
  }) {
    final _BudgetStyle style = _style(type);

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: style.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              style.emoji,
              style: const TextStyle(fontSize: 21),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: darkBlue,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'RM ${_money(amount)}',
            style: const TextStyle(
              color: darkBlue,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${(_percentage(amount) * 100).round()}%',
            style: TextStyle(
              color: style.strong,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownCard({
    required double food,
    required double tickets,
    required double transport,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _whiteCardDecoration(),
      child: Column(
        children: [
          const Row(
            children: [
              Text(
                '◔',
                style: TextStyle(
                  color: purple,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Budget Breakdown',
                style: TextStyle(
                  color: darkBlue,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Spacer(),
              Text(
                '✨',
                style: TextStyle(fontSize: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 150,
                height: 150,
                child: CustomPaint(
                  painter: _DonutPainter(
                    food: food,
                    tickets: tickets,
                    transport: transport,
                    pink: pink,
                    orange: orange,
                    blue: blue,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'RM ${_money(_plannedSpend)}',
                          style: const TextStyle(
                            color: darkBlue,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'Planned',
                          style: TextStyle(
                            color: textGrey,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    _legendRow(
                      _BudgetType.food,
                      'Food & Drinks',
                      food,
                    ),
                    const Divider(height: 22, color: border),
                    _legendRow(
                      _BudgetType.ticket,
                      'Entry Tickets',
                      tickets,
                    ),
                    const Divider(height: 22, color: border),
                    _legendRow(
                      _BudgetType.transport,
                      'Transportation',
                      transport,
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

  Widget _legendRow(
      _BudgetType type,
      String title,
      double amount,
      ) {
    final _BudgetStyle style = _style(type);

    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: style.soft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            style.emoji,
            style: const TextStyle(fontSize: 20),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: darkBlue,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'RM ${_money(amount)}',
              style: const TextStyle(
                color: darkBlue,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              '${(_percentage(amount) * 100).round()}%',
              style: TextStyle(
                color: style.strong,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailCard({
    required _BudgetType type,
    required String title,
    required String subtitle,
    required double amount,
    required bool expanded,
    required VoidCallback onTap,
    required List<Widget> children,
  }) {
    final _BudgetStyle style = _style(type);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: style.border,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                14,
                14,
                14,
                13,
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: style.soft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      style.emoji,
                      style: const TextStyle(fontSize: 25),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Planned: RM ${_money(amount)}',
                          style: TextStyle(
                            color: style.strong,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 180),
                    turns: expanded ? 0.5 : 0,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: darkBlue,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                14,
                0,
                14,
                14,
              ),
              child: Column(
                children: children,
              ),
            ),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 180),
          ),
        ],
      ),
    );
  }

  List<Widget> _foodRows() {
    final List<Widget> rows = [];

    if (_knownFoodCost > 0) {
      for (final stop in _allStops) {
        final dynamic raw =
            stop['estimated_food_cost'] ??
                stop['estimated_meal_cost'] ??
                stop['meal_cost'];

        if (raw == null || _toDouble(raw) <= 0) {
          continue;
        }

        rows.add(
          _detailRow(
            stop['name']?.toString() ?? 'Meal',
            _toDouble(raw),
          ),
        );
      }
    } else {
      rows.add(
        _messageRow(
          _mealStopCount > 0
              ? '$_mealStopCount meal stop(s) are planned. Your place data has no meal price, so this is a budget reserve—not an invented restaurant price.'
              : 'No meal pricing is available yet. The reserve is kept inside your selected trip budget.',
        ),
      );
    }

    return rows;
  }

  List<Widget> _ticketRows() {
    final List<Widget> rows = [];

    for (final stop in _allStops) {
      final double fee = _toDouble(stop['entry_fee']);

      if (fee <= 0) {
        continue;
      }

      rows.add(
        _detailRow(
          stop['name']?.toString() ?? 'Attraction',
          fee,
        ),
      );
    }

    if (rows.isEmpty) {
      rows.add(
        _messageRow(
          'No paid attraction fees are currently recorded for this itinerary.',
        ),
      );
    }

    return rows;
  }

  List<Widget> _transportRows() {
    final List<Widget> rows = [];

    for (int dayIndex = 0;
    dayIndex < widget.days.length;
    dayIndex++) {
      final dynamic rawStops = widget.days[dayIndex]['stops'];

      if (rawStops is! List) {
        continue;
      }

      final List<Map<String, dynamic>> stops = rawStops
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      for (int i = 1; i < stops.length; i++) {
        final Map<String, dynamic> from = stops[i - 1];
        final Map<String, dynamic> to = stops[i];

        final String mode =
            to['transport_mode']?.toString().trim() ?? 'Transport';

        final dynamic rawCost = to['estimated_transport_cost'];

        final String title =
            'Day ${dayIndex + 1}: '
            '${from['name'] ?? ''} → ${to['name'] ?? ''}';

        if (rawCost != null) {
          rows.add(
            _detailRow(
              '$title\n$mode',
              _toDouble(rawCost),
            ),
          );
        } else {
          final String normalized = mode.toLowerCase();

          if (normalized == 'transit' ||
              normalized == 'public_transport' ||
              normalized == 'public transport' ||
              normalized == 'bus' ||
              normalized == 'ferry') {
            rows.add(
              _pendingRow(
                '$title\n$mode',
              ),
            );
          }
        }
      }
    }

    if (rows.isEmpty) {
      rows.add(
        _messageRow(
          'No paid transportation is currently recorded. Walking legs remain RM 0.',
        ),
      );
    }

    return rows;
  }

  Widget _detailRow(
      String label,
      double value,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: darkBlue,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'RM ${_money(value)}',
            style: const TextStyle(
              color: darkBlue,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingRow(
      String label,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: darkBlue,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'Fare pending',
            style: TextStyle(
              color: orange,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageRow(
      String message,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: textGrey,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildTipCard() {
    final String text;

    if (_pendingPublicTransportLegs > 0) {
      text =
      'Open the public transport option for the pending leg(s). '
          'Once Rapid Penang / ferry fare is returned, this budget page '
          'adds it automatically.';
    } else if (_remaining > 0) {
      text =
      'You still have RM ${_money(_remaining)} unallocated. '
          'Keep it as a buffer for snacks, parking, or spontaneous stops.';
    } else {
      text =
      'Your planned amount is close to the selected budget. '
          'Use walking or public transport where suitable to reduce cost.';
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFFF7FB),
            Color(0xFFF3F0FF),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8DAFF),
        ),
      ),
      child: Row(
        children: [
          const Text(
            '🐷✨',
            style: TextStyle(fontSize: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Tip: ',
                    style: TextStyle(
                      color: purple,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(
                    text: text,
                    style: const TextStyle(
                      color: darkBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _whiteCardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: border,
      ),
      boxShadow: [
        BoxShadow(
          color: darkBlue.withValues(alpha: 0.05),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  _BudgetStyle _style(
      _BudgetType type,
      ) {
    switch (type) {
      case _BudgetType.food:
        return const _BudgetStyle(
          emoji: '🍴',
          strong: pink,
          soft: Color(0xFFFFECF4),
          background: Color(0xFFFFF9FC),
          border: Color(0xFFFFDCEB),
        );

      case _BudgetType.ticket:
        return const _BudgetStyle(
          emoji: '🎟️',
          strong: orange,
          soft: Color(0xFFFFF3D8),
          background: Color(0xFFFFFCF3),
          border: Color(0xFFFFE8AF),
        );

      case _BudgetType.transport:
        return const _BudgetStyle(
          emoji: '🚌',
          strong: blue,
          soft: Color(0xFFEAF3FF),
          background: Color(0xFFF7FBFF),
          border: Color(0xFFD8E8FF),
        );
    }
  }

  String _money(
      double value,
      ) {
    if ((value - value.round()).abs() < 0.005) {
      return value.round().toString();
    }

    return value.toStringAsFixed(2);
  }

  double _toDouble(
      dynamic value,
      ) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    ) ??
        0;
  }
}

enum _BudgetType {
  food,
  ticket,
  transport,
}

class _BudgetStyle {
  final String emoji;
  final Color strong;
  final Color soft;
  final Color background;
  final Color border;

  const _BudgetStyle({
    required this.emoji,
    required this.strong,
    required this.soft,
    required this.background,
    required this.border,
  });
}

class _DonutPainter extends CustomPainter {
  final double food;
  final double tickets;
  final double transport;

  final Color pink;
  final Color orange;
  final Color blue;

  const _DonutPainter({
    required this.food,
    required this.tickets,
    required this.transport,
    required this.pink,
    required this.orange,
    required this.blue,
  });

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final Offset center =
    Offset(
      size.width / 2,
      size.height / 2,
    );

    final double radius =
        math.min(
          size.width,
          size.height,
        ) /
            2 -
            10;

    final Rect rect =
    Rect.fromCircle(
      center: center,
      radius: radius,
    );

    final double total =
        food + tickets + transport;

    final Paint backgroundPaint =
    Paint()
      ..color = const Color(0xFFF0F3FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      backgroundPaint,
    );

    if (total <= 0) {
      return;
    }

    final Paint paint =
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeCap = StrokeCap.butt;

    const double gap = 0.035;
    double startAngle = -math.pi / 2;

    void drawSegment(
        double value,
        Color color,
        ) {
      if (value <= 0) {
        return;
      }

      final double rawSweep =
          (value / total) *
              math.pi *
              2;

      final double sweep =
      math.max(
        0,
        rawSweep - gap,
      );

      paint.color = color;

      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        paint,
      );

      startAngle += rawSweep;
    }

    drawSegment(food, pink);
    drawSegment(tickets, orange);
    drawSegment(transport, blue);
  }

  @override
  bool shouldRepaint(
      covariant _DonutPainter oldDelegate,
      ) {
    return food != oldDelegate.food ||
        tickets != oldDelegate.tickets ||
        transport != oldDelegate.transport ||
        pink != oldDelegate.pink ||
        orange != oldDelegate.orange ||
        blue != oldDelegate.blue;
  }
}
