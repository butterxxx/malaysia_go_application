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

class TransportFareService {
  final SupabaseClient _client;

  TransportFareService({
    SupabaseClient? client,
  }) : _client =
      client ??
          Supabase.instance.client;

  List<TransportFareStage>?
  _cachedStages;

  Future<void> load() async {
    if (_cachedStages != null) {
      return;
    }

    final dynamic ruleResponse =
    await _client
        .from(
      'transport_fare_rule',
    )
        .select(
      'fare_rule_id',
    )
        .eq(
      'provider_name',
      'Rapid Penang',
    )
        .eq(
      'transport_mode',
      'bus',
    )
        .eq(
      'fare_type',
      'distance_stage',
    )
        .eq(
      'is_active',
      true,
    )
        .limit(
      1,
    );

    if (ruleResponse is! List ||
        ruleResponse.isEmpty) {
      _cachedStages = [];
      return;
    }

    final String fareRuleId =
    ruleResponse.first[
    'fare_rule_id']
        .toString();

    final dynamic stageResponse =
    await _client
        .from(
      'transport_fare_stage',
    )
        .select(
      'min_distance_km,'
          'max_distance_km,'
          'adult_fare',
    )
        .eq(
      'fare_rule_id',
      fareRuleId,
    )
        .order(
      'min_distance_km',
    );

    if (stageResponse is! List) {
      _cachedStages = [];
      return;
    }

    _cachedStages =
        stageResponse
            .whereType<Map>()
            .map(
              (row) =>
              TransportFareStage(
                minKm:
                _toDouble(
                  row[
                  'min_distance_km'],
                ),
                maxKm:
                _toDouble(
                  row[
                  'max_distance_km'],
                ),
                adultFare:
                _toDouble(
                  row[
                  'adult_fare'],
                ),
              ),
        )
            .toList();
  }

  double? fareForDistance({
    required double distanceKm,
    required bool isFree,
  }) {
    if (isFree) {
      return 0;
    }

    if (distanceKm <= 0) {
      return 0;
    }

    final List<TransportFareStage>
    stages =
        _cachedStages ?? [];

    if (stages.isEmpty) {
      return null;
    }

    for (final stage in stages) {
      if (distanceKm >
          stage.minKm &&
          distanceKm <=
              stage.maxKm) {
        return stage.adultFare;
      }
    }

    if (distanceKm >
        stages.last.maxKm) {
      return stages.last.adultFare;
    }

    return null;
  }

  static double _toDouble(
      dynamic value,
      ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}