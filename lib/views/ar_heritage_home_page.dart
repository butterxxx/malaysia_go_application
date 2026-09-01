import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../controllers/ar_scanner_controller.dart';
import '../utils/ar_module_colors.dart';

class ARHeritageHomePage extends StatefulWidget {
  const ARHeritageHomePage({super.key});

  @override
  State<ARHeritageHomePage> createState() =>
      _ARHeritageHomePageState();
}

class _ARHeritageHomePageState
    extends State<ARHeritageHomePage> {
  late final ARScannerController _controller;

  @override
  void initState() {
    super.initState();

    _controller = ARScannerController();

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      _initializeCamera();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // =========================================================
  // CAMERA INITIALIZATION
  // =========================================================

  Future<void> _initializeCamera() async {
    final String? error =
    await _controller.initializeCamera();

    if (!mounted) return;

    if (error != null) {
      _showSnackBar(error);
    }
  }

  // =========================================================
  // FLASH
  // =========================================================

  Future<void> _toggleFlash() async {
    final String? error =
    await _controller.toggleFlash();

    if (!mounted) return;

    if (error != null) {
      _showSnackBar(error);
    }
  }

  // =========================================================
  // SWITCH CAMERA
  // =========================================================

  Future<void> _switchCamera() async {
    final String? error =
    await _controller.switchCamera();

    if (!mounted) return;

    if (error != null) {
      _showSnackBar(error);
    }
  }

  // =========================================================
  // CAPTURE
  // =========================================================

  Future<void> _captureLandmark() async {
    final CaptureLandmarkResult result =
    await _controller.captureLandmark();

    if (!mounted) return;

    if (!result.success) {
      if (result.errorMessage != null) {
        _showSnackBar(
          result.errorMessage!,
        );
      }

      return;
    }

    // =======================================================
    // Later MVC flow:
    //
    // Controller captures image
    //      ↓
    // Landmark Recognition Service
    //      ↓
    // Heritage Model
    //      ↓
    // Heritage Highlights View
    // =======================================================

    _showCapturedDialog();
  }

  // =========================================================
  // MAIN UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Scaffold(
          backgroundColor:
          ARModuleColors.pageBackground,
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics:
                    const BouncingScrollPhysics(),
                    padding:
                    const EdgeInsets.fromLTRB(
                      18,
                      10,
                      18,
                      14,
                    ),
                    child: Column(
                      children: [
                        _buildHeader(),

                        const SizedBox(
                          height: 10,
                        ),

                        _buildInstructionSection(),

                        _buildScannerArea(),

                        const SizedBox(
                          height: 14,
                        ),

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
      },
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        _circleButton(
          icon:
          Icons.arrow_back_ios_new_rounded,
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
                  color:
                  ARModuleColors.titleBlue,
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
                  color:
                  ARModuleColors.textGrey,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 12),

        _circleButton(
          icon:
          Icons.question_mark_rounded,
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
      color: ARModuleColors.white,
      elevation: 2,
      shadowColor:
      ARModuleColors.lightShadow,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder:
        const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            size: 18,
            color:
            ARModuleColors.titleBlue,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TIGER + SPEECH BUBBLE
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
                'assets/images/'
                    'tiger_hold_camera_say_hi.png',
                fit: BoxFit.contain,
              ),
            ),
          ),

          Positioned(
            left: 90,
            right: 10,
            top: 20,
            child: CustomPaint(
              painter:
              _SpeechBubblePainter(),
              child: const Padding(
                padding:
                EdgeInsets.fromLTRB(
                  50,
                  10,
                  18,
                  18,
                ),
                child: Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'Point your camera at a\n'
                            'heritage landmark!',
                        textAlign:
                        TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.22,
                          fontWeight:
                          FontWeight.w800,
                          color:
                          ARModuleColors
                              .titleBlue,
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
        child:
        const CircularProgressIndicator(
          color: ARModuleColors.white,
        ),
      );
    }

    final CameraController?
    cameraController =
        _controller.cameraController;

    final Future<void>?
    initializeFuture =
        _controller
            .initializeControllerFuture;

    if (cameraController == null ||
        initializeFuture == null) {
      return Container(
        color:
        ARModuleColors.cameraPlaceholder,
        alignment: Alignment.center,
        child:
        const CircularProgressIndicator(
          color:
          ARModuleColors.primaryBlue,
        ),
      );
    }

    return FutureBuilder<void>(
      future: initializeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.done &&
            cameraController
                .value.isInitialized &&
            cameraController
                .value.previewSize !=
                null) {
          return GestureDetector(
            onScaleStart: (_) {
              _controller.startZoom();
            },
            onScaleUpdate: (details) {
              _controller.updateZoom(
                scale: details.scale,
                pointerCount:
                details.pointerCount,
              );
            },
            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: cameraController
                      .value
                      .previewSize!
                      .height,
                  height: cameraController
                      .value
                      .previewSize!
                      .width,
                  child: CameraPreview(
                    cameraController,
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          color:
          ARModuleColors
              .cameraPlaceholder,
          alignment: Alignment.center,
          child:
          const CircularProgressIndicator(
            color:
            ARModuleColors.primaryBlue,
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
      borderRadius:
      BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: 0.72,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraPreview(),

            Container(
              color: ARModuleColors
                  .cameraLightOverlay,
            ),

            // =================================================
            // TIPS
            // =================================================

            Positioned(
              top: 13,
              left: 55,
              right: 55,
              child: Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: ARModuleColors.white
                      .withValues(
                    alpha: 0.84,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    25,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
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
                        'Tips: Make sure the '
                            'landmark is\n'
                            'clear and well-lit.',
                        textAlign:
                        TextAlign.center,
                        style: TextStyle(
                          color:
                          ARModuleColors
                              .titleBlue,
                          fontSize: 10.5,
                          fontWeight:
                          FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // =================================================
            // SCANNER CORNERS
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
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: ARModuleColors
                      .cameraDarkOverlay,
                  borderRadius:
                  BorderRadius.circular(
                    5,
                  ),
                ),
                child: const Text(
                  'Align landmark within '
                      'the frame',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color:
                    ARModuleColors
                        .cameraOverlayText,
                    fontSize: 10.5,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ),
            ),

            // =================================================
            // FLASH + FLIP
            // =================================================

            Positioned(
              right: 7,
              top: 142,
              child: Column(
                children: [
                  _cameraControlButton(
                    icon:
                    _controller
                        .flashEnabled
                        ? Icons
                        .flash_on_rounded
                        : Icons
                        .flash_off_rounded,
                    label: 'Flash',
                    onTap: _toggleFlash,
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  _cameraControlButton(
                    icon: Icons
                        .cameraswitch_rounded,
                    label: 'Flip',
                    onTap: _switchCamera,
                  ),
                ],
              ),
            ),

            // =================================================
            // LANDMARK INFO
            // =================================================

            Positioned(
              left: 16,
              right: 16,
              bottom: 13,
              child:
              _buildLandmarkInfoCard(),
            ),

            if (_controller.isCapturing)
              Container(
                color: ARModuleColors
                    .cameraDarkOverlay,
                child: const Center(
                  child: Column(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 38,
                        height: 38,
                        child:
                        CircularProgressIndicator(
                          color:
                          ARModuleColors
                              .white,
                          strokeWidth: 3,
                        ),
                      ),

                      SizedBox(
                        height: 13,
                      ),

                      Text(
                        'Capturing landmark...',
                        style: TextStyle(
                          color:
                          ARModuleColors
                              .white,
                          fontWeight:
                          FontWeight.w700,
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
  // SCAN CORNER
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
            color:
            ARModuleColors
                .scannerFrame,
            width: 4,
          )
              : BorderSide.none,

          bottom: !top
              ? const BorderSide(
            color:
            ARModuleColors
                .scannerFrame,
            width: 4,
          )
              : BorderSide.none,

          left: left
              ? const BorderSide(
            color:
            ARModuleColors
                .scannerFrame,
            width: 4,
          )
              : BorderSide.none,

          right: !left
              ? const BorderSide(
            color:
            ARModuleColors
                .scannerFrame,
            width: 4,
          )
              : BorderSide.none,
        ),

        borderRadius:
        BorderRadius.only(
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
  // CAMERA BUTTON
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
        padding:
        const EdgeInsets.symmetric(
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: ARModuleColors.white
              .withValues(
            alpha: 0.93,
          ),
          borderRadius:
          BorderRadius.circular(25),
          boxShadow: const [
            BoxShadow(
              color:
              ARModuleColors
                  .lightShadow,
              blurRadius: 5,
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color:
              ARModuleColors
                  .cameraControl,
              size: 20,
            ),

            const SizedBox(height: 3),

            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight:
                FontWeight.w600,
                color:
                ARModuleColors
                    .cameraControl,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LANDMARK INFO
  // =========================================================

  Widget _buildLandmarkInfoCard() {
    return Container(
      padding:
      const EdgeInsets.fromLTRB(
        11,
        9,
        11,
        8,
      ),
      decoration: BoxDecoration(
        color: ARModuleColors.white
            .withValues(
          alpha: 0.96,
        ),
        borderRadius:
        BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color:
            ARModuleColors
                .lightShadow,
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
                  color:
                  ARModuleColors
                      .lightBlueBackground,
                  borderRadius:
                  BorderRadius.circular(
                    11,
                  ),
                ),
                child: const Icon(
                  Icons
                      .account_balance_rounded,
                  color:
                  ARModuleColors
                      .iconBlue,
                  size: 28,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Heritage Landmarks',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w800,
                        color:
                        ARModuleColors
                            .titleBlue,
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'Look for historical '
                          'buildings,\n'
                          'monuments or cultural '
                          'sites.',
                      style: TextStyle(
                        color:
                        ARModuleColors
                            .descriptionGrey,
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
            mainAxisAlignment:
            MainAxisAlignment.center,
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

  Widget _indicatorDot(
      bool active,
      ) {
    return Container(
      width: active ? 7 : 6,
      height: active ? 7 : 6,
      margin:
      const EdgeInsets.symmetric(
        horizontal: 3,
      ),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active
            ? ARModuleColors
            .indicatorBlue
            : ARModuleColors
            .indicatorInactive,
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
        onPressed:
        (_controller.isCapturing ||
            _controller
                .isSwitchingCamera)
            ? null
            : _captureLandmark,

        style:
        ElevatedButton.styleFrom(
          elevation: 5,
          shadowColor:
          ARModuleColors.primaryBlue
              .withValues(
            alpha: 0.25,
          ),
          backgroundColor:
          ARModuleColors.primaryBlue,
          foregroundColor:
          ARModuleColors.white,
          disabledBackgroundColor:
          ARModuleColors
              .disabledButton,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              28,
            ),
          ),
        ),

        child:
        _controller.isCapturing
            ? const SizedBox(
          width: 22,
          height: 22,
          child:
          CircularProgressIndicator(
            color:
            ARModuleColors
                .white,
            strokeWidth: 2.5,
          ),
        )
            : const Row(
          mainAxisAlignment:
          MainAxisAlignment
              .center,
          children: [
            Icon(
              Icons
                  .center_focus_strong_rounded,
              size: 21,
            ),

            SizedBox(width: 9),

            Text(
              'Scan Landmark',
              style: TextStyle(
                fontSize: 15,
                fontWeight:
                FontWeight
                    .w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // BOTTOM NAV
  // =========================================================

  Widget _buildBottomNavigation() {
    return Container(
      height: 82,
      margin:
      const EdgeInsets.fromLTRB(
        15,
        0,
        15,
        9,
      ),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius:
        BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color:
            ARModuleColors
                .lightShadow,
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment
            .spaceAround,
        children: [
          _bottomNavItem(
            icon:
            Icons.home_outlined,
            label: 'Home',
          ),
          _bottomNavItem(
            icon:
            Icons.explore_outlined,
            label: 'Explore',
          ),
          _scanARBottomItem(),
          _bottomNavItem(
            icon:
            Icons.groups_outlined,
            label: 'Community',
          ),
          _bottomNavItem(
            icon: Icons
                .person_outline_rounded,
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
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 23,
              color:
              ARModuleColors
                  .navInactive,
            ),
            const SizedBox(
              height: 5,
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                color:
                ARModuleColors
                    .navInactive,
                fontWeight:
                FontWeight.w500,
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
        offset:
        const Offset(0, -9),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                ARModuleColors
                    .accentBlue,
                border: Border.all(
                  color:
                  ARModuleColors
                      .white,
                  width: 5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color:
                    ARModuleColors
                        .accentShadow,
                    blurRadius: 12,
                    offset:
                    Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons
                    .center_focus_strong_rounded,
                color:
                ARModuleColors
                    .white,
                size: 27,
              ),
            ),

            const SizedBox(height: 1),

            const Text(
              'Scan AR',
              style: TextStyle(
                fontSize: 10,
                fontWeight:
                FontWeight.w700,
                color:
                ARModuleColors
                    .accentBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CAPTURE DIALOG
  // =========================================================

  void _showCapturedDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor:
      Colors.transparent,
      builder: (context) {
        return Container(
          padding:
          const EdgeInsets.fromLTRB(
            22,
            14,
            22,
            28,
          ),
          decoration:
          const BoxDecoration(
            color:
            ARModuleColors.white,
            borderRadius:
            BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: Column(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color:
                  ARModuleColors
                      .sheetHandle,
                  borderRadius:
                  BorderRadius.circular(
                    20,
                  ),
                ),
              ),

              const SizedBox(
                height: 18,
              ),

              Container(
                width: 60,
                height: 60,
                decoration:
                const BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                  ARModuleColors
                      .paleBlueBackground,
                ),
                child: const Icon(
                  Icons
                      .photo_camera_rounded,
                  color:
                  ARModuleColors
                      .indicatorBlue,
                  size: 32,
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              const Text(
                'Landmark Captured',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight:
                  FontWeight.w800,
                  color:
                  ARModuleColors
                      .titleBlue,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'The landmark image has '
                    'been captured successfully.',
                textAlign:
                TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color:
                  ARModuleColors
                      .descriptionGrey,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Landmark recognition will '
                    'be connected later.',
                textAlign:
                TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color:
                  ARModuleColors
                      .mutedText,
                ),
              ),

              const SizedBox(
                height: 18,
              ),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(
                      context,
                    );
                  },
                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    ARModuleColors
                        .primaryBlue,
                    foregroundColor:
                    ARModuleColors
                        .white,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        25,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontWeight:
                      FontWeight.w700,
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
          backgroundColor:
          ARModuleColors.white,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
          title: const Text(
            'How to Scan',
            style: TextStyle(
              color:
              ARModuleColors
                  .titleBlue,
            ),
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
            style: TextStyle(
              color:
              ARModuleColors
                  .descriptionGrey,
            ),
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
                style: TextStyle(
                  color:
                  ARModuleColors
                      .primaryBlue,
                ),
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

    final messenger =
    ScaffoldMessenger.of(
      context,
    );

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        backgroundColor:
        ARModuleColors.primaryBlue,
        content: Text(
          message,
          style: const TextStyle(
            color:
            ARModuleColors.white,
          ),
        ),
      ),
    );
  }
}

// ===========================================================
// SPEECH BUBBLE UI HELPER
// ===========================================================

class _SpeechBubblePainter
    extends CustomPainter {
  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final shadowPaint = Paint()
      ..color =
          ARModuleColors.lightShadow
      ..maskFilter =
      const MaskFilter.blur(
        BlurStyle.normal,
        10,
      );

    final fillPaint = Paint()
      ..color =
          ARModuleColors.white
      ..style =
          PaintingStyle.fill;

    final path = Path();

    final bubbleRect =
    Rect.fromLTWH(
      14,
      0,
      size.width - 14,
      size.height - 8,
    );

    path.addRRect(
      RRect.fromRectAndRadius(
        bubbleRect,
        const Radius.circular(24),
      ),
    );

    path.moveTo(
      43,
      size.height - 19,
    );

    path.quadraticBezierTo(
      30,
      size.height + 1,
      3,
      size.height - 3,
    );

    path.quadraticBezierTo(
      24,
      size.height - 9,
      31,
      size.height - 29,
    );

    path.close();

    canvas.drawPath(
      path.shift(
        const Offset(0, 4),
      ),
      shadowPaint,
    );

    canvas.drawPath(
      path,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter
      oldDelegate,
      ) {
    return false;
  }
}