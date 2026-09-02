import 'package:flutter/foundation.dart';

import '../models/heritage_highlights_model.dart';

class HeritageHighlightsController
    extends ChangeNotifier {
  HeritageHighlightsModel _model =
  const HeritageHighlightsModel();

  HeritageHighlightsModel get model =>
      _model;

  String get landmarkName =>
      _model.landmarkName;

  String get location =>
      _model.location;

  String get description =>
      _model.description;

  String get builtYear =>
      _model.builtYear;

  String? get imageUrl =>
      _model.imageUrl;

  bool get isRecognized =>
      _model.isRecognized;

  bool get isCheckedIn =>
      _model.isCheckedIn;

  bool get hasLandmarkName =>
      landmarkName.trim().isNotEmpty;

  bool get hasLocation =>
      location.trim().isNotEmpty;

  bool get hasDescription =>
      description.trim().isNotEmpty;

  bool get hasBuiltYear =>
      builtYear.trim().isNotEmpty;

  bool get hasImage =>
      imageUrl != null &&
          imageUrl!.trim().isNotEmpty;

  void setRecognizedLandmark({
    required String landmarkName,
    required String location,
    required String description,
    required String builtYear,
    String? imageUrl,
  }) {
    _model =
        HeritageHighlightsModel(
          landmarkName: landmarkName,
          location: location,
          description: description,
          builtYear: builtYear,
          imageUrl: imageUrl,
          isRecognized: true,
          isCheckedIn:
          _model.isCheckedIn,
        );

    notifyListeners();
  }

  void checkIn() {
    if (_model.isCheckedIn) {
      return;
    }

    _model = _model.copyWith(
      isCheckedIn: true,
    );

    notifyListeners();
  }

  void resetCheckIn() {
    _model = _model.copyWith(
      isCheckedIn: false,
    );

    notifyListeners();
  }

  void clearLandmark() {
    _model =
    const HeritageHighlightsModel();

    notifyListeners();
  }
}