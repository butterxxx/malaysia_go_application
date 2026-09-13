import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

class TransportFareStage {
  final double minKm;
  final double maxKm;
  final double adultFare;

  const TransportFareStage({
    required this.minKm,
    required this.maxKm,
    required this.adultFare,
  });
}

class LinkBikePassPlan {
  final int id;
  final String name;
  final int durationDays;
  final double price;

  const LinkBikePassPlan({
    required this.id,
    required this.name,
    required this.durationDays,
    required this.price,
  });
}

class LinkBikeUsageRule {
  final int id;
  final String name;
  final int freeMinutes;
  final int billingUnitMinutes;
  final double billingUnitPrice;
  final String billingMethod;

  const LinkBikeUsageRule({
    required this.id,
    required this.name,
    required this.freeMinutes,
    required this.billingUnitMinutes,
    required this.billingUnitPrice,
    required this.billingMethod,
  });
}

class LinkBikeFareEstimate {
  final bool includesAccessPass;

  final String? passName;
  final int? passDays;

  final double passCost;
  final double usageCost;
  final double totalCost;

  final int freeMinutes;
  final double cyclingMinutes;

  const LinkBikeFareEstimate({
    required this.includesAccessPass,
    required this.passName,
    required this.passDays,
    required this.passCost,
    required this.usageCost,
    required this.totalCost,
    required this.freeMinutes,
    required this.cyclingMinutes,
  });
}

class TransportFareService {
  final SupabaseClient _client;

  TransportFareService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  List<TransportFareStage>? _cachedStages;

  List<LinkBikePassPlan>? _cachedLinkBikePassPlans;

  LinkBikeUsageRule? _cachedLinkBikeUsageRule;

  bool _busFareLoaded = false;
  bool _linkBikeFareLoaded = false;

  Future<void> load() async {
    await _loadBusFare();
    await _loadLinkBikeFare();
  }

  Future<void> _loadBusFare() async {
    if (_busFareLoaded) {
      return;
    }

    try {
      final dynamic ruleResponse = await _client
          .from('transport_fare_rule')
          .select('fare_rule_id')
          .eq('provider_name', 'Rapid Penang')
          .eq('transport_mode', 'bus')
          .eq('fare_type', 'distance_stage')
          .eq('is_active', true)
          .limit(1);

      if (ruleResponse is! List || ruleResponse.isEmpty) {
        _cachedStages = [];
        _busFareLoaded = true;
        return;
      }

      final String fareRuleId = ruleResponse.first['fare_rule_id'].toString();

      final dynamic stageResponse = await _client
          .from('transport_fare_stage')
          .select(
            'min_distance_km,'
            'max_distance_km,'
            'adult_fare',
          )
          .eq('fare_rule_id', fareRuleId)
          .order('min_distance_km');

      if (stageResponse is! List) {
        _cachedStages = [];
        _busFareLoaded = true;
        return;
      }

      _cachedStages = stageResponse
          .whereType<Map>()
          .map(
            (row) => TransportFareStage(
              minKm: _toDouble(row['min_distance_km']),
              maxKm: _toDouble(row['max_distance_km']),
              adultFare: _toDouble(row['adult_fare']),
            ),
          )
          .toList();

      _busFareLoaded = true;
    } catch (_) {
      _cachedStages = [];
      _busFareLoaded = true;
    }
  }

  Future<void> _loadLinkBikeFare() async {
    if (_linkBikeFareLoaded) {
      return;
    }

    try {
      final List<dynamic> responses = await Future.wait<dynamic>([
        _client
            .from('linkbike_pass_plan')
            .select(
              'linkbike_pass_plan_id,'
              'pass_name,'
              'duration_days,'
              'pass_price',
            )
            .eq('is_active', true)
            .order('duration_days'),
        _client
            .from('linkbike_usage_rule')
            .select(
              'linkbike_usage_rule_id,'
              'rule_name,'
              'free_minutes,'
              'billing_unit_minutes,'
              'billing_unit_price,'
              'billing_method',
            )
            .eq('is_active', true)
            .limit(1),
      ]);

      final dynamic passResponse = responses[0];

      final dynamic usageResponse = responses[1];

      if (passResponse is List) {
        _cachedLinkBikePassPlans = passResponse
            .whereType<Map>()
            .map(
              (row) => LinkBikePassPlan(
                id: _toInt(row['linkbike_pass_plan_id']),
                name: row['pass_name']?.toString() ?? '',
                durationDays: _toInt(row['duration_days']),
                price: _toDouble(row['pass_price']),
              ),
            )
            .where((plan) => plan.durationDays > 0 && plan.price >= 0)
            .toList();
      } else {
        _cachedLinkBikePassPlans = [];
      }

      if (usageResponse is List &&
          usageResponse.isNotEmpty &&
          usageResponse.first is Map) {
        final Map<dynamic, dynamic> row = usageResponse.first as Map;

        _cachedLinkBikeUsageRule = LinkBikeUsageRule(
          id: _toInt(row['linkbike_usage_rule_id']),
          name: row['rule_name']?.toString() ?? '',
          freeMinutes: _toInt(row['free_minutes']),
          billingUnitMinutes: _toInt(row['billing_unit_minutes']),
          billingUnitPrice: _toDouble(row['billing_unit_price']),
          billingMethod:
              row['billing_method']?.toString().trim().toLowerCase() ??
              'started_unit',
        );
      } else {
        _cachedLinkBikeUsageRule = null;
      }

      _linkBikeFareLoaded = true;
    } catch (_) {
      _cachedLinkBikePassPlans = [];
      _cachedLinkBikeUsageRule = null;
      _linkBikeFareLoaded = true;
    }
  }

