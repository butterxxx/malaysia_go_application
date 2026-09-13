class LandmarkPrediction {
  final String label;
  final double confidence;

  const LandmarkPrediction({
    required this.label,
    required this.confidence,
  });

  double get confidencePercentage => confidence * 100;

  @override
  String toString() {
    return 'LandmarkPrediction('
        'label: $label, '
        'confidence: ${confidencePercentage.toStringAsFixed(2)}%'
        ')';
  }
}