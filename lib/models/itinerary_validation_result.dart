enum ValidationSeverity {
  info,
  warning,
  error,
}

class ItineraryIssue {
  final ValidationSeverity severity;
  final String code;
  final String title;
  final String message;

  const ItineraryIssue({
    required this.severity,
    required this.code,
    required this.title,
    required this.message,
  });
}

class ItineraryValidationResult {
  final bool canProceed;
  final List<ItineraryIssue> issues;

  final int addedTravelMinutes;
  final double addedDistanceKm;
  final int projectedEndMinutes;
  final double projectedLoadRatio;

  final int? suggestedDayIndex;
  final String? suggestedDayTitle;

  const ItineraryValidationResult({
    required this.canProceed,
    required this.issues,
    required this.addedTravelMinutes,
    required this.addedDistanceKm,
    required this.projectedEndMinutes,
    required this.projectedLoadRatio,
    this.suggestedDayIndex,
    this.suggestedDayTitle,
  });

  bool get hasErrors =>
      issues.any(
            (issue) =>
        issue.severity ==
            ValidationSeverity.error,
      );

  bool get hasWarnings =>
      issues.any(
            (issue) =>
        issue.severity ==
            ValidationSeverity.warning,
      );
}

class DayCapacityResult {
  final int usedMinutes;
  final int availableMinutes;
  final double loadRatio;
  final String label;

  const DayCapacityResult({
    required this.usedMinutes,
    required this.availableMinutes,
    required this.loadRatio,
    required this.label,
  });
}

class EditImpactPreview {
  final int beforeTravelMinutes;
  final int afterTravelMinutes;
  final double beforeDistanceKm;
  final double afterDistanceKm;
  final int beforeEndMinutes;
  final int afterEndMinutes;

  const EditImpactPreview({
    required this.beforeTravelMinutes,
    required this.afterTravelMinutes,
    required this.beforeDistanceKm,
    required this.afterDistanceKm,
    required this.beforeEndMinutes,
    required this.afterEndMinutes,
  });

  int get travelMinuteDelta =>
      afterTravelMinutes -
          beforeTravelMinutes;

  double get distanceDeltaKm =>
      afterDistanceKm -
          beforeDistanceKm;
}