  double? fareForDistance({required double distanceKm, required bool isFree}) {
    if (isFree) {
      return 0;
    }

    if (distanceKm <= 0) {
      return 0;
    }

    final List<TransportFareStage> stages =
        _cachedStages ?? const <TransportFareStage>[];

    if (stages.isEmpty) {
      return null;
    }

    for (final TransportFareStage stage in stages) {
      if (distanceKm > stage.minKm && distanceKm <= stage.maxKm) {
        return stage.adultFare;
      }
    }

    if (distanceKm > stages.last.maxKm) {
      return stages.last.adultFare;
    }

    return null;
  }

  List<LinkBikePassPlan> get linkBikePassPlans {
    return List.unmodifiable(
      _cachedLinkBikePassPlans ?? const <LinkBikePassPlan>[],
    );
  }

  LinkBikeUsageRule? get linkBikeUsageRule {
    return _cachedLinkBikeUsageRule;
  }

  LinkBikePassPlan? getLinkBikePassPlan({required int durationDays}) {
    final List<LinkBikePassPlan> plans =
        _cachedLinkBikePassPlans ?? const <LinkBikePassPlan>[];

    for (final LinkBikePassPlan plan in plans) {
      if (plan.durationDays == durationDays) {
        return plan;
      }
    }

    return null;
  }

  double? calculateLinkBikeUsageFare({required double cyclingMinutes}) {
    final LinkBikeUsageRule? rule = _cachedLinkBikeUsageRule;

    if (rule == null) {
      return null;
    }

    if (cyclingMinutes <= rule.freeMinutes) {
      return 0;
    }

    if (rule.billingUnitMinutes <= 0) {
      return null;
    }

    final double chargeableMinutes = cyclingMinutes - rule.freeMinutes;

    int units;

    if (rule.billingMethod == 'completed_unit') {
      units = (chargeableMinutes / rule.billingUnitMinutes).floor();
    } else {
      units = math.max(1, (chargeableMinutes / rule.billingUnitMinutes).ceil());
    }

    return units * rule.billingUnitPrice;
  }

  LinkBikeFareEstimate? calculateLinkBikeFare({
    required double cyclingMinutes,
    bool includeAccessPass = true,
    int passDays = 1,
  }) {
    final LinkBikeUsageRule? rule = _cachedLinkBikeUsageRule;

    if (rule == null) {
      return null;
    }

    final double? usageCost = calculateLinkBikeUsageFare(
      cyclingMinutes: cyclingMinutes,
    );

    if (usageCost == null) {
      return null;
    }

    if (!includeAccessPass) {
      return LinkBikeFareEstimate(
        includesAccessPass: false,
        passName: null,
        passDays: null,
        passCost: 0,
        usageCost: usageCost,
        totalCost: usageCost,
        freeMinutes: rule.freeMinutes,
        cyclingMinutes: cyclingMinutes,
      );
    }

    final LinkBikePassPlan? pass = getLinkBikePassPlan(durationDays: passDays);

    if (pass == null) {
      return null;
    }

    return LinkBikeFareEstimate(
      includesAccessPass: true,
      passName: pass.name,
      passDays: pass.durationDays,
      passCost: pass.price,
      usageCost: usageCost,
      totalCost: pass.price + usageCost,
      freeMinutes: rule.freeMinutes,
      cyclingMinutes: cyclingMinutes,
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
