import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../models/ar_scanner_model.dart';

class ARScannerController extends ChangeNotifier {
  final ARScannerModel model = ARScannerModel();

  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;

  CameraController? get cameraController => _cameraController;

  Future<void>? get initializeControllerFuture =>
      _initializeControllerFuture;

  bool get isRearCameraSelected =>
      model.isRearCameraSelected;

  bool get flashEnabled =>
      model.flashEnabled;

  bool get isSwitchingCamera =>
      model.isSwitchingCamera;

  bool get isCapturing =>
      model.isCapturing;

  double get currentZoomLevel =>
      model.currentZoomLevel;

  String? get capturedLandmarkImagePath =>
      model.capturedLandmarkImagePath;

  // =========================================================
  // CAMERA INITIALIZATION
  // =========================================================

  Future<String?> initializeCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        return 'No camera found on this device.';
      }

      final CameraDescription selectedCamera =
      model.isRearCameraSelected
          ? cameras.firstWhere(
            (camera) =>
        camera.lensDirection ==
            CameraLensDirection.back,
        orElse: () => cameras.first,
      )
          : cameras.firstWhere(
            (camera) =>
        camera.lensDirection ==
            CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      _cameraController = controller;
      _initializeControllerFuture =
          controller.initialize();

      await _initializeControllerFuture;

      model.minAvailableZoom =
      await controller.getMinZoomLevel();

      model.maxAvailableZoom =
      await controller.getMaxZoomLevel();

      model.currentZoomLevel =
          model.minAvailableZoom;

      model.baseZoomLevel =
          model.currentZoomLevel;

      await controller.setZoomLevel(
        model.currentZoomLevel,
      );

      notifyListeners();

      return null;
    } catch (e) {
      return 'Camera initialization failed: $e';
    }
  }

  // =========================================================
  // FLASH
  // =========================================================

  Future<String?> toggleFlash() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        model.isSwitchingCamera) {
      return null;
    }

    try {
      final bool newFlashState =
      !model.flashEnabled;

      await controller.setFlashMode(
        newFlashState
            ? FlashMode.torch
            : FlashMode.off,
      );

      model.flashEnabled =
          newFlashState;

      notifyListeners();

      return null;
    } catch (e) {
      return 'Flash is not available on this camera.';
    }
  }

  // =========================================================
  // SWITCH CAMERA
  // =========================================================

  Future<String?> switchCamera() async {
    if (model.isSwitchingCamera ||
        model.isCapturing) {
      return null;
    }

    model.isSwitchingCamera = true;
    notifyListeners();

    try {
      model.flashEnabled = false;

      model.isRearCameraSelected =
      !model.isRearCameraSelected;

      await _cameraController?.dispose();

      _cameraController = null;
      _initializeControllerFuture = null;

      notifyListeners();

      final String? error =
      await initializeCamera();

      return error;
    } catch (e) {
      return 'Unable to switch camera.';
    } finally {
      model.isSwitchingCamera = false;
      notifyListeners();
    }
  }

  // =========================================================
  // ZOOM
  // =========================================================

  void startZoom() {
    model.baseZoomLevel =
        model.currentZoomLevel;
  }

  Future<void> updateZoom({
    required double scale,
    required int pointerCount,
  }) async {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    if (pointerCount < 2) {
      return;
    }

    final double newZoom =
    (model.baseZoomLevel * scale).clamp(
      model.minAvailableZoom,
      model.maxAvailableZoom,
    );

    if ((newZoom -
        model.currentZoomLevel)
        .abs() <
        0.01) {
      return;
    }

    model.currentZoomLevel =
        newZoom;

    await controller.setZoomLevel(
      model.currentZoomLevel,
    );

    notifyListeners();
  }

  // =========================================================
  // CAPTURE LANDMARK
  // =========================================================

  Future<CaptureLandmarkResult>
  captureLandmark() async {
    final controller =
        _cameraController;

    if (controller == null ||
        _initializeControllerFuture == null ||
        !controller.value.isInitialized ||
        model.isCapturing ||
        model.isSwitchingCamera) {
      return const CaptureLandmarkResult(
        success: false,
      );
    }

    model.isCapturing = true;
    notifyListeners();

    try {
      await _initializeControllerFuture;

      final XFile image =
      await controller.takePicture();

      model.capturedLandmarkImagePath =
          image.path;

      notifyListeners();

      return CaptureLandmarkResult(
        success: true,
        imagePath: image.path,
      );
    } catch (e) {
      return CaptureLandmarkResult(
        success: false,
        errorMessage:
        'Failed to capture landmark: $e',
      );
    } finally {
      model.isCapturing = false;
      notifyListeners();
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }
}

// ===========================================================
// CAPTURE RESULT
// ===========================================================

class CaptureLandmarkResult {
  final bool success;
  final String? imagePath;
  final String? errorMessage;

  const CaptureLandmarkResult({
    required this.success,
    this.imagePath,
    this.errorMessage,
  });
}