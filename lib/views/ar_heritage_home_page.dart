import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../controllers/ar_scanner_controller.dart';

import '../models/heritage_place.dart';

import '../utils/ar_module_colors.dart';

import '../widgets/bottom_navbar.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/reminder_success_dialog.dart';
import '../widgets/reminder_error_dialog.dart';

import 'heritage_highlights_page.dart';

class ARHeritageHomePage extends StatefulWidget {
  const ARHeritageHomePage({super.key});

  @override
  State<ARHeritageHomePage> createState() => _ARHeritageHomePageState();
}

class _ARHeritageHomePageState extends State<ARHeritageHomePage> {
  late final ARScannerController _controller;

  late final PageController _landmarkCardController;

  int _currentLandmarkCardIndex = 0;

  bool _isCameraFullscreen = false;

  static const List<_LandmarkGuideItem> _landmarkGuideItems = [
    _LandmarkGuideItem(
      imagePath: 'assets/images/xt/heritage1.png',
      title: 'Heritage Landmarks',
      description:
          'Look for historical buildings,\n'
          'monuments or cultural sites.',
    ),
    _LandmarkGuideItem(
      imagePath: 'assets/images/xt/heritage2.png',
      title: 'Cultural Sites',
      description:
          'Discover museums, temples,\n'
          'mosques and cultural places.',
    ),
    _LandmarkGuideItem(
      imagePath: 'assets/images/xt/heritage3.png',
      title: 'Historic Buildings',
      description:
          'Scan important architecture\n'
          'and historical structures.',
    ),
  ];

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _controller = ARScannerController();

