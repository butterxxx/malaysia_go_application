import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  bool loading = true;
  bool joiningByCode = false;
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
        'Unable to join trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          joiningByCode = false;
        });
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
      decoration: BoxDecoration(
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
        border: Border.all(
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
      child: Column(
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
                  Icons.key_rounded,
                  color: blue,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Join with Trip Code',
                      style: TextStyle(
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
                      'Enter the code shared by the trip owner.',
                      style: TextStyle(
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
          TextField(
            controller:
            codeController,
            focusNode: codeFocus,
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
                    .confirmation_number_outlined,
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
              label: Text(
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
      ),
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
