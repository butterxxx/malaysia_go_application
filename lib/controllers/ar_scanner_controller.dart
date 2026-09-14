import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../models/ar_scanner_model.dart';
import '../models/heritage_place.dart';
import '../models/landmark_prediction.dart';

import '../services/heritage_place_service.dart';
import '../services/landmark_recognition_service.dart';

class ARScannerController extends ChangeNotifier {
  // =========================================================
  // MODEL
  // =========================================================

  final ARScannerModel model = ARScannerModel();

  // =========================================================
  // SERVICES
  // =========================================================

  final LandmarkRecognitionService _recognitionService =
      LandmarkRecognitionService();

  final HeritagePlaceService _heritagePlaceService = HeritagePlaceService();

  // =========================================================
  // CAMERA
  // =========================================================

  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;

  // =========================================================
  // RECOGNITION STATE
  // =========================================================

  bool _isRecognizing = false;
  bool _isModelReady = false;

  // =========================================================
  // GETTERS
  // =========================================================

  CameraController? get cameraController => _cameraController;

  Future<void>? get initializeControllerFuture => _initializeControllerFuture;

  bool get isRearCameraSelected => model.isRearCameraSelected;

  bool get flashEnabled => model.flashEnabled;

  bool get isSwitchingCamera => model.isSwitchingCamera;

  bool get isCapturing => model.isCapturing;

  bool get isRecognizing => _isRecognizing;

  bool get isModelReady => _isModelReady;

  double get currentZoomLevel => model.currentZoomLevel;

  String? get capturedLandmarkImagePath => model.capturedLandmarkImagePath;

  // =========================================================
  // CAMERA INITIALIZATION
  // =========================================================

  Future<String?> initializeCamera() async {
    try {
      final List<CameraDescription> cameras = await availableCameras();

      if (cameras.isEmpty) {
        return 'No camera found on this device.';
      }

      final CameraDescription selectedCamera = model.isRearCameraSelected
          ? cameras.firstWhere(
              (camera) => camera.lensDirection == CameraLensDirection.back,
              orElse: () => cameras.first,
            )
          : cameras.firstWhere(
              (camera) => camera.lensDirection == CameraLensDirection.front,
              orElse: () => cameras.first,
            );

      final CameraController? oldController = _cameraController;

      if (oldController != null) {
        try {
          await oldController.dispose();
        } catch (_) {
          // Ignore dispose error.
        }
      }

      final CameraController controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      _cameraController = controller;

      _initializeControllerFuture = controller.initialize();

      await _initializeControllerFuture;

      if (_cameraController != controller) {
        await controller.dispose();
        return null;
      }

      model.minAvailableZoom = await controller.getMinZoomLevel();

      model.maxAvailableZoom = await controller.getMaxZoomLevel();

      model.currentZoomLevel = model.minAvailableZoom;

      model.baseZoomLevel = model.currentZoomLevel;

      await controller.setZoomLevel(model.currentZoomLevel);

      model.flashEnabled = false;

      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {
        // Some cameras may not support flash.
      }

      notifyListeners();

      return null;
    } on CameraException catch (e) {
      return _cameraErrorMessage(e);
    } catch (e) {
      return 'Camera initialization failed: $e';
    }
  }

  // =========================================================
  // RECOGNITION MODEL INITIALIZATION
  // =========================================================

  Future<String?> initializeRecognitionModel() async {
    try {
      await _recognitionService.initialize();

      _isModelReady = true;

      notifyListeners();

      return null;
    } catch (_) {
      _isModelReady = false;

      notifyListeners();

      return 'Unable to load landmark recognition model.';
    }
  }

  // =========================================================
  // FLASH
  // =========================================================

  Future<String?> toggleFlash() async {
    final CameraController? controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        model.isSwitchingCamera ||
        model.isCapturing ||
        _isRecognizing) {
      return null;
    }

