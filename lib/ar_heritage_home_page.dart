import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class ARHeritageHomePage extends StatefulWidget {
  const ARHeritageHomePage({super.key});

  @override
  State<ARHeritageHomePage> createState() => _ARHeritageHomePageState();
}

class _ARHeritageHomePageState extends State<ARHeritageHomePage> {
  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;

  bool _isRearCameraSelected = true;
  bool _flashEnabled = false;
  bool _isSwitchingCamera = false;
  bool _isCapturing = false;

  double _minAvailableZoom = 1.0;
  double _maxAvailableZoom = 1.0;
  double _currentZoomLevel = 1.0;
  double _baseZoomLevel = 1.0;

  XFile? _capturedLandmarkImage;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  // =========================================================
  // CAMERA INITIALIZATION
  // =========================================================

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        _showSnackBar('No camera found on this device.');
        return;
      }

      final CameraDescription selectedCamera = _isRearCameraSelected
          ? cameras.firstWhere(
            (camera) =>
        camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      )
          : cameras.firstWhere(
            (camera) =>
        camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      _cameraController = controller;
      _initializeControllerFuture = controller.initialize();

      await _initializeControllerFuture;

      _minAvailableZoom = await controller.getMinZoomLevel();
      _maxAvailableZoom = await controller.getMaxZoomLevel();

      _currentZoomLevel = _minAvailableZoom;
      _baseZoomLevel = _currentZoomLevel;

      await controller.setZoomLevel(_currentZoomLevel);

      if (!mounted) return;

      setState(() {});
    } catch (e) {
      _showSnackBar(
        'Camera initialization failed: $e',
      );
    }
  }

  // =========================================================
  // FLASH
  // =========================================================

  Future<void> _toggleFlash() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        _isSwitchingCamera) {
      return;
    }

    try {
      final newFlashState = !_flashEnabled;

      await controller.setFlashMode(
        newFlashState ? FlashMode.torch : FlashMode.off,
      );

      if (!mounted) return;

      setState(() {
        _flashEnabled = newFlashState;
      });
    } catch (e) {
      _showSnackBar(
        'Flash is not available on this camera.',
      );
    }
  }

  // =========================================================
  // SWITCH CAMERA
  // =========================================================

  Future<void> _switchCamera() async {
    if (_isSwitchingCamera || _isCapturing) {
      return;
    }

    try {
      setState(() {
        _isSwitchingCamera = true;
      });

      _flashEnabled = false;
      _isRearCameraSelected = !_isRearCameraSelected;

      await _cameraController?.dispose();

      _cameraController = null;
      _initializeControllerFuture = null;

      if (!mounted) return;

      setState(() {});

      await _initCamera();
    } catch (e) {
      _showSnackBar(
        'Unable to switch camera.',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isSwitchingCamera = false;
      });
    }
  }

  // =========================================================
  // ZOOM
  // =========================================================

  void _handleScaleStart(
      ScaleStartDetails details,
      ) {
    _baseZoomLevel = _currentZoomLevel;
  }

  Future<void> _handleScaleUpdate(
      ScaleUpdateDetails details,
      ) async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    if (details.pointerCount < 2) {
      return;
    }

    final double newZoom =
    (_baseZoomLevel * details.scale).clamp(
      _minAvailableZoom,
      _maxAvailableZoom,
    );

    if ((newZoom - _currentZoomLevel).abs() < 0.01) {
      return;
    }

    _currentZoomLevel = newZoom;

    await controller.setZoomLevel(
      _currentZoomLevel,
    );

    if (!mounted) return;

    setState(() {});
  }

  // =========================================================
  // CAPTURE LANDMARK
  // =========================================================

  Future<void> _captureLandmark() async {
    final controller = _cameraController;

    if (controller == null ||
        _initializeControllerFuture == null ||
        !controller.value.isInitialized ||
        _isCapturing ||
        _isSwitchingCamera) {
      return;
    }

    try {
      setState(() {
        _isCapturing = true;
      });

      await _initializeControllerFuture;

      final XFile image = await controller.takePicture();

      if (!mounted) return;

      setState(() {
        _capturedLandmarkImage = image;
      });

      // =====================================================
      // Later:
      //
      // 1. Send image.path to landmark recognition model
      // 2. Get predicted landmark
      // 3. Fetch landmark data from Supabase
      // 4. Navigate to Heritage Knowledge Highlights page
      //
      // Example:
      //
      // final prediction =
      //     await landmarkRecognitionService.predict(image.path);
      //
      // =====================================================

      _showCapturedDialog();
    } catch (e) {
      _showSnackBar(
        'Failed to capture landmark: $e',
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isCapturing = false;
      });
    }
  }

  // =========================================================
  // CAMERA PREVIEW
  // =========================================================

  Widget _buildCameraPreview() {
    if (_isSwitchingCamera) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: Colors.white,
        ),
      );
    }

    if (_cameraController == null ||
        _initializeControllerFuture == null) {
      return Container(
        color: const Color(0xFFE4EDF7),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: Color(0xFF0A4E92),
        ),
      );
    }

    return FutureBuilder<void>(
      future: _initializeControllerFuture,
      builder: (context, snapshot) {
        final controller = _cameraController;

        if (snapshot.connectionState == ConnectionState.done &&
            controller != null &&
            controller.value.isInitialized &&
            controller.value.previewSize != null) {
          return GestureDetector(
            onScaleStart: _handleScaleStart,
            onScaleUpdate: _handleScaleUpdate,
            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.previewSize!.height,
                  height: controller.value.previewSize!.width,
                  child: CameraPreview(
                    controller,
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          color: const Color(0xFFE4EDF7),
          alignment: Alignment.center,
          child: const CircularProgressIndicator(
            color: Color(0xFF0A4E92),
          ),
        );
      },
    );
  }

  // =========================================================
  // MAIN UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFD),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  18,
                  10,
                  18,
                  14,
                ),
                child: Column(
                  children: [
                    _buildHeader(),

                    const SizedBox(height: 14),

                    _buildInstructionSection(),

                    const SizedBox(height: 10),

                    _buildScannerArea(),

                    const SizedBox(height: 14),

                    _buildScanButton(),
                  ],
                ),
              ),
            ),

            _buildBottomNavigation(),
          ],
        ),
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
                  color: Color(0xFF0A4688),
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Scan a heritage landmark to\nexplore its amazing stories!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: Color(0xFF5F6B7A),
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

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            size: 18,
            color: const Color(0xFF0A4688),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TIGER AREA + SPEECH BUBBLE
  // =========================================================

  Widget _buildInstructionSection() {
    return SizedBox(
      height: 94,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // =================================================
          // TIGER MASCOT
          // =================================================

          Positioned(
            left: 0,
            bottom: -2,
            child: SizedBox(
              width: 110,
              height: 100,
              child: Image.asset(
                'assets/images/tiger1.png',
                fit: BoxFit.contain,
              ),
            ),
          ),

          // =================================================
          // INSTRUCTION SPEECH BUBBLE
          // =================================================
          // Smaller speech bubble to match the mockup

          Positioned(
            left: 100,
            right: 12,
            top: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x15000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'Point your camera at a\nheritage landmark!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0A4688),
                      ),
                    ),
                  ),

                  SizedBox(width: 5),

                  Text(
                    '✨',
                    style: TextStyle(
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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
            // =================================================
            // REAL CAMERA PREVIEW
            // =================================================

            _buildCameraPreview(),

            // Slight dark overlay
            Container(
              color: Colors.black.withOpacity(
                0.03,
              ),
            ),

            // =================================================
            // TIPS
            // =================================================

            Positioned(
              top: 13,
              left: 55,
              right: 55,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(
                    0.84,
                  ),
                  borderRadius: BorderRadius.circular(25),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '💡',
                      style: TextStyle(
                        fontSize: 16,
                      ),
                    ),

                    SizedBox(width: 6),

                    Flexible(
                      child: Text(
                        'Tips: Make sure the landmark is\nclear and well-lit.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(
                            0xFF0A4688,
                          ),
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

            // =================================================
            // SCANNING CORNERS
            // =================================================

            Positioned(
              top: 72,
              left: 23,
              child: _scanCorner(
                top: true,
                left: true,
              ),
            ),

            Positioned(
              top: 72,
              right: 23,
              child: _scanCorner(
                top: true,
                left: false,
              ),
            ),

            Positioned(
              bottom: 128,
              left: 23,
              child: _scanCorner(
                top: false,
                left: true,
              ),
            ),

            Positioned(
              bottom: 128,
              right: 23,
              child: _scanCorner(
                top: false,
                left: false,
              ),
            ),

            // =================================================
            // ALIGN TEXT
            // =================================================

            Positioned(
              top: 175,
              left: 54,
              right: 54,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(
                    0.34,
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  'Align landmark within the frame',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

            // =================================================
            // FLASH / FLIP
            // =================================================

            Positioned(
              right: 7,
              top: 142,
              child: Column(
                children: [
                  _cameraControlButton(
                    icon: _flashEnabled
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

            // =================================================
            // HERITAGE LANDMARK INFO CARD
            // =================================================

            Positioned(
              left: 16,
              right: 16,
              bottom: 13,
              child: _buildLandmarkInfoCard(),
            ),

            // =================================================
            // CAPTURE OVERLAY
            // =================================================

            if (_isCapturing)
              Container(
                color: Colors.black.withOpacity(
                  0.34,
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 38,
                        height: 38,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      ),

                      SizedBox(height: 13),

                      Text(
                        'Capturing landmark...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SCAN CORNERS
  // =========================================================

  Widget _scanCorner({
    required bool top,
    required bool left,
  }) {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(
            color: Colors.white,
            width: 4,
          )
              : BorderSide.none,

          bottom: !top
              ? const BorderSide(
            color: Colors.white,
            width: 4,
          )
              : BorderSide.none,

          left: left
              ? const BorderSide(
            color: Colors.white,
            width: 4,
          )
              : BorderSide.none,

          right: !left
              ? const BorderSide(
            color: Colors.white,
            width: 4,
          )
              : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: top && left
              ? const Radius.circular(11)
              : Radius.zero,

          topRight: top && !left
              ? const Radius.circular(11)
              : Radius.zero,

          bottomLeft: !top && left
              ? const Radius.circular(11)
              : Radius.zero,

          bottomRight: !top && !left
              ? const Radius.circular(11)
              : Radius.zero,
        ),
      ),
    );
  }

  // =========================================================
  // CAMERA CONTROL BUTTON
  // =========================================================

  Widget _cameraControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 47,
        padding: const EdgeInsets.symmetric(
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(
            0.93,
          ),
          borderRadius: BorderRadius.circular(25),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18000000),
              blurRadius: 5,
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: const Color(
                0xFF123E6F,
              ),
              size: 20,
            ),

            const SizedBox(height: 3),

            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Color(
                  0xFF123E6F,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LANDMARK INFO CARD
  // =========================================================

  Widget _buildLandmarkInfoCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        11,
        9,
        11,
        8,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(
          0.96,
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFFDFF4FF,
                  ),
                  borderRadius: BorderRadius.circular(
                    11,
                  ),
                ),
                child: const Icon(
                  Icons.account_balance_rounded,
                  color: Color(
                    0xFF2D75CC,
                  ),
                  size: 28,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Heritage Landmarks',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(
                          0xFF0A4688,
                        ),
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'Look for historical buildings,\nmonuments or cultural sites.',
                      style: TextStyle(
                        color: Color(
                          0xFF687487,
                        ),
                        height: 1.25,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _indicatorDot(true),
              _indicatorDot(false),
              _indicatorDot(false),
            ],
          ),
        ],
      ),
    );
  }

  Widget _indicatorDot(bool active) {
    return Container(
      width: active ? 7 : 6,
      height: active ? 7 : 6,
      margin: const EdgeInsets.symmetric(
        horizontal: 3,
      ),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active
            ? const Color(
          0xFF2F80FF,
        )
            : const Color(
          0xFFD8DFE8,
        ),
      ),
    );
  }

  // =========================================================
  // SCAN BUTTON
  // =========================================================

  Widget _buildScanButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: (_isCapturing || _isSwitchingCamera)
            ? null
            : _captureLandmark,

        style: ElevatedButton.styleFrom(
          elevation: 5,
          shadowColor: const Color(
            0xFF0A4E92,
          ).withOpacity(0.25),

          backgroundColor: const Color(0xFF0A4E92),

          foregroundColor: Colors.white,

          disabledBackgroundColor: const Color(
            0xFF8FA8C1,
          ),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),

        child: _isCapturing
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2.5,
          ),
        )
            : const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.center_focus_strong_rounded,
              size: 21,
            ),

            SizedBox(width: 9),

            Text(
              'Scan Landmark',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // BOTTOM NAVIGATION
  // =========================================================

  Widget _buildBottomNavigation() {
    return Container(
      height: 82,
      margin: const EdgeInsets.fromLTRB(
        15,
        0,
        15,
        9,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _bottomNavItem(
            icon: Icons.home_outlined,
            label: 'Home',
          ),

          _bottomNavItem(
            icon: Icons.explore_outlined,
            label: 'Explore',
          ),

          _scanARBottomItem(),

          _bottomNavItem(
            icon: Icons.groups_outlined,
            label: 'Community',
          ),

          _bottomNavItem(
            icon: Icons.person_outline_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _bottomNavItem({
    required IconData icon,
    required String label,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () {},
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 23,
              color: const Color(
                0xFF60758E,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                color: Color(
                  0xFF60758E,
                ),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanARBottomItem() {
    return Expanded(
      child: Transform.translate(
        offset: const Offset(0, -9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(
                  0xFF3182F6,
                ),
                border: Border.all(
                  color: Colors.white,
                  width: 5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(
                      0x333182F6,
                    ),
                    blurRadius: 12,
                    offset: Offset(
                      0,
                      4,
                    ),
                  ),
                ],
              ),
              child: const Icon(
                Icons.center_focus_strong_rounded,
                color: Colors.white,
                size: 27,
              ),
            ),

            const SizedBox(height: 1),

            const Text(
              'Scan AR',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(
                  0xFF3182F6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // TEMPORARY CAPTURE RESULT
  // =========================================================

  void _showCapturedDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(
            22,
            14,
            22,
            28,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFFD9DEE6,
                  ),
                  borderRadius: BorderRadius.circular(
                    20,
                  ),
                ),
              ),

              const SizedBox(height: 18),

              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(
                    0xFFE8F2FF,
                  ),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  color: Color(
                    0xFF2F80FF,
                  ),
                  size: 32,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Landmark Captured',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(
                    0xFF0A4688,
                  ),
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'The landmark image has been captured successfully.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Color(
                    0xFF687487,
                  ),
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Landmark recognition will be connected later.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color(
                    0xFF98A2B3,
                  ),
                ),
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(
                      context,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(
                      0xFF0A4E92,
                    ),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        25,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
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
  // HELP
  // =========================================================

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              20,
            ),
          ),
          title: const Text(
            'How to Scan',
          ),
          content: const Text(
            'Point your camera at a heritage building, '
                'monument, or cultural site. Make sure the '
                'landmark is clearly visible and well-lit.\n\n'
                'You can pinch the camera preview to zoom, '
                'use Flash when the environment is dark, '
                'and Flip to change between front and rear cameras.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                );
              },
              child: const Text(
                'Got it',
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

  void _showSnackBar(
      String message,
      ) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }
}