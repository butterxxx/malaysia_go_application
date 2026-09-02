class HeritageHighlightsModel {
  final String landmarkName;
  final String location;
  final String description;
  final String builtYear;
  final String? imageUrl;

  final bool isRecognized;
  final bool isCheckedIn;

  const HeritageHighlightsModel({
    this.landmarkName = '',
    this.location = '',
    this.description = '',
    this.builtYear = '',
    this.imageUrl,
    this.isRecognized = false,
    this.isCheckedIn = false,
  });

  HeritageHighlightsModel copyWith({
    String? landmarkName,
    String? location,
    String? description,
    String? builtYear,
    String? imageUrl,
    bool? isRecognized,
    bool? isCheckedIn,
  }) {
    return HeritageHighlightsModel(
      landmarkName:
      landmarkName ?? this.landmarkName,
      location:
      location ?? this.location,
      description:
      description ?? this.description,
      builtYear:
      builtYear ?? this.builtYear,
      imageUrl:
      imageUrl ?? this.imageUrl,
      isRecognized:
      isRecognized ?? this.isRecognized,
      isCheckedIn:
      isCheckedIn ?? this.isCheckedIn,
    );
  }
}