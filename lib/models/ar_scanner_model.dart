class ARScannerModel {
  bool isRearCameraSelected;
  bool flashEnabled;
  bool isSwitchingCamera;
  bool isCapturing;

  double minAvailableZoom;
  double maxAvailableZoom;
  double currentZoomLevel;
  double baseZoomLevel;

  String? capturedLandmarkImagePath;

  ARScannerModel({
    this.isRearCameraSelected = true,
    this.flashEnabled = false,
    this.isSwitchingCamera = false,
    this.isCapturing = false,
    this.minAvailableZoom = 1.0,
    this.maxAvailableZoom = 1.0,
    this.currentZoomLevel = 1.0,
    this.baseZoomLevel = 1.0,
    this.capturedLandmarkImagePath,
  });
}