    _landmarkCardController = PageController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializePage();
    });
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _landmarkCardController.dispose();

    _controller.dispose();

    super.dispose();
  }

  // =========================================================
  // INITIALIZATION
  // =========================================================

  Future<void> _initializePage() async {
    await Future.wait([_initializeCamera(), _initializeRecognitionModel()]);
  }

  Future<void> _initializeCamera() async {
    final String? error = await _controller.initializeCamera();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showSnackBar(error);
    }
  }

  Future<void> _initializeRecognitionModel() async {
    final String? error = await _controller.initializeRecognitionModel();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showSnackBar(error);
    }
  }

  // =========================================================
  // CAMERA CONTROLS
  // =========================================================

  Future<void> _toggleFlash() async {
    final String? error = await _controller.toggleFlash();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showSnackBar(error);
    }
  }

  Future<void> _switchCamera() async {
    if (_controller.isRecognizing) {
      return;
    }

    final String? error = await _controller.switchCamera();

    if (!mounted) {
      return;
    }

    if (error != null) {
      _showSnackBar(error);
    }
  }

  // =========================================================
  // CAPTURE + RECOGNITION
  // =========================================================

  Future<void> _captureLandmark() async {
    if (_controller.isRecognizing ||
        _controller.isCapturing ||
        _controller.isSwitchingCamera) {
      return;
    }

    if (!_controller.isModelReady) {
      _showSnackBar('Landmark recognition model is still loading.');

      return;
    }

    // ---------------------------------------------------------
    // CAPTURE IMAGE
    // ---------------------------------------------------------

    final CaptureLandmarkResult captureResult = await _controller
        .captureLandmark();

    if (!mounted) {
      return;
    }

    if (!captureResult.success || captureResult.imagePath == null) {
      _showSnackBar(
        captureResult.errorMessage ?? 'Unable to capture landmark.',
      );

      return;
    }

    // ---------------------------------------------------------
    // RUN LANDMARK RECOGNITION
    // ---------------------------------------------------------

    final LandmarkScanResult scanResult = await _controller
        .recognizeCapturedLandmark(captureResult.imagePath!);

    if (!mounted) {
      return;
    }

    // ---------------------------------------------------------
    // HANDLE RECOGNITION RESULT
    // ---------------------------------------------------------

    switch (scanResult.status) {
      // =======================================================
      // SUCCESS
      // =======================================================

      case LandmarkScanStatus.recognized:
        final HeritagePlace? place = scanResult.place;

        if (place == null) {
          _showRecognitionErrorDialog();
          return;
        }

        await _showRecognitionSuccessDialog(place);

        break;

      // =======================================================
      // INVALID HERITAGE LANDMARK
      // =======================================================

      case LandmarkScanStatus.invalidLandmark:
        _showInvalidHeritageDialog();
        break;

      // =======================================================
      // RECOGNIZED BUT DATABASE DATA MISSING
      // =======================================================

      case LandmarkScanStatus.databaseRecordNotFound:
        _showDatabaseRecordNotFoundDialog();
        break;

      // =======================================================
      // MODEL NOT READY
      // =======================================================

      case LandmarkScanStatus.modelNotReady:
        _showSnackBar('Landmark recognition model is still loading.');
        break;

      // =======================================================
      // PROCESSING
      // =======================================================

      case LandmarkScanStatus.processing:
        return;

      // =======================================================
      // GENERAL ERROR
      // =======================================================

      case LandmarkScanStatus.error:
        _showRecognitionErrorDialog();
        break;
    }
  }

  // =========================================================
  // SUCCESS POPUP
  // =========================================================

  Future<void> _showRecognitionSuccessDialog(HeritagePlace place) async {
    if (!mounted) {
      return;
    }

    await showReminderSuccessDialog(
      context: context,

      title: 'Landmark Recognized!',

      message: 'Great job! This heritage landmark was successfully recognized.',

      primaryLabel: 'Landmark',
      primaryValue: place.name,

      buttonText: 'Explore Heritage',
    );

    // ---------------------------------------------------------
    // Dialog is already closed here after user presses
    // "Explore Heritage".
    // ---------------------------------------------------------

    if (!mounted) {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) {
          return HeritageHighlightsPage(place: place);
        },
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Scaffold(
          backgroundColor: ARModuleColors.pageBackground,
          body: _isCameraFullscreen
              ? _buildFullscreenCamera()
              : _buildNormalPage(),
        );
      },
    );
  }

  // =========================================================
  // NORMAL PAGE
  // =========================================================

  Widget _buildNormalPage() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Column(
                children: [
                  _buildHeader(),

                  const SizedBox(height: 10),

                  _buildInstructionSection(),

                  _buildScannerArea(),

                  const SizedBox(height: 14),

                  _buildScanButton(),
                ],
              ),
            ),
          ),

          const MalaysiaGoBottomNavBar(currentIndex: 2),
        ],
      ),
    );
  }

  // =========================================================
  // FULLSCREEN CAMERA
  // =========================================================

  Widget _buildFullscreenCamera() {
    return SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildCameraPreview(),

          IgnorePointer(
            child: Container(color: ARModuleColors.cameraLightOverlay),
          ),

          Positioned(
            top: 26,
            left: 24,
            child: IgnorePointer(child: _scanCorner(top: true, left: true)),
          ),

          Positioned(
            top: 26,
            right: 24,
            child: IgnorePointer(child: _scanCorner(top: true, left: false)),
          ),

          Positioned(
            bottom: 105,
            left: 24,
            child: IgnorePointer(child: _scanCorner(top: false, left: true)),
          ),

          Positioned(
            bottom: 105,
            right: 24,
            child: IgnorePointer(child: _scanCorner(top: false, left: false)),
          ),

          Positioned(
            top: 18,
            right: 18,
            child: _fullscreenControlButton(
              icon: Icons.fullscreen_exit_rounded,
              onTap: () {
                setState(() {
                  _isCameraFullscreen = false;
                });
              },
            ),
          ),

          Positioned(
            right: 18,
            top: 90,
            child: Column(
              children: [
                _cameraControlButton(
                  icon: _controller.flashEnabled
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  label: 'Flash',
                  onTap: _toggleFlash,
                ),

                const SizedBox(height: 12),

                _cameraControlButton(
                  icon: Icons.cameraswitch_rounded,
                  label: 'Flip',
                  onTap: _switchCamera,
                ),
              ],
            ),
          ),

          Positioned(
            left: 62,
            right: 62,
            top: MediaQuery.of(context).size.height * 0.43,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: ARModuleColors.cameraDarkOverlay,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Align landmark within the frame',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ARModuleColors.cameraOverlayText,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            left: 18,
            right: 18,
            bottom: 20,
            child: _buildScanButton(),
          ),

          if (_controller.isCapturing || _controller.isRecognizing)
            Positioned.fill(child: _buildProcessingOverlay()),
        ],
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _circleButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: () {
            Navigator.of(context).maybePop();
          },
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            children: [
              Text(
                'AR Heritage Time Portal',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: ARModuleColors.titleBlue,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Scan a heritage landmark to\n'
                'explore its amazing stories!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: ARModuleColors.textGrey,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 12),

        _circleButton(
          icon: Icons.question_mark_rounded,
          onTap: _showHelpDialog,
        ),
      ],
    );
  }

  Widget _circleButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: ARModuleColors.white,
      elevation: 2,
      shadowColor: ARModuleColors.lightShadow,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 18, color: ARModuleColors.titleBlue),
        ),
      ),
    );
  }

  // =========================================================
  // INSTRUCTION SECTION
  // =========================================================

  Widget _buildInstructionSection() {
    return SizedBox(
      height: 100,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 2,
            bottom: -10,
            child: SizedBox(
              width: 112,
              height: 102,
              child: Image.asset(
                'assets/images/xt/'
                'tiger_hold_camera_say_hi.png',
                fit: BoxFit.contain,
              ),
            ),
          ),

          Positioned(
            left: 90,
            right: 10,
            top: 20,
            child: SpeechBubble(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(50, 10, 18, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Point your camera at a\n'
                        'heritage landmark!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                          color: ARModuleColors.titleBlue,
                        ),
                      ),
                    ),

                    SizedBox(width: 5),

                    Text('✨', style: TextStyle(fontSize: 15)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CAMERA PREVIEW
  // =========================================================

  Widget _buildCameraPreview() {
    if (_controller.isSwitchingCamera) {
      return Container(
        color: ARModuleColors.black,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: ARModuleColors.white),
      );
    }

    final CameraController? cameraController = _controller.cameraController;

    final Future<void>? initializeFuture =
        _controller.initializeControllerFuture;

    if (cameraController == null || initializeFuture == null) {
      return Container(
        color: ARModuleColors.cameraPlaceholder,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: ARModuleColors.primaryBlue,
        ),
      );
    }

    return FutureBuilder<void>(
      future: initializeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            cameraController.value.isInitialized &&
            cameraController.value.previewSize != null) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,

            onScaleStart: (_) {
              _controller.startZoom();
            },

            onScaleUpdate: (details) {
              _controller.updateZoom(
                scale: details.scale,
                pointerCount: details.pointerCount,
              );
            },

            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: cameraController.value.previewSize!.height,
                  height: cameraController.value.previewSize!.width,
                  child: CameraPreview(cameraController),
                ),
              ),
            ),
          );
        }

        return Container(
          color: ARModuleColors.cameraPlaceholder,
          alignment: Alignment.center,
          child: const CircularProgressIndicator(
            color: ARModuleColors.primaryBlue,
          ),
        );
      },
    );
  }

  // =========================================================
  // SCANNER AREA
  // =========================================================

  Widget _buildScannerArea() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: 0.72,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraPreview(),

            IgnorePointer(
              child: Container(color: ARModuleColors.cameraLightOverlay),
            ),

            Positioned(
              top: 13,
              left: 55,
              right: 55,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: ARModuleColors.white.withValues(alpha: 0.84),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('💡', style: TextStyle(fontSize: 16)),

                      SizedBox(width: 6),

                      Flexible(
                        child: Text(
                          'Tips: Make sure the landmark is\n'
                          'clear and well-lit.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ARModuleColors.titleBlue,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Positioned(
              top: 72,
              left: 23,
              child: IgnorePointer(child: _scanCorner(top: true, left: true)),
            ),

            Positioned(
              top: 72,
              right: 23,
              child: IgnorePointer(child: _scanCorner(top: true, left: false)),
            ),

            Positioned(
              bottom: 128,
              left: 23,
              child: IgnorePointer(child: _scanCorner(top: false, left: true)),
            ),

            Positioned(
              bottom: 128,
              right: 23,
              child: IgnorePointer(child: _scanCorner(top: false, left: false)),
            ),

            Positioned(
              top: 175,
              left: 54,
              right: 54,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ARModuleColors.cameraDarkOverlay,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'Align landmark within the frame',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ARModuleColors.cameraOverlayText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              right: 7,
              top: 78,
              child: _fullscreenControlButton(
                icon: Icons.fullscreen_rounded,
                onTap: () {
                  setState(() {
                    _isCameraFullscreen = true;
                  });
                },
              ),
            ),

            Positioned(
              right: 7,
              top: 142,
              child: Column(
                children: [
                  _cameraControlButton(
                    icon: _controller.flashEnabled
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    label: 'Flash',
                    onTap: _toggleFlash,
                  ),

                  const SizedBox(height: 10),

                  _cameraControlButton(
                    icon: Icons.cameraswitch_rounded,
                    label: 'Flip',
                    onTap: _switchCamera,
                  ),
                ],
              ),
            ),

            Positioned(
              left: 16,
              right: 16,
              bottom: 13,
              child: _buildLandmarkInfoCard(),
            ),

            if (_controller.isCapturing || _controller.isRecognizing)
              _buildProcessingOverlay(),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // PROCESSING OVERLAY
  // =========================================================

  Widget _buildProcessingOverlay() {
    return Container(
      color: ARModuleColors.cameraDarkOverlay,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 42,
              height: 42,
              child: CircularProgressIndicator(
                color: ARModuleColors.white,
                strokeWidth: 3,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              _controller.isRecognizing
                  ? 'Recognizing landmark...'
                  : 'Capturing landmark...',
              style: const TextStyle(
                color: ARModuleColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),

            if (_controller.isRecognizing) ...[
              const SizedBox(height: 5),

              const Text(
                'Analyzing the captured image',
                style: TextStyle(
                  color: ARModuleColors.cameraOverlayText,
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CAMERA UI CONTROLS
  // =========================================================

  Widget _fullscreenControlButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: ARModuleColors.white.withValues(alpha: 0.93),
      elevation: 3,
      shadowColor: ARModuleColors.lightShadow,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(icon, color: ARModuleColors.cameraControl, size: 25),
        ),
      ),
    );
  }

  Widget _scanCorner({required bool top, required bool left}) {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(color: ARModuleColors.scannerFrame, width: 4)
              : BorderSide.none,
          bottom: !top
              ? const BorderSide(color: ARModuleColors.scannerFrame, width: 4)
              : BorderSide.none,
          left: left
              ? const BorderSide(color: ARModuleColors.scannerFrame, width: 4)
              : BorderSide.none,
          right: !left
              ? const BorderSide(color: ARModuleColors.scannerFrame, width: 4)
              : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: top && left ? const Radius.circular(11) : Radius.zero,
          topRight: top && !left ? const Radius.circular(11) : Radius.zero,
          bottomLeft: !top && left ? const Radius.circular(11) : Radius.zero,
          bottomRight: !top && !left ? const Radius.circular(11) : Radius.zero,
        ),
      ),
    );
  }

  Widget _cameraControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: _controller.isRecognizing ? null : onTap,
      child: Container(
        width: 47,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: ARModuleColors.white.withValues(alpha: 0.93),
          borderRadius: BorderRadius.circular(25),
          boxShadow: const [
            BoxShadow(color: ARModuleColors.lightShadow, blurRadius: 5),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: ARModuleColors.cameraControl, size: 20),

            const SizedBox(height: 3),

            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: ARModuleColors.cameraControl,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LANDMARK GUIDE CARD
  // =========================================================

  Widget _buildLandmarkInfoCard() {
    return Container(
      height: 96,
      decoration: BoxDecoration(
        color: ARModuleColors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color: ARModuleColors.lightShadow,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _landmarkCardController,
              itemCount: _landmarkGuideItems.length,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentLandmarkCardIndex = index;
                });
              },
              itemBuilder: (context, index) {
                final item = _landmarkGuideItems[index];

                return Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 78,
                        height: 60,
                        child: Image.asset(
                          item.imagePath,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              decoration: BoxDecoration(
                                color: ARModuleColors.lightBlueBackground,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.image_outlined,
                                color: ARModuleColors.iconBlue,
                                size: 27,
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: ARModuleColors.titleBlue,
                              ),
                            ),

                            const SizedBox(height: 3),

                            Text(
                              item.description,
                              style: const TextStyle(
                                color: ARModuleColors.descriptionGrey,
                                height: 1.25,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_landmarkGuideItems.length, (index) {
                return _indicatorDot(index == _currentLandmarkCardIndex);
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _indicatorDot(bool active) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      width: active ? 8 : 6,
      height: active ? 8 : 6,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active
            ? ARModuleColors.indicatorBlue
            : ARModuleColors.indicatorInactive,
      ),
    );
  }

  // =========================================================
  // SCAN BUTTON
  // =========================================================

  Widget _buildScanButton() {
    final bool isBusy =
        _controller.isCapturing ||
        _controller.isSwitchingCamera ||
        _controller.isRecognizing;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isBusy ? null : _captureLandmark,
        style: ElevatedButton.styleFrom(
          elevation: 5,
          shadowColor: ARModuleColors.primaryBlue.withValues(alpha: 0.25),
          backgroundColor: ARModuleColors.primaryBlue,
          foregroundColor: ARModuleColors.white,
          disabledBackgroundColor: ARModuleColors.disabledButton,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: isBusy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: ARModuleColors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.center_focus_strong_rounded, size: 21),

                  SizedBox(width: 9),

                  Text(
                    'Scan Landmark',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
      ),
    );
  }

  // =========================================================
  // INVALID HERITAGE DIALOG
  // =========================================================

  Future<void> _showInvalidHeritageDialog() async {
    if (!mounted) {
      return;
    }

    await showReminderErrorDialog(
      context: context,
      title: 'Invalid Heritage Scan',
      message:
          'This image does not match any supported heritage landmark. '
          'Please scan a valid landmark and try again.',
      buttonText: 'Scan Again',
    );
  }

  // =========================================================
  // DATABASE RECORD NOT FOUND
  // =========================================================

  void _showDatabaseRecordNotFoundDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          decoration: const BoxDecoration(
            color: ARModuleColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 50,
                color: ARModuleColors.primaryBlue,
              ),

              const SizedBox(height: 12),

              const Text(
                'Heritage Data Unavailable',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: ARModuleColors.titleBlue,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'The landmark was recognised, '
                'but its heritage information '
                'is not available in the database yet.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: ARModuleColors.descriptionGrey,
                ),
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(bottomSheetContext);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ARModuleColors.primaryBlue,
                    foregroundColor: ARModuleColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Scan Again',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // RECOGNITION ERROR
  // =========================================================

  void _showRecognitionErrorDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          decoration: const BoxDecoration(
            color: ARModuleColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: ARModuleColors.primaryBlue,
              ),

              const SizedBox(height: 12),

              const Text(
                'Recognition Failed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: ARModuleColors.titleBlue,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Something went wrong while '
                'processing this landmark. '
                'Please try scanning again.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: ARModuleColors.descriptionGrey,
                ),
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(bottomSheetContext);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ARModuleColors.primaryBlue,
                    foregroundColor: ARModuleColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Try Again',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // HELP DIALOG
  // =========================================================

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: ARModuleColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'How to Scan',
            style: TextStyle(color: ARModuleColors.titleBlue),
          ),
          content: const Text(
            'Point your camera at a heritage '
            'building, monument, or cultural '
            'site. Make sure the landmark is '
            'clearly visible and well-lit.\n\n'
            'You can pinch the camera preview '
            'to zoom, use Flash when the '
            'environment is dark, and Flip '
            'to change between front and rear '
            'cameras.',
            style: TextStyle(color: ARModuleColors.descriptionGrey),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Got it',
                style: TextStyle(color: ARModuleColors.primaryBlue),
              ),
            ),
          ],
        );
      },
    );
  }

  // =========================================================
  // SNACKBAR
  // =========================================================

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        backgroundColor: ARModuleColors.primaryBlue,
        content: Text(
          message,
          style: const TextStyle(color: ARModuleColors.white),
        ),
      ),
    );
  }
}

// ===========================================================
// LANDMARK GUIDE MODEL
// ===========================================================

class _LandmarkGuideItem {
  final String imagePath;

  final String title;

  final String description;

  const _LandmarkGuideItem({
    required this.imagePath,
    required this.title,
    required this.description,
  });
}