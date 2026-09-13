import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'database/database_link.dart';
import 'event_model.dart';

class EventCheckInPage extends StatefulWidget {
  const EventCheckInPage({
    super.key,
    required this.event,
  });

  final KyEventModel event;

  @override
  State<EventCheckInPage> createState() =>
      _EventCheckInPageState();
}

class _EventCheckInPageState
    extends State<EventCheckInPage> {
  static const Color _navy =
  Color(0xFF07156A);
  static const Color _blue =
  Color(0xFF1155F5);
  static const Color _green =
  Color(0xFF20A451);
  static const Color _red =
  Color(0xFFD64545);
  static const Color _grey =
  Color(0xFF60709B);
  static const Color _background =
  Color(0xFFF7F9FC);

  bool _isCheckingIn = false;
  bool _alreadyCheckedIn = false;

  String? _statusMessage;
  String? _statusReason;
  double? _distanceMeters;

  KyEventModel get event =>
      widget.event;

  @override
  void initState() {
    super.initState();
    _loadExistingAttendance();
  }

  // ============================================================
  // CHECK EXISTING ATTENDANCE
  // ============================================================

  Future<void> _loadExistingAttendance() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return;
    }

    try {
      final List<dynamic> rows =
      await DatabaseLink.client
          .from('event_attendance')
          .select(
        'id, status, checked_in_at, distance_meters',
      )
          .eq(
        'user_id',
        user.id,
      )
          .eq(
        'event_id',
        event.id,
      )
          .eq(
        'status',
        'successful',
      )
          .limit(1);

      if (!mounted) {
        return;
      }

      if (rows.isNotEmpty) {
        final Map<String, dynamic> row =
        Map<String, dynamic>.from(
          rows.first as Map,
        );

        setState(() {
          _alreadyCheckedIn = true;
          _statusReason =
          'already_checked_in';
          _statusMessage =
          'Your attendance has already been recorded for this event.';

          final dynamic rawDistance =
          row['distance_meters'];

          if (rawDistance is num) {
            _distanceMeters =
                rawDistance.toDouble();
          }
        });
      }
    } catch (e) {
      debugPrint(
        'LOAD EVENT ATTENDANCE ERROR: $e',
      );
    }
  }

  // ============================================================
  // CHECK-IN
  // ============================================================

  Future<void> _checkIn() async {
    if (_isCheckingIn ||
        _alreadyCheckedIn) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in before checking in.',
      );
      return;
    }

    setState(() {
      _isCheckingIn = true;
      _statusMessage = null;
      _statusReason = null;
      _distanceMeters = null;
    });

    try {
      final bool locationReady =
      await _ensureLocationPermission();

      if (!locationReady) {
        return;
      }

      final Position position =
      await Geolocator.getCurrentPosition(
        desiredAccuracy:
        LocationAccuracy.high,
      );

      final dynamic response =
      await DatabaseLink.client.rpc(
        'check_in_event',
        params: {
          'p_event_id':
          event.id,
          'p_user_latitude':
          position.latitude,
          'p_user_longitude':
          position.longitude,
        },
      );

      final Map<String, dynamic> result =
      response is Map
          ? Map<String, dynamic>.from(
        response,
      )
          : <String, dynamic>{};

      final bool success =
          result['success'] == true;

      final String reason =
          result['reason']
              ?.toString() ??
              'unknown';

      final String message =
          result['message']
              ?.toString() ??
              (success
                  ? 'Attendance recorded successfully.'
                  : 'Unable to check in.');

      final dynamic rawDistance =
      result['distance_meters'];

      if (!mounted) {
        return;
      }

      setState(() {
        _statusReason = reason;
        _statusMessage = message;

        if (rawDistance is num) {
          _distanceMeters =
              rawDistance.toDouble();
        }

        if (success ||
            reason ==
                'already_checked_in') {
          _alreadyCheckedIn = true;
        }
      });

      if (success) {
        await _showSuccessDialog();
      }
    } catch (e, stackTrace) {
      debugPrint(
        'EVENT CHECK-IN ERROR: $e',
      );
      debugPrint(
        'EVENT CHECK-IN STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _statusReason = 'error';
        _statusMessage =
        'Unable to check in right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingIn = false;
        });
      }
    }
  }

  // ============================================================
  // LOCATION PERMISSION
  // ============================================================

  Future<bool>
  _ensureLocationPermission() async {
    final bool serviceEnabled =
    await Geolocator
        .isLocationServiceEnabled();

    if (!serviceEnabled) {
      if (!mounted) {
        return false;
      }

      final bool? openSettings =
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor:
            Colors.white,
            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                24,
              ),
            ),
            title:
            const Text(
              'Turn on Location',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _navy,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            content:
            const Text(
              'Malaysia Go needs your current location to verify that you are at the event venue.',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                _grey,
                height:
                1.45,
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    () {
                  Navigator.pop(
                    dialogContext,
                    false,
                  );
                },
                child:
                const Text(
                  'Not Now',
                ),
              ),
              ElevatedButton(
                onPressed:
                    () {
                  Navigator.pop(
                    dialogContext,
                    true,
                  );
                },
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  _blue,
                  foregroundColor:
                  Colors.white,
                ),
                child:
                const Text(
                  'Open Settings',
                ),
              ),
            ],
          );
        },
      );

      if (openSettings == true) {
        await Geolocator
            .openLocationSettings();
      }

      return false;
    }

    LocationPermission permission =
    await Geolocator
        .checkPermission();

    if (permission ==
        LocationPermission.denied) {
      permission =
      await Geolocator
          .requestPermission();
    }

    if (permission ==
        LocationPermission.denied ||
        permission ==
            LocationPermission
                .deniedForever) {
      if (!mounted) {
        return false;
      }

      if (permission ==
          LocationPermission
              .deniedForever) {
        final bool? openSettings =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              backgroundColor:
              Colors.white,
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  24,
                ),
              ),
              title:
              const Text(
                'Location Permission Needed',
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  _navy,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
              content:
              const Text(
                'Location permission is disabled for Malaysia Go. Enable it in your phone settings to use event check-in.',
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  _grey,
                  height:
                  1.45,
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      () {
                    Navigator.pop(
                      dialogContext,
                      false,
                    );
                  },
                  child:
                  const Text(
                    'Cancel',
                  ),
                ),
                ElevatedButton(
                  onPressed:
                      () {
                    Navigator.pop(
                      dialogContext,
                      true,
                    );
                  },
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    _blue,
                    foregroundColor:
                    Colors.white,
                  ),
                  child:
                  const Text(
                    'Open Settings',
                  ),
                ),
              ],
            );
          },
        );

        if (openSettings == true) {
          await Geolocator
              .openAppSettings();
        }
      } else {
        _showMessage(
          'Location permission is needed to check in.',
        );
      }

      return false;
    }

    return true;
  }

  // ============================================================
  // SUCCESS POPUP
  // ============================================================

  Future<void>
  _showSuccessDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.55,
      ),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          elevation: 0,
          insetPadding:
          const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: Container(
            width: double.infinity,
            padding:
            const EdgeInsets.fromLTRB(
              22,
              24,
              22,
              22,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              borderRadius:
              BorderRadius.circular(
                30,
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x24000000,
                  ),
                  blurRadius:
                  24,
                  offset:
                  Offset(
                    0,
                    10,
                  ),
                ),
              ],
            ),
            child:
            Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration:
                  const BoxDecoration(
                    color:
                    Color(
                      0xFFEAF8EF,
                    ),
                    shape:
                    BoxShape.circle,
                  ),
                  child:
                  const Icon(
                    Icons
                        .check_circle_rounded,
                    color:
                    _green,
                    size: 48,
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                const Text(
                  'You’re Here!',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _navy,
                    fontSize: 24,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                const Text(
                  'Your attendance has been recorded successfully.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _grey,
                    fontSize: 12,
                    height: 1.45,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),

                if (_distanceMeters !=
                    null) ...[
                  const SizedBox(
                    height: 12,
                  ),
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
                        0xFFF0F5FF,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        999,
                      ),
                    ),
                    child:
                    Text(
                      '${_distanceMeters!.toStringAsFixed(0)} m from event location',
                      style:
                      const TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        _blue,
                        fontSize: 10.5,
                        fontWeight:
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ],

                const SizedBox(
                  height: 20,
                ),

                SizedBox(
                  width:
                  double.infinity,
                  height:
                  50,
                  child:
                  ElevatedButton(
                    onPressed:
                        () {
                      Navigator.pop(
                        dialogContext,
                      );
                    },
                    style:
                    ElevatedButton.styleFrom(
                      elevation:
                      0,
                      backgroundColor:
                      _blue,
                      foregroundColor:
                      Colors.white,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          18,
                        ),
                      ),
                    ),
                    child:
                    const Text(
                      'Done',
                      style:
                      TextStyle(
                        fontFamily:
                        'Poppins',
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMessage(
      String message,
      ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          content:
          Text(
            message,
          ),
        ),
      );
  }

  // ============================================================
  // STATUS UI
  // ============================================================

  Color get _statusColor {
    switch (_statusReason) {
      case 'checked_in':
      case 'already_checked_in':
        return _green;

      case 'too_far':
      case 'too_early':
      case 'too_late':
      case 'error':
        return _red;

      default:
        return _blue;
    }
  }

  IconData get _statusIcon {
    switch (_statusReason) {
      case 'checked_in':
      case 'already_checked_in':
        return Icons
            .check_circle_rounded;

      case 'too_far':
        return Icons
            .location_off_rounded;

      case 'too_early':
        return Icons
            .schedule_rounded;

      case 'too_late':
        return Icons
            .event_busy_rounded;

      case 'error':
        return Icons
            .error_outline_rounded;

      default:
        return Icons
            .info_outline_rounded;
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      _background,
      appBar:
      AppBar(
        backgroundColor:
        Colors.white,
        foregroundColor:
        _navy,
        elevation:
        0,
        surfaceTintColor:
        Colors.transparent,
        centerTitle:
        true,
        title:
        const Text(
          'Event Check-In',
          style:
          TextStyle(
            fontFamily:
            'Poppins',
            color:
            _navy,
            fontSize:
            19,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
      body:
      SafeArea(
        top:
        false,
        child:
        SingleChildScrollView(
          physics:
          const BouncingScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            30,
          ),
          child:
          Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _buildEventCard(),

              const SizedBox(
                height: 18,
              ),

              _buildHowItWorks(),

              if (_statusMessage !=
                  null) ...[
                const SizedBox(
                  height: 16,
                ),
                _buildStatusCard(),
              ],

              const SizedBox(
                height: 22,
              ),

              _buildCheckInButton(),

              const SizedBox(
                height: 12,
              ),

              const Center(
                child:
                Text(
                  'Your location is only checked when you press “I’m Here”.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    Color(
                      0xFF8A95A8,
                    ),
                    fontSize:
                    10.2,
                    height:
                    1.4,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventCard() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.all(
        17,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFE3E8F1,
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
            12,
            offset:
            Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child:
      Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width:
            54,
            height:
            54,
            decoration:
            const BoxDecoration(
              color:
              Color(
                0xFFEAF1FF,
              ),
              shape:
              BoxShape.circle,
            ),
            child:
            const Icon(
              Icons
                  .location_on_rounded,
              color:
              _blue,
              size:
              29,
            ),
          ),

          const SizedBox(
            height: 13,
          ),

          Text(
            event.title,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              _navy,
              fontSize:
              17,
              height:
              1.25,
              fontWeight:
              FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 11,
          ),

          _InfoLine(
            icon:
            Icons
                .calendar_month_outlined,
            text:
            '${event.date} • ${event.time}',
          ),

          const SizedBox(
            height: 8,
          ),

          _InfoLine(
            icon:
            Icons
                .location_on_outlined,
            text:
            event.location,
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorks() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        16,
        15,
        16,
        15,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF1F5FF,
        ),
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFD6E1FF,
          ),
        ),
      ),
      child:
      const Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .my_location_rounded,
            color:
            _blue,
            size:
            21,
          ),
          SizedBox(
            width:
            10,
          ),
          Expanded(
            child:
            Text(
              'Tap “I’m Here” when you arrive. Malaysia Go will verify your current location and the event check-in time before recording your attendance.',
              style:
              TextStyle(
                fontFamily:
                'Poppins',
                color:
                Color(
                  0xFF40527D,
                ),
                fontSize:
                10.8,
                height:
                1.45,
                fontWeight:
                FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.all(
        14,
      ),
      decoration:
      BoxDecoration(
        color:
        _statusColor.withValues(
          alpha:
          0.08,
        ),
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        border:
        Border.all(
          color:
          _statusColor.withValues(
            alpha:
            0.25,
          ),
        ),
      ),
      child:
      Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            _statusIcon,
            color:
            _statusColor,
            size:
            21,
          ),

          const SizedBox(
            width:
            10,
          ),

          Expanded(
            child:
            Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  _statusMessage!,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    _statusColor,
                    fontSize:
                    11.3,
                    height:
                    1.4,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                if (_distanceMeters !=
                    null) ...[
                  const SizedBox(
                    height:
                    4,
                  ),
                  Text(
                    'Distance: ${_distanceMeters!.toStringAsFixed(0)} m',
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      _grey,
                      fontSize:
                      10,
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckInButton() {
    final bool disabled =
        _isCheckingIn ||
            _alreadyCheckedIn;

    return SizedBox(
      width:
      double.infinity,
      height:
      56,
      child:
      ElevatedButton.icon(
        onPressed:
        disabled
            ? null
            : _checkIn,
        style:
        ElevatedButton.styleFrom(
          elevation:
          0,
          backgroundColor:
          _alreadyCheckedIn
              ? _green
              : _blue,
          disabledBackgroundColor:
          _alreadyCheckedIn
              ? _green
              : const Color(
            0xFFB7C6E8,
          ),
          foregroundColor:
          Colors.white,
          disabledForegroundColor:
          Colors.white,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
        ),
        icon:
        _isCheckingIn
            ? const SizedBox(
          width:
          19,
          height:
          19,
          child:
          CircularProgressIndicator(
            strokeWidth:
            2,
            color:
            Colors.white,
          ),
        )
            : Icon(
          _alreadyCheckedIn
              ? Icons
              .check_circle_rounded
              : Icons
              .my_location_rounded,
          size:
          21,
        ),
        label:
        Text(
          _isCheckingIn
              ? 'Checking Location...'
              : _alreadyCheckedIn
              ? 'Attendance Recorded'
              : 'I’m Here',
          style:
          const TextStyle(
            fontFamily:
            'Poppins',
            fontSize:
            14,
            fontWeight:
            FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _InfoLine
    extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Row(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color:
          const Color(
            0xFF7392C4,
          ),
          size:
          18,
        ),
        const SizedBox(
          width:
          8,
        ),
        Expanded(
          child:
          Text(
            text,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              color:
              Color(
                0xFF52658F,
              ),
              fontSize:
              11,
              height:
              1.4,
              fontWeight:
              FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
