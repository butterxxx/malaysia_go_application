import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/friends_controller.dart';
import '../models/friends_model.dart';
import 'tourist_profile_page.dart';

class FriendQrPage extends StatefulWidget {
  const FriendQrPage({
    super.key,
  });

  @override
  State<FriendQrPage> createState() =>
      _FriendQrPageState();
}

class _FriendQrPageState
    extends State<FriendQrPage> {
  final FriendsController controller =
  FriendsController();

  final MobileScannerController scannerController =
  MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: [
      BarcodeFormat.qrCode,
    ],
    facing: CameraFacing.back,
  );

  final ImagePicker imagePicker =
  ImagePicker();

  final GlobalKey qrBoundaryKey =
  GlobalKey();

  bool savingQr = false;
  bool sharingQr = false;
  bool analyzingGallery = false;

  static const Color navy =
  Color(0xFF102257);

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color grey =
  Color(0xFF75809D);

  int selectedTab = 0;

  bool processingScan = false;
  bool scanSuccess = false;

  late Future<FriendUser> myProfileFuture;

  String get currentUserId {
    final userId =
        controller.currentUserId;

    if (userId == null) {
      throw Exception(
        'User not logged in.',
      );
    }

    return userId;
  }

  String get myQrData =>
      'malaysiago://friend/$currentUserId';

  @override
  void initState() {
    super.initState();

    final userId =
        controller.currentUserId;

    if (userId != null) {
      myProfileFuture =
          controller.getTouristById(
            userId,
          );
    } else {
      myProfileFuture =
      Future<FriendUser>.error(
        Exception(
          'User not logged in.',
        ),
      );
    }
  }

  @override
  void dispose() {
    scannerController.dispose();
    super.dispose();
  }

  // =========================================================
  // TAB
  // =========================================================

  Future<void> _changeTab(
      int index,
      ) async {
    if (selectedTab == index) {
      return;
    }

    if (index == 1) {
      await scannerController.stop();

      if (!mounted) {
        return;
      }

      setState(() {
        selectedTab = 1;
        processingScan = false;
      });

      return;
    }

    setState(() {
      selectedTab = 0;
      processingScan = false;
    });

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) async {
        if (!mounted ||
            selectedTab != 0) {
          return;
        }

        try {
          await scannerController.start();
        } catch (_) {
          // MobileScanner will display camera errors if needed.
        }
      },
    );
  }

  // =========================================================
  // SCAN
  // =========================================================

  Future<void> _handleScan(
      BarcodeCapture capture,
      ) async {
    if (processingScan ||
        selectedTab != 0 ||
        capture.barcodes.isEmpty) {
      return;
    }

    final rawValue =
        capture.barcodes.first.rawValue;

    if (rawValue == null ||
        rawValue.trim().isEmpty) {
      return;
    }

    setState(() {
      processingScan = true;
      scanSuccess = false;
    });

    await scannerController.stop();

    final scannedUserId =
    _extractFriendUserId(
      rawValue.trim(),
    );

    // =========================================================
    // INVALID QR
    // =========================================================

    if (scannedUserId == null) {
      await _showInvalidQr(
        'This is not a valid Malaysia Go friend QR code.',
      );
      return;
    }

    // =========================================================
    // OWN QR
    // =========================================================

    if (scannedUserId ==
        controller.currentUserId) {
      await _showInvalidQr(
        'This is your own QR code.',
      );
      return;
    }

    try {
      // =======================================================
      // CHECK PROFILE EXISTS
      // =======================================================

      await controller.getTouristById(
        scannedUserId,
      );

      if (!mounted) {
        return;
      }

      // =======================================================
      // SHOW QR DETECTED FIRST
      // =======================================================

      setState(() {
        scanSuccess = true;
      });

      await Future.delayed(
        const Duration(
          milliseconds: 850,
        ),
      );

      if (!mounted) {
        return;
      }

      // =======================================================
      // OPEN PROFILE
      // =======================================================

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              TouristProfilePage(
                userId: scannedUserId,
              ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      await _showInvalidQr(
        'This tourist account could not be found.',
        restartScanner: false,
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      processingScan = false;
      scanSuccess = false;
    });

    if (selectedTab == 0) {
      try {
        await scannerController.start();
      } catch (_) {}
    }
  }

  String? _extractFriendUserId(
      String value,
      ) {
    final uri =
    Uri.tryParse(
      value,
    );

    if (uri == null) {
      return null;
    }

    if (uri.scheme !=
        'malaysiago' ||
        uri.host !=
            'friend' ||
        uri.pathSegments.length !=
            1) {
      return null;
    }

    final id =
    uri.pathSegments.first.trim();

    if (!_isUuid(id)) {
      return null;
    }

    return id;
  }

  bool _isUuid(
      String value,
      ) {
    final uuidRegex =
    RegExp(
      r'^[0-9a-fA-F]{8}-'
      r'[0-9a-fA-F]{4}-'
      r'[1-5][0-9a-fA-F]{3}-'
      r'[89abAB][0-9a-fA-F]{3}-'
      r'[0-9a-fA-F]{12}$',
    );

    return uuidRegex.hasMatch(
      value,
    );
  }

  Future<void> _showInvalidQr(
      String message, {
        bool restartScanner = true,
      }) async {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    )
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
          Text(
            message,
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );

    await Future.delayed(
      const Duration(
        milliseconds: 650,
      ),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      processingScan = false;
    });

    if (restartScanner &&
        selectedTab == 0) {
      try {
        await scannerController.start();
      } catch (_) {}
    }
  }

  // =========================================================
  // SCAN FROM GALLERY
  // =========================================================

  Future<void> _scanFromGallery() async {
    if (processingScan ||
        analyzingGallery) {
      return;
    }

    setState(() {
      analyzingGallery = true;
      scanSuccess = false;
    });

    try {
      await scannerController.stop();

      final XFile? image =
      await imagePicker.pickImage(
        source: ImageSource.gallery,
      );

      if (image == null) {
        if (mounted) {
          setState(() {
            analyzingGallery = false;
          });

          if (selectedTab == 0) {
            try {
              await scannerController.start();
            } catch (_) {}
          }
        }

        return;
      }

      final BarcodeCapture? capture =
      await scannerController.analyzeImage(
        image.path,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        analyzingGallery = false;
      });

      if (capture == null ||
          capture.barcodes.isEmpty) {
        await _showInvalidQr(
          'No QR code was found in this image.',
        );
        return;
      }

      await _handleScan(
        capture,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        analyzingGallery = false;
      });

      await _showInvalidQr(
        'Unable to scan this image. Please try another QR code.',
      );
    }
  }

  // =========================================================
  // QR IMAGE CAPTURE
  // =========================================================

  Future<Uint8List> _captureQrImage() async {
    final boundary =
    qrBoundaryKey.currentContext
        ?.findRenderObject()
    as RenderRepaintBoundary?;

    if (boundary == null) {
      throw Exception(
        'QR code is not ready yet.',
      );
    }

    final ui.Image image =
    await boundary.toImage(
      pixelRatio: 3,
    );

    final byteData =
    await image.toByteData(
      format: ui.ImageByteFormat.png,
    );

    if (byteData == null) {
      throw Exception(
        'Unable to create QR image.',
      );
    }

    return byteData.buffer
        .asUint8List();
  }

  Future<void> _saveQrToGallery() async {
    if (savingQr) {
      return;
    }

    setState(() {
      savingQr = true;
    });

    try {
      final bytes =
      await _captureQrImage();

      final result =
      await ImageGallerySaverPlus
          .saveImage(
        bytes,
        quality: 100,
        name:
        'malaysia_go_friend_qr_$currentUserId',
      );

      if (!mounted) {
        return;
      }

      final bool success =
          result is Map &&
              result['isSuccess'] ==
                  true;

      _showMessage(
        success
            ? 'QR code saved to your gallery.'
            : 'Unable to save QR code.',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to save QR code: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          savingQr = false;
        });
      }
    }
  }

  Future<void> _shareQrImage() async {
    if (sharingQr) {
      return;
    }

    setState(() {
      sharingQr = true;
    });

    try {
      final bytes =
      await _captureQrImage();

      final tempDirectory =
      await getTemporaryDirectory();

      final file =
      File(
        '${tempDirectory.path}/'
            'malaysia_go_friend_qr_'
            '$currentUserId.png',
      );

      await file.writeAsBytes(
        bytes,
        flush: true,
      );

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
            ),
          ],
          text:
          'Scan my Malaysia Go friend QR code to view my tourist profile.',
          title:
          'Malaysia Go Friend QR',
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to share QR code: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          sharingQr = false;
        });
      }
    }
  }

  void _showMessage(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    )
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
          Text(
            message,
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _header(),

            const SizedBox(
              height: 18,
            ),

            Padding(
              padding:
              const EdgeInsets.symmetric(
                horizontal: 18,
              ),
              child: _tabs(),
            ),

            const SizedBox(
              height: 18,
            ),

            Expanded(
              child:
              selectedTab == 0
                  ? _scanTab()
                  : _myQrTab(),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _header() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        0,
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              shape:
              BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color:
                  Colors.black
                      .withValues(
                    alpha: 0.07,
                  ),
                  blurRadius:
                  10,
                  offset:
                  const Offset(
                    0,
                    4,
                  ),
                ),
              ],
            ),
            child: IconButton(
              onPressed:
                  () {
                Navigator.maybePop(
                  context,
                );
              },
              icon:
              const Icon(
                Icons.arrow_back_rounded,
                color:
                deepBlue,
              ),
            ),
          ),

          const Expanded(
            child: Text(
              'Friend QR',
              textAlign:
              TextAlign.center,
              style:
              TextStyle(
                color:
                navy,
                fontSize:
                21,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(
            width: 46,
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TABS
  // =========================================================

  Widget _tabs() {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(
        4,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFFF4F7FB,
        ),
        borderRadius: BorderRadius.circular(
          18,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _tabButton(
              index: 0,
              icon: Icons.qr_code_scanner_rounded,
              label: 'Scan QR',
            ),
          ),

          const SizedBox(
            width: 4,
          ),

          Expanded(
            child: _tabButton(
              index: 1,
              icon: Icons.qr_code_2_rounded,
              label: 'My QR',
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected =
        selectedTab == index;

    return InkWell(
      onTap: () {
        _changeTab(
          index,
        );
      },
      borderRadius: BorderRadius.circular(
        14,
      ),
      child: AnimatedContainer(
        duration: const Duration(
          milliseconds: 180,
        ),

        // 关键：撑满整个 tab 区域
        width: double.infinity,
        height: double.infinity,

        decoration: BoxDecoration(
          color: selected
              ? Colors.white
              : Colors.transparent,

          borderRadius: BorderRadius.circular(
            14,
          ),

          border: selected
              ? Border.all(
            color: const Color(
              0xFFE8EDF5,
            ),
          )
              : null,

          boxShadow: selected
              ? const [
            BoxShadow(
              color: Color(
                0x12000000,
              ),
              blurRadius: 8,
              offset: Offset(
                0,
                2,
              ),
            ),
          ]
              : null,
        ),

        child: Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected
                  ? primaryBlue
                  : grey,
            ),

            const SizedBox(
              width: 7,
            ),

            Text(
              label,
              style: TextStyle(
                color: selected
                    ? primaryBlue
                    : grey,
                fontSize: 12,
                fontWeight: selected
                    ? FontWeight.w800
                    : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SCAN TAB
  // =========================================================

  Widget _scanTab() {
    return SingleChildScrollView(
      padding:
      const EdgeInsets.fromLTRB(
        18,
        4,
        18,
        28,
      ),
      child: Column(
        children: [
          const Text(
            'Scan a friend\'s QR code',
            style:
            TextStyle(
              color:
              navy,
              fontSize:
              18,
              fontWeight:
              FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 6,
          ),

          const Text(
            'Scan their Malaysia Go QR code to view their profile.',
            textAlign:
            TextAlign.center,
            style:
            TextStyle(
              color:
              grey,
              fontSize:
              11,
              height:
              1.45,
            ),
          ),

          const SizedBox(
            height: 22,
          ),

          Container(
            width:
            double.infinity,
            height:
            390,
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFF0D1732,
              ),
              borderRadius:
              BorderRadius.circular(
                28,
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x16000000,
                  ),
                  blurRadius:
                  16,
                  offset:
                  Offset(
                    0,
                    5,
                  ),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius:
              BorderRadius.circular(
                28,
              ),
              child: Stack(
                fit:
                StackFit.expand,
                children: [
                  MobileScanner(
                    controller:
                    scannerController,
                    fit:
                    BoxFit.cover,
                    onDetect:
                    _handleScan,
                    errorBuilder:
                        (
                        context,
                        error,
                        ) {
                      return Container(
                        color:
                        const Color(
                          0xFFF8FAFD,
                        ),
                        alignment:
                        Alignment.center,
                        padding:
                        const EdgeInsets.all(
                          24,
                        ),
                        child:
                        const Column(
                          mainAxisSize:
                          MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.camera_alt_outlined,
                              color:
                              grey,
                              size:
                              44,
                            ),
                            SizedBox(
                              height:
                              12,
                            ),
                            Text(
                              'Camera is unavailable or permission was denied.',
                              textAlign:
                              TextAlign.center,
                              style:
                              TextStyle(
                                color:
                                grey,
                                fontSize:
                                11,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  Center(
                    child: Container(
                      width: 235,
                      height: 235,
                      decoration:
                      BoxDecoration(
                        borderRadius:
                        BorderRadius.circular(
                          26,
                        ),
                        border:
                        Border.all(
                          color:
                          Colors.white,
                          width:
                          3,
                        ),
                      ),
                    ),
                  ),

                  if (processingScan)
                    Container(
                      color: Colors.black.withValues(
                        alpha: 0.38,
                      ),
                      alignment: Alignment.center,
                      child: scanSuccess
                          ? Container(
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                          BorderRadius.circular(
                            20,
                          ),
                        ),
                        child: const Column(
                          mainAxisSize:
                          MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              color: Color(
                                0xFF2E7CF6,
                              ),
                              size: 50,
                            ),

                            SizedBox(
                              height: 10,
                            ),

                            Text(
                              'QR Detected!',
                              style: TextStyle(
                                color: navy,
                                fontSize: 15,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),

                            SizedBox(
                              height: 4,
                            ),

                            Text(
                              'Opening tourist profile...',
                              style: TextStyle(
                                color: grey,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      )
                          : const CircularProgressIndicator(
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(
            height: 18,
          ),

          Row(
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/glossy_tiger_explorer_mascot.png',
                width: 48,
                height: 48,
                fit:
                BoxFit.contain,
                errorBuilder:
                    (_, __, ___) =>
                const SizedBox.shrink(),
              ),
              const SizedBox(
                width: 9,
              ),
              const Flexible(
                child: Text(
                  'Keep the QR code inside the frame.',
                  style:
                  TextStyle(
                    color:
                    grey,
                    fontSize:
                    11,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 18,
          ),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed:
              analyzingGallery ||
                  processingScan
                  ? null
                  : _scanFromGallery,
              icon:
              analyzingGallery
                  ? const SizedBox(
                width: 18,
                height: 18,
                child:
                CircularProgressIndicator(
                  strokeWidth: 2,
                  color:
                  primaryBlue,
                ),
              )
                  : const Icon(
                Icons.photo_library_outlined,
                size: 20,
              ),
              label: Text(
                analyzingGallery
                    ? 'Scanning...'
                    : 'Scan from Gallery',
              ),
              style:
              OutlinedButton.styleFrom(
                foregroundColor:
                primaryBlue,
                side:
                const BorderSide(
                  color:
                  Color(
                    0xFFD7E5F7,
                  ),
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    16,
                  ),
                ),
                textStyle:
                const TextStyle(
                  fontSize: 12,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MY QR TAB
  // =========================================================

  Widget _myQrTab() {
    return FutureBuilder<FriendUser>(
      future:
      myProfileFuture,
      builder:
          (
          context,
          snapshot,
          ) {
        if (snapshot
            .connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child:
            CircularProgressIndicator(
              color:
              primaryBlue,
            ),
          );
        }

        if (snapshot.hasError ||
            !snapshot.hasData) {
          return const Center(
            child:
            Text(
              'Unable to load your profile.',
              style:
              TextStyle(
                color:
                grey,
              ),
            ),
          );
        }

        final profile =
        snapshot.data!;

        final hasAvatar =
            profile.avatarUrl != null &&
                profile.avatarUrl!
                    .isNotEmpty;

        return SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
            18,
            8,
            18,
            28,
          ),
          child: Column(
            children: [
              Container(
                width:
                double.infinity,
                padding:
                const EdgeInsets.fromLTRB(
                  22,
                  24,
                  22,
                  26,
                ),
                decoration:
                BoxDecoration(
                  color:
                  Colors.white,
                  borderRadius:
                  BorderRadius.circular(
                    28,
                  ),
                  border:
                  Border.all(
                    color:
                    const Color(
                      0xFFE8EDF5,
                    ),
                  ),
                  boxShadow:
                  const [
                    BoxShadow(
                      color:
                      Color(
                        0x0D000000,
                      ),
                      blurRadius:
                      14,
                      offset:
                      Offset(
                        0,
                        4,
                      ),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius:
                      38,
                      backgroundColor:
                      const Color(
                        0xFFEAF3FF,
                      ),
                      backgroundImage:
                      hasAvatar
                          ? NetworkImage(
                        profile.avatarUrl!,
                      )
                          : const AssetImage(
                        'assets/images/glossy_tiger_explorer_mascot.png',
                      ) as ImageProvider,
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    Text(
                      profile.fullName,
                      style:
                      const TextStyle(
                        color:
                        navy,
                        fontSize:
                        18,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    RepaintBoundary(
                      key:
                      qrBoundaryKey,
                      child:
                      Container(
                        color:
                        Colors.white,
                        padding:
                        const EdgeInsets.all(
                          14,
                        ),
                        child:
                        Container(
                          padding:
                          const EdgeInsets.all(
                            14,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            Colors.white,
                            borderRadius:
                            BorderRadius.circular(
                              22,
                            ),
                            border:
                            Border.all(
                              color:
                              const Color(
                                0xFFE7EDF5,
                              ),
                            ),
                          ),
                          child:
                          QrImageView(
                            data:
                            myQrData,
                            version:
                            QrVersions.auto,
                            size:
                            235,
                            backgroundColor:
                            Colors.white,
                            eyeStyle:
                            const QrEyeStyle(
                              eyeShape:
                              QrEyeShape.square,
                              color:
                              navy,
                            ),
                            dataModuleStyle:
                            const QrDataModuleStyle(
                              dataModuleShape:
                              QrDataModuleShape.square,
                              color:
                              navy,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    Row(
                      children: [
                        Expanded(
                          child:
                          OutlinedButton.icon(
                            onPressed:
                            savingQr
                                ? null
                                : _saveQrToGallery,
                            icon:
                            savingQr
                                ? const SizedBox(
                              width: 17,
                              height: 17,
                              child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                                color:
                                primaryBlue,
                              ),
                            )
                                : const Icon(
                              Icons.download_rounded,
                              size: 19,
                            ),
                            label:
                            Text(
                              savingQr
                                  ? 'Saving...'
                                  : 'Save QR',
                            ),
                            style:
                            OutlinedButton.styleFrom(
                              foregroundColor:
                              primaryBlue,
                              side:
                              const BorderSide(
                                color:
                                Color(
                                  0xFFD7E5F7,
                                ),
                              ),
                              minimumSize:
                              const Size(
                                0,
                                48,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  15,
                                ),
                              ),
                              textStyle:
                              const TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(
                          width: 10,
                        ),

                        Expanded(
                          child:
                          ElevatedButton.icon(
                            onPressed:
                            sharingQr
                                ? null
                                : _shareQrImage,
                            icon:
                            sharingQr
                                ? const SizedBox(
                              width: 17,
                              height: 17,
                              child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                                color:
                                Colors.white,
                              ),
                            )
                                : const Icon(
                              Icons.ios_share_rounded,
                              size: 18,
                            ),
                            label:
                            Text(
                              sharingQr
                                  ? 'Sharing...'
                                  : 'Share QR',
                            ),
                            style:
                            ElevatedButton.styleFrom(
                              backgroundColor:
                              primaryBlue,
                              foregroundColor:
                              Colors.white,
                              elevation: 0,
                              minimumSize:
                              const Size(
                                0,
                                48,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  15,
                                ),
                              ),
                              textStyle:
                              const TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    const Text(
                      'Let your friend scan this code',
                      style:
                      TextStyle(
                        color:
                        navy,
                        fontSize:
                        13,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),

                    const SizedBox(
                      height: 5,
                    ),

                    const Text(
                      'They will be taken to your tourist profile and can send you a friend request.',
                      textAlign:
                      TextAlign.center,
                      style:
                      TextStyle(
                        color:
                        grey,
                        fontSize:
                        10.5,
                        height:
                        1.45,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 18,
              ),

              Container(
                width:
                double.infinity,
                padding:
                const EdgeInsets.all(
                  14,
                ),
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFFF4F8FF,
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    18,
                  ),
                  border:
                  Border.all(
                    color:
                    const Color(
                      0xFFDCE8FB,
                    ),
                  ),
                ),
                child:
                const Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color:
                      primaryBlue,
                      size:
                      21,
                    ),
                    SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child:
                      Text(
                        'Your QR code only identifies your Malaysia Go profile. It does not automatically add anyone as a friend.',
                        style:
                        TextStyle(
                          color:
                          grey,
                          fontSize:
                          10,
                          height:
                          1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}