    try {
      final bool newFlashState = !model.flashEnabled;

      await controller.setFlashMode(
        newFlashState ? FlashMode.torch : FlashMode.off,
      );

      model.flashEnabled = newFlashState;

      notifyListeners();

      return null;
    } on CameraException {
      return 'Flash is not available on this camera.';
    } catch (_) {
      return 'Unable to change flash mode.';
    }
  }

  // =========================================================
  // SWITCH CAMERA
  // =========================================================

  Future<String?> switchCamera() async {
    if (model.isSwitchingCamera || model.isCapturing || _isRecognizing) {
      return null;
    }

    model.isSwitchingCamera = true;
    notifyListeners();

    try {
      final CameraController? oldController = _cameraController;

      if (oldController != null && oldController.value.isInitialized) {
        try {
          await oldController.setFlashMode(FlashMode.off);
        } catch (_) {
          // Ignore unsupported flash.
        }
      }

      model.flashEnabled = false;

      model.isRearCameraSelected = !model.isRearCameraSelected;

      return await initializeCamera();
    } catch (e) {
      return 'Unable to switch camera: $e';
    } finally {
      model.isSwitchingCamera = false;
      notifyListeners();
    }
  }

  // =========================================================
  // ZOOM
  // =========================================================

  void startZoom() {
    model.baseZoomLevel = model.currentZoomLevel;
  }

  Future<void> updateZoom({
    required double scale,
    required int pointerCount,
  }) async {
    final CameraController? controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        model.isSwitchingCamera ||
        model.isCapturing ||
        _isRecognizing) {
      return;
    }

    if (pointerCount < 2) {
      return;
    }

    final double newZoom = (model.baseZoomLevel * scale).clamp(
      model.minAvailableZoom,
      model.maxAvailableZoom,
    );

    if ((newZoom - model.currentZoomLevel).abs() < 0.01) {
      return;
    }

    try {
      await controller.setZoomLevel(newZoom);

      model.currentZoomLevel = newZoom;

      notifyListeners();
    } catch (_) {
      // Ignore zoom errors.
    }
  }

  // =========================================================
  // CAPTURE LANDMARK
  // =========================================================

  Future<CaptureLandmarkResult> captureLandmark() async {
    final CameraController? controller = _cameraController;

    if (controller == null ||
        _initializeControllerFuture == null ||
        !controller.value.isInitialized) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage: 'Camera is not ready. Please try again.',
      );
    }

    if (model.isCapturing) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage: 'Camera is already capturing.',
      );
    }

    if (model.isSwitchingCamera) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage: 'Please wait until the camera is ready.',
      );
    }

    if (_isRecognizing) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage: 'Landmark recognition is still processing.',
      );
    }

    model.isCapturing = true;
    notifyListeners();

    try {
      await _initializeControllerFuture;

      final XFile image = await controller.takePicture();

      model.capturedLandmarkImagePath = image.path;

      notifyListeners();

      return CaptureLandmarkResult(success: true, imagePath: image.path);
    } on CameraException catch (e) {
      return CaptureLandmarkResult(
        success: false,
        errorMessage: _cameraErrorMessage(e),
      );
    } catch (e) {
      return CaptureLandmarkResult(
        success: false,
        errorMessage: 'Failed to capture landmark: $e',
      );
    } finally {
      model.isCapturing = false;
      notifyListeners();
    }
  }

  // =========================================================
  // RECOGNIZE CAPTURED LANDMARK
  // =========================================================

  Future<LandmarkScanResult> recognizeCapturedLandmark(String imagePath) async {
    if (!_isModelReady) {
      return const LandmarkScanResult(status: LandmarkScanStatus.modelNotReady);
    }

    if (_isRecognizing) {
      return const LandmarkScanResult(status: LandmarkScanStatus.processing);
    }

    _isRecognizing = true;
    notifyListeners();

    try {
      // -------------------------------------------------------
      // STEP 1:
      // Run TFLite recognition
      // -------------------------------------------------------

      final LandmarkPrediction prediction = await _recognitionService
          .recognizeLandmark(imagePath);

      // -------------------------------------------------------
      // STEP 2:
      // Reject "Other"
      // -------------------------------------------------------

      final String normalizedLabel = prediction.label.trim().toLowerCase();

      if (normalizedLabel == 'other') {
        return LandmarkScanResult(
          status: LandmarkScanStatus.invalidLandmark,
          prediction: prediction,
        );
      }

      // -------------------------------------------------------
      // STEP 3:
      // Confidence threshold
      // -------------------------------------------------------

      if (prediction.confidence < 0.70) {
        return LandmarkScanResult(
          status: LandmarkScanStatus.invalidLandmark,
          prediction: prediction,
        );
      }

      // -------------------------------------------------------
      // STEP 4:
      // Map model label to database recognition label
      // -------------------------------------------------------

      final String? recognitionLabel = _mapPredictionToRecognitionLabel(
        prediction.label,
      );

      if (recognitionLabel == null) {
        return LandmarkScanResult(
          status: LandmarkScanStatus.invalidLandmark,
          prediction: prediction,
        );
      }

      // -------------------------------------------------------
      // STEP 5:
      // Retrieve place from Supabase
      // -------------------------------------------------------

      final HeritagePlace? place = await _heritagePlaceService
          .getPlaceByRecognitionLabel(recognitionLabel);

      if (place == null) {
        return LandmarkScanResult(
          status: LandmarkScanStatus.databaseRecordNotFound,
          prediction: prediction,
          recognitionLabel: recognitionLabel,
        );
      }

      // -------------------------------------------------------
      // SUCCESS
      // -------------------------------------------------------

      return LandmarkScanResult(
        status: LandmarkScanStatus.recognized,
        prediction: prediction,
        recognitionLabel: recognitionLabel,
        place: place,
      );
    } catch (e) {
      return LandmarkScanResult(
        status: LandmarkScanStatus.error,
        errorMessage: e.toString(),
      );
    } finally {
      _isRecognizing = false;
      notifyListeners();
    }
  }

  // =========================================================
  // MAP TFLITE LABEL TO DATABASE LABEL
  // =========================================================

  String? _mapPredictionToRecognitionLabel(String predictionLabel) {
    final String normalized = predictionLabel.trim().toLowerCase();

    switch (normalized) {
      case 'komtar':
        return 'komtar';

      case 'petronas twin towers (klcc)':
      case 'petronas twin towers':
        return 'petronas_twin_towers';

      case 'sultan abdul samad building':
      case 'sultan abdul samad':
        return 'sultan_abdul_samad';

      case 'the stadthuys':
      case 'stadthuys':
        return 'stadthuys';

      case 'a famosa':
        return 'a_famosa';

      case 'penang city hall':
        return 'penang_city_hall';

      case 'other':
        return null;

      default:
        return null;
    }
  }

  // =========================================================
  // CAMERA ERROR MESSAGE
  // =========================================================

  String _cameraErrorMessage(CameraException exception) {
    switch (exception.code) {
      case 'CameraAccessDenied':
        return 'Camera permission was denied.';

      case 'CameraAccessDeniedWithoutPrompt':
        return 'Camera permission is disabled. '
            'Please enable it in device settings.';

      case 'CameraAccessRestricted':
        return 'Camera access is restricted on this device.';

      case 'AudioAccessDenied':
        return 'Audio permission was denied.';

      default:
        if (exception.description != null &&
            exception.description!.isNotEmpty) {
          return 'Camera error: '
              '${exception.description}';
        }

        return 'Camera error: ${exception.code}';
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    final CameraController? controller = _cameraController;

    _cameraController = null;
    _initializeControllerFuture = null;

    if (controller != null) {
      controller.dispose();
    }

    _recognitionService.dispose();

    super.dispose();
  }
}

// ===========================================================
// CAPTURE LANDMARK RESULT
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

// ===========================================================
// LANDMARK SCAN STATUS
// ===========================================================

enum LandmarkScanStatus {
  recognized,
  invalidLandmark,
  databaseRecordNotFound,
  modelNotReady,
  processing,
  error,
}

// ===========================================================
// LANDMARK SCAN RESULT
// ===========================================================

class LandmarkScanResult {
  final LandmarkScanStatus status;

  final LandmarkPrediction? prediction;

  final String? recognitionLabel;

  final HeritagePlace? place;

  final String? errorMessage;

  const LandmarkScanResult({
    required this.status,
    this.prediction,
    this.recognitionLabel,
    this.place,
    this.errorMessage,
  });
}