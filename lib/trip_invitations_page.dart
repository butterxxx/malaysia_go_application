import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/trip_collaboration_service.dart';
import 'upcoming_trips_page.dart';

class TripInvitationsPage
    extends StatefulWidget {
  const TripInvitationsPage({
    super.key,
  });

  @override
  State<TripInvitationsPage>
  createState() =>
      _TripInvitationsPageState();
}

class _TripInvitationsPageState
    extends State<TripInvitationsPage> {
  static const Color navy =
  Color(0xFF07195B);
  static const Color blue =
  Color(0xFF1478F2);
  static const Color green =
  Color(0xFF32B85E);
  static const Color textGrey =
  Color(0xFF74809D);
  static const Color pageBg =
  Color(0xFFFBFCFF);

  final TripCollaborationService
  service =
  TripCollaborationService();

  final TextEditingController
  codeController =
  TextEditingController();

  final FocusNode codeFocus =
  FocusNode();

  final MobileScannerController
  scannerController =
  MobileScannerController();

  final ImagePicker imagePicker =
  ImagePicker();

  // 0 = Code, 1 = QR
  int selectedJoinMethod = 0;

  bool loading = true;
  bool joiningByCode = false;
  bool joiningByQr = false;
  String? error;

  List<PendingTripFriendInvite>
  invites = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    codeController.dispose();
    codeFocus.dispose();
    scannerController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final result =
      await service
          .loadMyPendingInvites();

      if (!mounted) {
        return;
      }

      setState(() {
        invites = result;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> _respond(
      PendingTripFriendInvite invite,
      bool accept,
      ) async {
    try {
      await service.respondToInvite(
        inviteId: invite.inviteId,
        accept: accept,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        invites.removeWhere(
              (item) =>
          item.inviteId ==
              invite.inviteId,
        );
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? 'Trip joined!'
                : 'Invitation declined.',
          ),
        ),
      );

      if (accept) {
        await _openUpcomingTrips();
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Unable to update invite: $e',
          ),
        ),
      );
    }
  }

  Future<void> _joinWithCode() async {
    final String code =
    codeController.text
        .trim()
        .toUpperCase();

    if (code.isEmpty) {
      _message(
        'Please enter the trip code.',
      );
      codeFocus.requestFocus();
      return;
    }

    if (code.length < 4) {
      _message(
        'Please check the trip code.',
      );
      codeFocus.requestFocus();
      return;
    }

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (
          dialogContext,
          ) {
        return AlertDialog(
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              22,
            ),
          ),
          title: const Text(
            'Join this trip?',
            style: TextStyle(
              color: navy,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          content: Text(
            'Use trip code $code to join this shared trip?',
            style: const TextStyle(
              color: textGrey,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    false,
                  ),
              child:
              const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    true,
                  ),
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                blue,
                foregroundColor:
                Colors.white,
              ),
              child:
              const Text(
                'Join Trip',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true ||
        !mounted) {
      return;
    }

    setState(() {
      joiningByCode = true;
    });

    try {
      await service.joinByInviteCode(
        code,
      );

      if (!mounted) {
        return;
      }

      codeController.clear();
      codeFocus.unfocus();

      _message(
        'Trip joined successfully! ✨',
      );

      await _load();

      if (!mounted) {
        return;
      }

      await _openUpcomingTrips();
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        _cleanJoinError(
          e,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          joiningByCode = false;
        });
      }
    }
  }


  // =========================================================
  // QR JOIN
  // =========================================================

  String? _extractInviteCodeFromQr(
      String rawValue,
      ) {
    final clean =
    rawValue.trim();

    if (clean.isEmpty) {
      return null;
    }

    // QR can contain only the 6-character invite code.
    final directCode =
    clean.toUpperCase();

    if (RegExp(
      r'^[A-Z0-9]{6}$',
    ).hasMatch(
      directCode,
    )) {
      return directCode;
    }

    // Also support a future deep-link / URL QR such as:
    // malaysiago://trip/invite/ABC123
    // https://.../trip/invite?code=ABC123
    try {
      final uri =
      Uri.parse(
        clean,
      );

      final queryCode =
      uri.queryParameters[
      'code']
          ?.trim()
          .toUpperCase();

      if (queryCode != null &&
          RegExp(
            r'^[A-Z0-9]{6}$',
          ).hasMatch(
            queryCode,
          )) {
        return queryCode;
      }

      if (uri.pathSegments.isNotEmpty) {
        final lastSegment =
        uri.pathSegments.last
            .trim()
            .toUpperCase();

        if (RegExp(
          r'^[A-Z0-9]{6}$',
        ).hasMatch(
          lastSegment,
        )) {
          return lastSegment;
        }
      }
    } catch (_) {}

    return null;
  }

  Future<void> _handleQrDetect(
      BarcodeCapture capture,
      ) async {
    if (selectedJoinMethod != 1 ||
        joiningByQr ||
        capture.barcodes.isEmpty) {
      return;
    }

    final rawValue =
        capture.barcodes.first.rawValue;

    if (rawValue == null ||
        rawValue.trim().isEmpty) {
      return;
    }

    final code =
    _extractInviteCodeFromQr(
      rawValue,
    );

    if (code == null) {
      _message(
        'This QR code is not a valid trip invitation.',
      );
      return;
    }

    await _joinWithScannedCode(
      code,
    );
  }

  Future<void> _scanQrFromGallery() async {
    if (joiningByQr) {
      return;
    }

    try {
      final XFile? image =
      await imagePicker.pickImage(
        source:
        ImageSource.gallery,
      );

      if (image == null) {
        return;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        joiningByQr = true;
      });

      // Pause the live camera while analysing the selected image.
      try {
        await scannerController.stop();
      } catch (_) {}

      final BarcodeCapture? capture =
      await scannerController
          .analyzeImage(
        image.path,
        formats: const [
          BarcodeFormat.qrCode,
        ],
      );

      if (!mounted) {
        return;
      }

      if (capture == null ||
          capture.barcodes.isEmpty) {
        _message(
          'No QR code was found in this image.',
        );
        return;
      }

      String? code;

      for (final barcode
      in capture.barcodes) {
        final rawValue =
            barcode.rawValue;

        if (rawValue == null ||
            rawValue.trim().isEmpty) {
          continue;
        }

        code =
            _extractInviteCodeFromQr(
              rawValue,
            );

        if (code != null) {
          break;
        }
      }

      if (code == null) {
        _message(
          'This image does not contain a valid trip invitation QR code.',
        );
        return;
      }

      // Let the common method manage the loading state from here.
      setState(() {
        joiningByQr = false;
      });

      await _joinWithScannedCode(
        code,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to scan image: $e',
      );
    } finally {
      if (mounted &&
          joiningByQr) {
        setState(() {
          joiningByQr = false;
        });
      }

      if (mounted &&
          selectedJoinMethod == 1 &&
          !joiningByQr) {
        try {
          await scannerController.start();
        } catch (_) {}
      }
    }
  }

  Future<void> _joinWithScannedCode(
      String code,
      ) async {
    if (joiningByQr) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      joiningByQr = true;
    });

    // Stop scanning while the confirmation dialog is open.
    try {
      await scannerController.stop();
    } catch (_) {}

    try {
      final bool? confirmed =
      await showDialog<bool>(
        context: context,
        builder: (
            dialogContext,
            ) {
          return AlertDialog(
            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                22,
              ),
            ),
            title:
            const Text(
              'Join this trip?',
              style:
              TextStyle(
                color: navy,
                fontWeight:
                FontWeight.w900,
              ),
            ),
            content:
            Text(
              'Use the scanned trip code $code to join this shared trip?',
              style:
              const TextStyle(
                color: textGrey,
                height: 1.4,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(
                      dialogContext,
                      false,
                    ),
                child:
                const Text(
                  'Cancel',
                ),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(
                      dialogContext,
                      true,
                    ),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  blue,
                  foregroundColor:
                  Colors.white,
                ),
                child:
                const Text(
                  'Join Trip',
                ),
              ),
            ],
          );
        },
      );

      if (confirmed != true ||
          !mounted) {
        return;
      }

      await service.joinByInviteCode(
        code,
      );

      if (!mounted) {
        return;
      }

      _message(
        'Trip joined successfully! ✨',
      );

      await _load();

      if (!mounted) {
        return;
      }

      await _openUpcomingTrips();
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        _cleanJoinError(
          e,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          joiningByQr = false;
        });

        if (selectedJoinMethod == 1) {
          try {
            await scannerController.start();
          } catch (_) {}
        }
      }
    }
  }

  Future<void>
  _openUpcomingTrips() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
        const UpcomingTripsPage(),
      ),
    );
  }

  String _cleanJoinError(
      Object error,
      ) {
    final String text =
    error.toString();

    if (text.contains(
      'You are already the owner of this trip.',
    )) {
      return 'You are already the owner of this trip.';
    }

    if (text.contains(
      'You have already joined this trip.',
    )) {
      return 'You have already joined this trip.';
    }

    if (text.contains(
      'This invite code is invalid or has expired.',
    )) {
      return 'This invite code is invalid or has expired.';
    }

    if (text.contains(
      'Trip not found.',
    )) {
      return 'Trip not found.';
    }

    if (text.contains(
      'Please login first.',
    )) {
      return 'Please login first.';
    }

    return text
        .replaceFirst(
      'Bad state: ',
      '',
    )
        .replaceFirst(
      'StateError: ',
      '',
    )
        .replaceFirst(
      'Exception: ',
      '',
    );
  }

  void _message(
      String text,
      ) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(text),
      ),
    );
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        foregroundColor: navy,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Trip Invitations',
          style: TextStyle(
            fontWeight:
            FontWeight.w900,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            14,
            18,
            30,
          ),
          children: [
            _joinCodeCard(),
            const SizedBox(
              height: 22,
            ),
            _sectionHeader(),
            const SizedBox(
              height: 12,
            ),
            if (loading)
              _loadingInvites()
            else if (error != null)
              _errorCard()
            else if (invites.isEmpty)
                _emptyCard()
              else
                ...invites.map(
                  _inviteCard,
                ),
          ],
        ),
      ),
    );
  }

  Widget _joinCodeCard() {
    return Container(
      padding:
      const EdgeInsets.all(
        18,
      ),
      decoration:
      BoxDecoration(
        gradient:
        const LinearGradient(
          begin:
          Alignment.topLeft,
          end:
          Alignment.bottomRight,
          colors: [
            Color(
              0xFFF1F7FF,
            ),
            Color(
              0xFFF7F3FF,
            ),
          ],
        ),
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFDDE8FF,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(
              .04,
            ),
            blurRadius: 14,
            offset:
            const Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child:
      Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor:
                Color(
                  0xFFE4EEFF,
                ),
                child: Icon(
                  Icons
                      .group_add_rounded,
                  color: blue,
                ),
              ),
              SizedBox(
                width: 12,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Join a Shared Trip',
                      style:
                      TextStyle(
                        color: navy,
                        fontSize: 17,
                        fontWeight:
                        FontWeight.w900,
                      ),
                    ),
                    SizedBox(
                      height: 3,
                    ),
                    Text(
                      'Use a trip code or scan the owner’s QR code.',
                      style:
                      TextStyle(
                        color: textGrey,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 16,
          ),

          // =====================================================
          // CODE / QR TABS
          // =====================================================

          Container(
            height: 45,
            padding:
            const EdgeInsets.all(
              4,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFEAF0FA,
              ),
              borderRadius:
              BorderRadius.circular(
                15,
              ),
            ),
            child:
            Row(
              children: [
                Expanded(
                  child:
                  _joinMethodTab(
                    index: 0,
                    icon:
                    Icons
                        .confirmation_number_outlined,
                    label:
                    'Trip Code',
                  ),
                ),
                const SizedBox(
                  width: 4,
                ),
                Expanded(
                  child:
                  _joinMethodTab(
                    index: 1,
                    icon:
                    Icons
                        .qr_code_scanner_rounded,
                    label:
                    'Scan QR',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 16,
          ),

          AnimatedSwitcher(
            duration:
            const Duration(
              milliseconds: 220,
            ),
            child:
            selectedJoinMethod == 0
                ? _codeJoinContent()
                : _qrJoinContent(),
          ),
        ],
      ),
    );
  }

  Widget _joinMethodTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected =
        selectedJoinMethod ==
            index;

    return InkWell(
      onTap:
      joiningByCode ||
          joiningByQr
          ? null
          : () async {
        if (selectedJoinMethod ==
            index) {
          return;
        }

        if (selectedJoinMethod == 1) {
          try {
            await scannerController.stop();
          } catch (_) {}
        }

        if (!mounted) {
          return;
        }

        setState(() {
          selectedJoinMethod =
              index;
        });

        if (index == 1) {
          codeFocus.unfocus();

          try {
            await scannerController.start();
          } catch (_) {}
        }
      },
      borderRadius:
      BorderRadius.circular(
        12,
      ),
      child:
      AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 180,
        ),
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          selected
              ? Colors.white
              : Colors.transparent,
          borderRadius:
          BorderRadius.circular(
            12,
          ),
          boxShadow:
          selected
              ? [
            BoxShadow(
              color:
              navy.withOpacity(
                .07,
              ),
              blurRadius: 7,
              offset:
              const Offset(
                0,
                2,
              ),
            ),
          ]
              : const [],
        ),
        child:
        Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color:
              selected
                  ? blue
                  : textGrey,
            ),
            const SizedBox(
              width: 6,
            ),
            Text(
              label,
              style:
              TextStyle(
                color:
                selected
                    ? navy
                    : textGrey,
                fontSize: 11.5,
                fontWeight:
                selected
                    ? FontWeight.w900
                    : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeJoinContent() {
    return Column(
      key:
      const ValueKey(
        'trip-code-tab',
      ),
      children: [
        TextField(
          controller:
          codeController,
          focusNode:
          codeFocus,
          enabled:
          !joiningByCode,
          textCapitalization:
          TextCapitalization
              .characters,
          textInputAction:
          TextInputAction.done,
          maxLength: 6,
          inputFormatters: [
            FilteringTextInputFormatter
                .allow(
              RegExp(
                r'[A-Za-z0-9]',
              ),
            ),
            UpperCaseTextFormatter(),
          ],
          onSubmitted: (_) {
            if (!joiningByCode) {
              _joinWithCode();
            }
          },
          style:
          const TextStyle(
            color: navy,
            fontSize: 19,
            letterSpacing: 5,
            fontWeight:
            FontWeight.w900,
          ),
          decoration:
          InputDecoration(
            counterText: '',
            hintText: 'ABC123',
            hintStyle:
            const TextStyle(
              color:
              Color(
                0xFFAEB7C9,
              ),
              letterSpacing: 4,
            ),
            filled: true,
            fillColor:
            Colors.white,
            prefixIcon:
            const Icon(
              Icons
                  .key_rounded,
              color: blue,
            ),
            border:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              borderSide:
              const BorderSide(
                color:
                Color(
                  0xFFDDE4EF,
                ),
              ),
            ),
            enabledBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              borderSide:
              const BorderSide(
                color:
                Color(
                  0xFFDDE4EF,
                ),
              ),
            ),
            focusedBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(
                17,
              ),
              borderSide:
              const BorderSide(
                color: blue,
                width: 1.6,
              ),
            ),
          ),
        ),

        const SizedBox(
          height: 12,
        ),

        SizedBox(
          width:
          double.infinity,
          height: 49,
          child:
          ElevatedButton.icon(
            onPressed:
            joiningByCode
                ? null
                : _joinWithCode,
            icon:
            joiningByCode
                ? const SizedBox(
              width: 18,
              height: 18,
              child:
              CircularProgressIndicator(
                strokeWidth: 2,
                color:
                Colors.white,
              ),
            )
                : const Icon(
              Icons
                  .group_add_rounded,
            ),
            label:
            Text(
              joiningByCode
                  ? 'Joining Trip...'
                  : 'Join Trip',
            ),
            style:
            ElevatedButton.styleFrom(
              backgroundColor:
              blue,
              foregroundColor:
              Colors.white,
              disabledBackgroundColor:
              const Color(
                0xFFB7C8E9,
              ),
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  17,
                ),
              ),
              textStyle:
              const TextStyle(
                fontSize: 13,
                fontWeight:
                FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _qrJoinContent() {
    return Column(
      key:
      const ValueKey(
        'trip-qr-tab',
      ),
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Container(
          width:
          double.infinity,
          height: 250,
          clipBehavior:
          Clip.antiAlias,
          decoration:
          BoxDecoration(
            color:
            const Color(
              0xFF0D173B,
            ),
            borderRadius:
            BorderRadius.circular(
              20,
            ),
            border:
            Border.all(
              color:
              const Color(
                0xFFD9E4F7,
              ),
            ),
          ),
          child:
          Stack(
            fit:
            StackFit.expand,
            children: [
              MobileScanner(
                controller:
                scannerController,
                onDetect:
                _handleQrDetect,
              ),

              Container(
                decoration:
                BoxDecoration(
                  gradient:
                  LinearGradient(
                    begin:
                    Alignment.topCenter,
                    end:
                    Alignment.bottomCenter,
                    colors: [
                      Colors.black
                          .withOpacity(
                        .08,
                      ),
                      Colors.transparent,
                      Colors.black
                          .withOpacity(
                        .12,
                      ),
                    ],
                  ),
                ),
              ),

              Center(
                child:
                Container(
                  width: 170,
                  height: 170,
                  decoration:
                  BoxDecoration(
                    borderRadius:
                    BorderRadius.circular(
                      22,
                    ),
                    border:
                    Border.all(
                      color:
                      Colors.white,
                      width: 2.2,
                    ),
                  ),
                ),
              ),

              Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child:
                Center(
                  child:
                  Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xCC07195B,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        20,
                      ),
                    ),
                    child:
                    Row(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        if (joiningByQr) ...[
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child:
                            CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color:
                              Colors.white,
                            ),
                          ),
                          const SizedBox(
                            width: 7,
                          ),
                        ] else ...[
                          const Icon(
                            Icons
                                .qr_code_scanner_rounded,
                            size: 15,
                            color:
                            Colors.white,
                          ),
                          const SizedBox(
                            width: 6,
                          ),
                        ],
                        Text(
                          joiningByQr
                              ? 'Checking QR...'
                              : 'Align the QR inside the frame',
                          style:
                          const TextStyle(
                            color:
                            Colors.white,
                            fontSize: 10.5,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(
          height: 12,
        ),

        SizedBox(
          width:
          double.infinity,
          height: 45,
          child:
          OutlinedButton.icon(
            onPressed:
            joiningByQr
                ? null
                : _scanQrFromGallery,
            icon:
            const Icon(
              Icons
                  .photo_library_outlined,
              size: 18,
            ),
            label:
            const Text(
              'Scan from Gallery',
            ),
            style:
            OutlinedButton.styleFrom(
              foregroundColor:
              blue,
              backgroundColor:
              Colors.white,
              disabledForegroundColor:
              const Color(
                0xFF9FB3D8,
              ),
              side:
              const BorderSide(
                color:
                Color(
                  0xFFCFE0FA,
                ),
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
          height: 11,
        ),

        const Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Icon(
              Icons
                  .info_outline_rounded,
              size: 16,
              color: blue,
            ),
            SizedBox(
              width: 7,
            ),
            Expanded(
              child: Text(
                'Scan the QR code with your camera or choose a QR image '
                    'from your gallery. You will be asked to confirm before joining.',
                style:
                TextStyle(
                  color: textGrey,
                  fontSize: 10.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sectionHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Pending Invitations',
            style: TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ),
        if (!loading)
          Container(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 5,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFEAF2FF,
              ),
              borderRadius:
              BorderRadius.circular(
                14,
              ),
            ),
            child: Text(
              '${invites.length}',
              style:
              const TextStyle(
                color: blue,
                fontSize: 10,
                fontWeight:
                FontWeight.w900,
              ),
            ),
          ),
      ],
    );
  }

  Widget _loadingInvites() {
    return Container(
      height: 125,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFE4EAF3,
          ),
        ),
      ),
      alignment:
      Alignment.center,
      child: const Column(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            strokeWidth: 2.5,
          ),
          SizedBox(height: 10),
          Text(
            'Loading invitations...',
            style: TextStyle(
              color: textGrey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorCard() {
    return Container(
      padding:
      const EdgeInsets.all(
        18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFFFDADA,
          ),
        ),
      ),
      child: Column(
        children: [
          Text(
            error!,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              color:
              Colors.redAccent,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(
            height: 7,
          ),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            label:
            const Text(
              'Retry',
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard() {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFE4EAF3,
          ),
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons
                .mark_email_read_outlined,
            color:
            Color(
              0xFF9AA8C4,
            ),
            size: 40,
          ),
          SizedBox(height: 10),
          Text(
            'No pending invitations',
            style: TextStyle(
              color: navy,
              fontSize: 15,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'You can still join a trip using the code above.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color: textGrey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _inviteCard(
      PendingTripFriendInvite invite,
      ) {
    return Container(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),
      padding:
      const EdgeInsets.all(
        17,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border: Border.all(
          color:
          const Color(
            0xFFE4EAF3,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(
              .03,
            ),
            blurRadius: 10,
            offset:
            const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor:
                Color(
                  0xFFEAF2FF,
                ),
                child: Icon(
                  Icons
                      .mail_outline_rounded,
                  color: blue,
                  size: 20,
                ),
              ),
              const SizedBox(
                width: 10,
              ),
              Expanded(
                child: Text(
                  '${invite.inviterName} invited you to join',
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 13,
          ),
          Text(
            invite.tripName,
            style:
            const TextStyle(
              color: navy,
              fontSize: 18,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          if (invite
              .destinationCity
              .isNotEmpty) ...[
            const SizedBox(
              height: 4,
            ),
            Row(
              children: [
                const Icon(
                  Icons
                      .location_on_outlined,
                  color: textGrey,
                  size: 15,
                ),
                const SizedBox(
                  width: 4,
                ),
                Expanded(
                  child: Text(
                    invite
                        .destinationCity,
                    style:
                    const TextStyle(
                      color: textGrey,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(
            height: 15,
          ),
          Row(
            children: [
              Expanded(
                child:
                OutlinedButton(
                  onPressed: () =>
                      _respond(
                        invite,
                        false,
                      ),
                  style:
                  OutlinedButton
                      .styleFrom(
                    foregroundColor:
                    textGrey,
                    side:
                    const BorderSide(
                      color:
                      Color(
                        0xFFDDE4EF,
                      ),
                    ),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        15,
                      ),
                    ),
                  ),
                  child:
                  const Text(
                    'Decline',
                  ),
                ),
              ),
              const SizedBox(
                width: 9,
              ),
              Expanded(
                child:
                ElevatedButton(
                  onPressed: () =>
                      _respond(
                        invite,
                        true,
                      ),
                  style:
                  ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    blue,
                    foregroundColor:
                    Colors.white,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius
                          .circular(
                        15,
                      ),
                    ),
                  ),
                  child:
                  const Text(
                    'Join Trip',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class UpperCaseTextFormatter
    extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue,
      TextEditingValue newValue,
      ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection:
      TextSelection.collapsed(
        offset:
        newValue.selection.end,
      ),
    );
  }
}
