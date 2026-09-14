import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../models/ar_scanner_model.dart';

class ARScannerController extends ChangeNotifier {
  // =========================================================
  // MODEL
  // =========================================================

  final ARScannerModel model = ARScannerModel();

  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;

  // =========================================================
  // GETTERS
  // =========================================================

  CameraController? get cameraController => _cameraController;

  Future<void>? get initializeControllerFuture =>
      _initializeControllerFuture;

  bool get isRearCameraSelected => model.isRearCameraSelected;

  bool get flashEnabled => model.flashEnabled;

  bool get isSwitchingCamera => model.isSwitchingCamera;

  bool get isCapturing => model.isCapturing;

  double get currentZoomLevel => model.currentZoomLevel;

  String? get capturedLandmarkImagePath =>
      model.capturedLandmarkImagePath;

  // =========================================================
  // CAMERA INITIALIZATION
  // =========================================================

  Future<String?> initializeCamera() async {
    try {
      final List<CameraDescription> cameras =
      await availableCameras();

      if (cameras.isEmpty) {
        return 'No camera found on this device.';
      }

      // -------------------------------------------------------
      // SELECT REAR / FRONT CAMERA
      // -------------------------------------------------------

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

      // -------------------------------------------------------
      // DISPOSE PREVIOUS CAMERA IF NEEDED
      // -------------------------------------------------------

      final CameraController? oldController =
          _cameraController;

      if (oldController != null) {
        try {
          await oldController.dispose();
        } catch (_) {
          // Ignore dispose error.
        }
      }

      // -------------------------------------------------------
      // CREATE NEW CAMERA CONTROLLER
      // -------------------------------------------------------

      final CameraController controller =
      CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      _cameraController = controller;

      _initializeControllerFuture =
          controller.initialize();

      await _initializeControllerFuture;

      // Camera might have changed while initialization
      // was taking place.
      if (_cameraController != controller) {
        await controller.dispose();
        return null;
      }

      // -------------------------------------------------------
      // GET ZOOM LIMITS
      // -------------------------------------------------------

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

      // -------------------------------------------------------
      // RESET FLASH
      // -------------------------------------------------------

      model.flashEnabled = false;

      try {
        await controller.setFlashMode(
          FlashMode.off,
        );
      } catch (_) {
        // Some front cameras may not support flash.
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
  // FLASH
  // =========================================================

  Future<String?> toggleFlash() async {
    final CameraController? controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        model.isSwitchingCamera ||
        model.isCapturing) {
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
    if (model.isSwitchingCamera ||
        model.isCapturing) {
      return null;
    }

    model.isSwitchingCamera = true;
    notifyListeners();

    try {
      // -------------------------------------------------------
      // TURN OFF FLASH BEFORE SWITCHING
      // -------------------------------------------------------

      final CameraController? oldController =
          _cameraController;

      if (oldController != null &&
          oldController.value.isInitialized) {
        try {
          await oldController.setFlashMode(
            FlashMode.off,
          );
        } catch (_) {
          // Ignore unsupported flash.
        }
      }

      model.flashEnabled = false;

      // -------------------------------------------------------
      // CHANGE CAMERA DIRECTION
      // -------------------------------------------------------

      model.isRearCameraSelected =
      !model.isRearCameraSelected;

      // initializeCamera() handles disposal of the
      // previous CameraController.
      final String? error =
      await initializeCamera();

      return error;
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
    model.baseZoomLevel =
        model.currentZoomLevel;
  }

  Future<void> updateZoom({
    required double scale,
    required int pointerCount,
  }) async {
    final CameraController? controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        model.isSwitchingCamera ||
        model.isCapturing) {
      return;
    }

    // Only pinch with two or more fingers.
    if (pointerCount < 2) {
      return;
    }

    final double newZoom =
    (model.baseZoomLevel * scale).clamp(
      model.minAvailableZoom,
      model.maxAvailableZoom,
    );

    // Avoid unnecessary camera updates.
    if ((newZoom - model.currentZoomLevel)
        .abs() <
        0.01) {
      return;
    }

    try {
      await controller.setZoomLevel(
        newZoom,
      );

      model.currentZoomLevel =
          newZoom;

      notifyListeners();
    } catch (_) {
      // Ignore zoom errors so the camera preview
      // continues working.
    }
  }

  // =========================================================
  // CAPTURE LANDMARK
  // =========================================================

  Future<CaptureLandmarkResult>
  captureLandmark() async {
    final CameraController? controller =
        _cameraController;

    // ---------------------------------------------------------
    // CAMERA NOT READY
    // ---------------------------------------------------------

    if (controller == null ||
        _initializeControllerFuture == null ||
        !controller.value.isInitialized) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage:
        'Camera is not ready. Please try again.',
      );
    }

    // ---------------------------------------------------------
    // CAMERA CURRENTLY BUSY
    // ---------------------------------------------------------

    if (model.isCapturing) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage:
        'Camera is already capturing.',
      );
    }

    if (model.isSwitchingCamera) {
      return const CaptureLandmarkResult(
        success: false,
        errorMessage:
        'Please wait until the camera is ready.',
      );
    }

    // ---------------------------------------------------------
    // START CAPTURE
    // ---------------------------------------------------------

    model.isCapturing = true;
    notifyListeners();

    try {
      await _initializeControllerFuture;

      // -------------------------------------------------------
      // TAKE PHOTO
      // -------------------------------------------------------

      final XFile image =
      await controller.takePicture();

      // -------------------------------------------------------
      // SAVE IMAGE PATH TO MVC MODEL
      // -------------------------------------------------------

      model.capturedLandmarkImagePath =
          image.path;

      debugPrint(
        '=========================================',
      );

      debugPrint(
        'LANDMARK IMAGE CAPTURED',
      );

      debugPrint(
        'Image path: ${image.path}',
      );

      debugPrint(
        '=========================================',
      );

      notifyListeners();

      // -------------------------------------------------------
      // RETURN IMAGE PATH
      //
      // This imagePath will later be passed to:
      //
      // LandmarkRecognitionService
      //     .recognizeLandmark(imagePath)
      // -------------------------------------------------------

      return CaptureLandmarkResult(
        success: true,
        imagePath: image.path,
      );
    } on CameraException catch (e) {
      return CaptureLandmarkResult(
        success: false,
        errorMessage:
        _cameraErrorMessage(e),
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
  // CAMERA ERROR MESSAGE
  // =========================================================

  String _cameraErrorMessage(
      CameraException exception,
      ) {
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
    final CameraController? controller =
        _cameraController;

    _cameraController = null;
    _initializeControllerFuture = null;

    if (controller != null) {
      controller.dispose();
    }

    super.dispose();
  }
}

// ===========================================================
// CAPTURE LANDMARK RESULT
// ===========================================================

class CaptureLandmarkResult {
  final bool success;

  /// Temporary image path generated by the camera.
  ///
  /// When [success] is true, this path can be passed directly
  /// to LandmarkRecognitionService:
  ///
  /// recognizeLandmark(result.imagePath!)
  final String? imagePath;

  final String? errorMessage;

  const CaptureLandmarkResult({
    required this.success,
    this.imagePath,
    this.errorMessage,
  });
}