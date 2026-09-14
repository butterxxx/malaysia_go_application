


import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/trip_service.dart';
import 'ai_itinerary_page.dart';
import 'trip_invite_page.dart';

class UpcomingTripDetailPage extends StatefulWidget {
  final Map<String, dynamic> trip;
  final Map<String, dynamic> preferences;
  final List<Map<String, dynamic>> itinerary;

  final VoidCallback? onEditItinerary;
  final VoidCallback? onOpenOngoingTrip;

  const UpcomingTripDetailPage({
    super.key,
    required this.trip,
    required this.preferences,
    required this.itinerary,
    this.onEditItinerary,
    this.onOpenOngoingTrip,
  });

  @override
  State<UpcomingTripDetailPage> createState() =>
      _UpcomingTripDetailPageState();
}

class _UpcomingTripDetailPageState
    extends State<UpcomingTripDetailPage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);
  static const Color green = Color(0xFF32B85E);
  static const Color orange = Color(0xFFFFA000);
  static const Color textGrey = Color(0xFF74809D);

  final TripService tripService = TripService();
  final SupabaseClient supabase = Supabase.instance.client;

  late Map<String, dynamic> liveTrip;
  late List<Map<String, dynamic>> itinerary;
  late String status;

  bool busy = false;
  bool membersLoading = true;
  String? membersError;

  /// Includes the owner as the first row, followed by accepted members.
  List<Map<String, dynamic>> tripMembers = [];

  @override
  void initState() {
    super.initState();

    liveTrip =
    Map<String, dynamic>.from(widget.trip);

    status = (liveTrip['trip_status'] ??
        liveTrip['status'] ??
        'preparing')
        .toString()
        .trim()
        .toLowerCase();

    itinerary =
        _normalizeItinerary(widget.itinerary);

    _refreshItinerary();
    _refreshTripStateAndMembers();
  }

  // ============================================================
  // BASIC GETTERS
  // ============================================================

  String get tripId =>
      (liveTrip['id'] ??
          widget.trip['id'] ??
          '')
          .toString()
          .trim();

  String get currentUserId =>
      supabase.auth.currentUser?.id ?? '';

  String get ownerId =>
      (liveTrip['user_id'] ??
          widget.trip['user_id'] ??
          '')
          .toString()
          .trim();

  bool get isOwner =>
      ownerId.isNotEmpty &&
          ownerId == currentUserId;

  bool get isReady =>
      status == 'ready';

  bool get isOngoing =>
      status == 'ongoing';

  String get destination {
    final String value =
    (liveTrip['destination_city'] ??
        widget.trip['destination_city'] ??
        widget.trip['destination'] ??
        widget.preferences['destination'] ??
        '')
        .toString()
        .trim();

    return value.isNotEmpty
        ? value
        : 'Malaysia';
  }

  DateTime? get startDate {
    final raw =
        liveTrip['start_date'] ??
            widget.trip['start_date'] ??
            widget.preferences['start_date'];

    if (raw == null) {
      return null;
    }

    return DateTime.tryParse(
      raw.toString(),
    );
  }

  int get placeCount =>
      itinerary.fold<int>(
        0,
            (sum, day) {
          final stops = day['stops'];

          return sum +
              (stops is List
                  ? stops.length
                  : 0);
        },
      );

  bool get canStartToday {
    final start = startDate;

    if (start == null) {
      return true;
    }

    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final tripDay = DateTime(
      start.year,
      start.month,
      start.day,
    );

    return !today.isBefore(
      tripDay,
    );
  }

  int get acceptedMemberCount {
    return tripMembers.where(
          (member) {
        final String role =
        (member['role'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        return role != 'owner';
      },
    ).length;
  }

  int get totalParticipantCount =>
      tripMembers.length;

  int get readyParticipantCount =>
      tripMembers.where(
            (member) =>
        member['is_ready'] == true,
      ).length;

  bool get allParticipantsReady =>
      tripMembers.isNotEmpty &&
          tripMembers.every(
                (member) =>
            member['is_ready'] == true,
          );

  Map<String, dynamic>? get myMemberRow {
    for (final member in tripMembers) {
      if ((member['user_id'] ?? '')
          .toString()
          .trim() ==
          currentUserId) {
        return member;
      }
    }

    return null;
  }

  bool get amIReady =>
      myMemberRow?['is_ready'] == true;

  int get remainingReadyCount {
    final remaining =
        totalParticipantCount -
            readyParticipantCount;

    return remaining < 0
        ? 0
        : remaining;
  }

  // ============================================================
  // LOAD SAVED ITINERARY
  // ============================================================

  Future<void> _refreshItinerary() async {
    if (tripId.isEmpty) {
      return;
    }

    try {
      final saved =
      await tripService.loadItinerary(
        tripId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        itinerary =
            _normalizeItinerary(saved);
      });
    } catch (e) {
      debugPrint(
        '[UpcomingTripDetail] '
            'load itinerary error: $e',
      );
    }
  }

  // ============================================================
  // LOAD TRIP + ACCEPTED MEMBERS + READINESS
  // ============================================================

  Future<void> _refreshTripStateAndMembers() async {
    if (tripId.isEmpty) {
      if (!mounted) {
        return;
      }

      setState(() {
        membersLoading = false;
        tripMembers = [];
      });

      return;
    }

    if (mounted) {
      setState(() {
        membersLoading = true;
        membersError = null;
      });
    }

    try {
      final tripRow =
      Map<String, dynamic>.from(
        await supabase
            .from('trips')
            .select(
          'id, user_id, trip_name, '
              'destination_city, destination_state, '
              'start_date, end_date, trip_status, '
              'owner_is_ready, owner_ready_at',
        )
            .eq(
          'id',
          tripId,
        )
            .single(),
      );

      final List<dynamic> rawMemberships =
      await supabase
          .from('trip_members')
          .select(
        'user_id, role, is_ready, ready_at',
      )
          .eq(
        'trip_id',
        tripId,
      );

      final String loadedOwnerId =
      (tripRow['user_id'] ?? '')
          .toString()
          .trim();

      final memberships =
      rawMemberships
          .whereType<Map>()
          .map(
            (raw) =>
        Map<String, dynamic>.from(
          raw,
        ),
      )
          .toList();

      final Set<String> userIds = {
        if (loadedOwnerId.isNotEmpty)
          loadedOwnerId,
        for (final member in memberships)
          if ((member['user_id'] ?? '')
              .toString()
              .trim()
              .isNotEmpty)
            member['user_id']
                .toString()
                .trim(),
      };

      final Map<String,
          Map<String, dynamic>>
      profilesById = {};

      if (userIds.isNotEmpty) {
        try {
          final List<dynamic> profileRows =
          await supabase
              .from('profiles')
              .select(
            'id, full_name, avatar_url',
          )
              .inFilter(
            'id',
            userIds.toList(),
          );

          for (final raw
          in profileRows) {
            final profile =
            Map<String, dynamic>.from(
              raw as Map,
            );

            final String id =
            (profile['id'] ?? '')
                .toString()
                .trim();

            if (id.isNotEmpty) {
              profilesById[id] =
                  profile;
            }
          }
        } catch (e) {
          debugPrint(
            '[UpcomingTripDetail] '
                'profile lookup skipped: $e',
          );
        }
      }

      final result =
      <Map<String, dynamic>>[];

      if (loadedOwnerId.isNotEmpty) {
        final ownerProfile =
            profilesById[loadedOwnerId] ??
                <String, dynamic>{};

        result.add({
          'user_id': loadedOwnerId,
          'role': 'owner',
          'is_ready':
          tripRow['owner_is_ready'] ==
              true,
          'ready_at':
          tripRow['owner_ready_at'],
          'full_name':
          ownerProfile['full_name'],
          'avatar_url':
          ownerProfile['avatar_url'],
        });
      }

      for (final membership
      in memberships) {
        final String userId =
        (membership['user_id'] ?? '')
            .toString()
            .trim();

        if (userId.isEmpty ||
            userId == loadedOwnerId) {
          continue;
        }

        final profile =
            profilesById[userId] ??
                <String, dynamic>{};

        result.add({
          ...membership,
          'user_id': userId,
          'is_ready':
          membership['is_ready'] ==
              true,
          'full_name':
          profile['full_name'],
          'avatar_url':
          profile['avatar_url'],
        });
      }

      if (!mounted) {
        return;
      }

      setState(() {
        liveTrip = {
          ...liveTrip,
          ...tripRow,
        };

        status =
            (tripRow['trip_status'] ??
                status)
                .toString()
                .trim()
                .toLowerCase();

        tripMembers = result;
        membersLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        membersLoading = false;
        membersError = e.toString();
      });
    }
  }

  // ============================================================
  // READY / START RPC
  // ============================================================

  Future<void> _markMeReady() async {
    if (tripId.isEmpty ||
        currentUserId.isEmpty ||
        amIReady) {
      return;
    }

    setState(() {
      busy = true;
    });

    try {
      await supabase.rpc(
        'mark_my_trip_ready',
        params: {
          'p_trip_id': tripId,
        },
      );

      await _refreshTripStateAndMembers();

      if (!mounted) {
        return;
      }

      if (allParticipantsReady) {
        _message(
          'Everyone is ready! ✨',
        );
      } else {
        _message(
          'You are ready. Waiting for the others.',
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to mark ready: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> _startTrip() async {
    if (!isOwner ||
        tripId.isEmpty ||
        !allParticipantsReady ||
        !canStartToday) {
      return;
    }

    setState(() {
      busy = true;
    });

    try {
      await supabase.rpc(
        'start_trip_if_ready',
        params: {
          'p_trip_id': tripId,
        },
      );

      await _refreshTripStateAndMembers();

      if (!mounted) {
        return;
      }

      if (widget.onOpenOngoingTrip != null) {
        widget.onOpenOngoingTrip!.call();
      } else {
        Navigator.of(context).pop(
          true,
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to start trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  // ============================================================
  // INVITE
  // ============================================================

  Future<void> _openInvitePage() async {
    if (!isOwner ||
        tripId.isEmpty) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            TripInvitePage(
              tripId: tripId,
              destination: destination,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    await _refreshTripStateAndMembers();
  }

  // ============================================================
  // OWNER DELETE TRIP
  // ============================================================

  Future<void> _confirmDeleteTrip() async {
    if (!isOwner || tripId.isEmpty || busy) {
      return;
    }

    final String? reason =
    await _showDeleteReasonSheet();

    if (reason == null ||
        reason.trim().isEmpty ||
        !mounted) {
      return;
    }

    final bool? confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              22,
            ),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.redAccent,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Delete this trip?',
                  style: TextStyle(
                    color: navy,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'This trip will be removed from your Upcoming Trips. '
                'The itinerary will no longer appear in the app.',
            style: TextStyle(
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
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    true,
                  ),
              icon: const Icon(
                Icons.delete_outline_rounded,
              ),
              label: const Text(
                'Delete Trip',
              ),
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                Colors.redAccent,
                foregroundColor:
                Colors.white,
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
      busy = true;
    });

    try {
      // Soft delete keeps historical DB integrity while removing
      // the trip from normal Upcoming/Ongoing lists.
      await supabase.rpc(
        'soft_delete_trip',
        params: {
          'p_trip_id': tripId,
          'p_reason': reason.trim(),
        },
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Trip deleted.',
          ),
        ),
      );

      Navigator.of(context).pop(
        true,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _message(
        'Unable to delete trip: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<String?> _showDeleteReasonSheet() async {
    String? selected;

    const List<String> reasons = [
      'Created by mistake',
      'Duplicate trip',
      'Plans cancelled',
      'Travel dates changed',
      'No longer needed',
      'Other',
    ];

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor:
      Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (
              context,
              setSheetState,
              ) {
            return Container(
              padding:
              const EdgeInsets.fromLTRB(
                18,
                12,
                18,
                22,
              ),
              decoration:
              const BoxDecoration(
                color: Colors.white,
                borderRadius:
                BorderRadius.vertical(
                  top:
                  Radius.circular(
                    28,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration:
                      BoxDecoration(
                        color:
                        const Color(
                          0xFFD7DDEA,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 16,
                  ),
                  const Text(
                    'Why delete this trip?',
                    style: TextStyle(
                      color: navy,
                      fontSize: 20,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  const Text(
                    'Only the trip owner can delete it.',
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(
                    height: 12,
                  ),
                  ...reasons.map(
                        (reason) =>
                        RadioListTile<String>(
                          value: reason,
                          groupValue:
                          selected,
                          contentPadding:
                          EdgeInsets.zero,
                          dense: true,
                          activeColor: blue,
                          title: Text(
                            reason,
                            style:
                            const TextStyle(
                              color: navy,
                              fontSize: 13,
                              fontWeight:
                              FontWeight.w600,
                            ),
                          ),
                          onChanged:
                              (value) {
                            setSheetState(
                                  () {
                                selected =
                                    value;
                              },
                            );
                          },
                        ),
                  ),
                  const SizedBox(
                    height: 8,
                  ),
                  SizedBox(
                    width:
                    double.infinity,
                    height: 50,
                    child:
                    ElevatedButton.icon(
                      onPressed:
                      selected == null
                          ? null
                          : () =>
                          Navigator.pop(
                            sheetContext,
                            selected,
                          ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                      ),
                      label:
                      const Text(
                        'Continue',
                      ),
                      style:
                      ElevatedButton.styleFrom(
                        backgroundColor:
                        Colors.redAccent,
                        foregroundColor:
                        Colors.white,
                        disabledBackgroundColor:
                        const Color(
                          0xFFF1D8D8,
                        ),
                        shape:
                        RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(
                            18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
      const Color(0xFFFBFCFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        title: Text(
          '$destination Trip',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit') {
                await _openEditItinerary();
              } else if (value ==
                  'invite') {
                await _openInvitePage();
              } else if (value ==
                  'delete') {
                await _confirmDeleteTrip();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.edit_rounded,
                  ),
                  title:
                  Text('Edit Itinerary'),
                ),
              ),
              if (isOwner)
                const PopupMenuItem(
                  value: 'invite',
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.group_add_rounded,
                    ),
                    title:
                    Text('Invite Friends'),
                  ),
                ),
              if (isOwner)
                const PopupMenuDivider(),
              if (isOwner)
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                    ),
                    title: Text(
                      'Delete Trip',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            _refreshItinerary(),
            _refreshTripStateAndMembers(),
          ]);
        },
        child: ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            16,
            18,
            30,
          ),
          children: [
            _statusHero(),
            const SizedBox(height: 14),
            _quickActions(),
            const SizedBox(height: 14),
            _membersSection(),
            const SizedBox(height: 14),
            _readinessCard(),
            const SizedBox(height: 14),
            _checklist(),
            const SizedBox(height: 14),
            _itineraryPreview(),
            const SizedBox(height: 18),
            _bottomAction(),
          ],
        ),
      ),
    );
  }

  Widget _statusHero() {
    final bool everyoneReady =
        allParticipantsReady;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        boxShadow: [
          BoxShadow(
            color:
            Colors.black.withOpacity(
              .05,
            ),
            blurRadius: 14,
            offset:
            const Offset(
              0,
              6,
            ),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius:
        BorderRadius.circular(
          24,
        ),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 3.15,
              child:
              _tripPreparationImage(),
            ),

            if (everyoneReady)
              Positioned(
                right: 12,
                bottom: 12,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    Colors.white.withOpacity(
                      .95,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                        Colors.black.withOpacity(
                          .08,
                        ),
                        blurRadius: 8,
                        offset:
                        const Offset(
                          0,
                          2,
                        ),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize:
                    MainAxisSize.min,
                    children: [
                      Icon(
                        Icons
                            .verified_rounded,
                        color: green,
                        size: 15,
                      ),
                      SizedBox(
                        width: 5,
                      ),
                      Text(
                        'Everyone Ready',
                        style:
                        TextStyle(
                          color: green,
                          fontSize: 10,
                          fontWeight:
                          FontWeight
                              .w900,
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

  Widget _tripPreparationImage() {
    return Image.asset(
      'assets/images/trip_preparation.png',
      width: double.infinity,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      errorBuilder: (
          context,
          error,
          stackTrace,
          ) {
        // Fallback for projects where the image is directly under assets/.
        return Image.asset(
          'assets/trip_preparation.png',
          width: double.infinity,
          fit: BoxFit.cover,
          alignment:
          Alignment.center,
          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            // Do NOT fall back to the old Trip Preparation card.
            // This clearly tells us the asset path/pubspec is the issue.
            return Container(
              width: double.infinity,
              color:
              const Color(
                0xFFEAF5FF,
              ),
              alignment:
              Alignment.center,
              padding:
              const EdgeInsets.all(
                16,
              ),
              child: const Text(
                'trip_preparation.png asset not found',
                textAlign:
                TextAlign.center,
                style:
                TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _quickActions() {
    if (!isOwner) {
      return SizedBox(
        width: double.infinity,
        child: _actionCard(
          icon: Icons.edit_rounded,
          label: 'Edit Itinerary',
          onTap: () async {
            await _openEditItinerary();
          },
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: _actionCard(
            icon: Icons.edit_rounded,
            label: 'Edit Itinerary',
            onTap: () async {
              await _openEditItinerary();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _actionCard(
            icon:
            Icons.group_add_rounded,
            label: 'Invite Friends',
            onTap: tripId.isEmpty
                ? null
                : () async {
              await _openInvitePage();
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MEMBERS
  // ============================================================

  Widget _membersSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color:
          const Color(0xFFE7ECF4),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.groups_rounded,
                color: blue,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Trip Members',
                  style: TextStyle(
                    color: navy,
                    fontSize: 17,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
              if (!membersLoading)
                Text(
                  '$readyParticipantCount / '
                      '$totalParticipantCount ready',
                  style: const TextStyle(
                    color: textGrey,
                    fontSize: 11,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            acceptedMemberCount == 0
                ? 'No friends have joined yet. You can continue solo.'
                : '$acceptedMemberCount friend${acceptedMemberCount == 1 ? '' : 's'} joined this trip.',
            style: const TextStyle(
              color: textGrey,
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          if (membersLoading)
            const SizedBox(
              height: 62,
              child: Center(
                child:
                CircularProgressIndicator(
                  strokeWidth: 2.2,
                ),
              ),
            )
          else if (membersError != null)
            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.all(
                12,
              ),
              decoration: BoxDecoration(
                color:
                const Color(
                  0xFFFFF4F4,
                ),
                borderRadius:
                BorderRadius.circular(
                  14,
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'Unable to load trip members.',
                    style: TextStyle(
                      color: navy,
                      fontSize: 11.5,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  TextButton.icon(
                    onPressed:
                    _refreshTripStateAndMembers,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 17,
                    ),
                    label: const Text(
                      'Retry',
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(
              tripMembers.length,
                  (index) {
                return Padding(
                  padding:
                  EdgeInsets.only(
                    bottom:
                    index ==
                        tripMembers
                            .length -
                            1
                        ? 0
                        : 10,
                  ),
                  child: _memberRow(
                    tripMembers[index],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _memberRow(
      Map<String, dynamic> member,
      ) {
    final String userId =
    (member['user_id'] ?? '')
        .toString()
        .trim();

    final String role =
    (member['role'] ?? 'member')
        .toString()
        .trim()
        .toLowerCase();

    final bool owner =
        role == 'owner';

    final bool isMe =
        userId.isNotEmpty &&
            userId == currentUserId;

    final bool ready =
        member['is_ready'] == true;

    final String rawName =
    (member['full_name'] ?? '')
        .toString()
        .trim();

    final String name =
    rawName.isNotEmpty
        ? rawName
        : owner
        ? 'Trip Owner'
        : 'Trip Member';

    final String avatarUrl =
    (member['avatar_url'] ?? '')
        .toString()
        .trim();

    return Row(
      children: [
        _memberAvatar(
          name: name,
          avatarUrl: avatarUrl,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 5),
                    const Text(
                      '(You)',
                      style: TextStyle(
                        color: textGrey,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                owner
                    ? 'Trip owner'
                    : _prettyMemberRole(
                  role,
                ),
                style: TextStyle(
                  color: owner
                      ? blue
                      : textGrey,
                  fontSize: 10.5,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: ready
                ? const Color(
              0xFFEAF8EC,
            )
                : const Color(
              0xFFFFF6E8,
            ),
            borderRadius:
            BorderRadius.circular(
              12,
            ),
          ),
          child: Row(
            mainAxisSize:
            MainAxisSize.min,
            children: [
              Icon(
                ready
                    ? Icons
                    .check_circle_rounded
                    : Icons
                    .schedule_rounded,
                size: 13,
                color: ready
                    ? green
                    : orange,
              ),
              const SizedBox(width: 4),
              Text(
                ready
                    ? 'Ready'
                    : 'Not Ready',
                style: TextStyle(
                  color: ready
                      ? green
                      : orange,
                  fontSize: 9,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _memberAvatar({
    required String name,
    required String avatarUrl,
  }) {
    final String initial =
    name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : '?';

    if (avatarUrl.startsWith(
      'http://',
    ) ||
        avatarUrl.startsWith(
          'https://',
        )) {
      return ClipOval(
        child: Image.network(
          avatarUrl,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder:
              (_, __, ___) {
            return _memberAvatarFallback(
              initial,
            );
          },
        ),
      );
    }

    return _memberAvatarFallback(
      initial,
    );
  }

  Widget _memberAvatarFallback(
      String initial,
      ) {
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration:
      const BoxDecoration(
        color: Color(0xFFEAF2FF),
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: const TextStyle(
          color: blue,
          fontSize: 16,
          fontWeight:
          FontWeight.w900,
        ),
      ),
    );
  }

  String _prettyMemberRole(
      String role,
      ) {
    switch (role) {
      case 'editor':
        return 'Can edit trip';
      case 'viewer':
        return 'Can view trip';
      case 'member':
        return 'Trip member';
      default:
        if (role.isEmpty) {
          return 'Trip member';
        }

        return role
            .replaceAll('_', ' ')
            .split(' ')
            .where(
              (part) =>
          part.isNotEmpty,
        )
            .map(
              (part) =>
          '${part[0].toUpperCase()}'
              '${part.substring(1)}',
        )
            .join(' ');
    }
  }

  // ============================================================
  // READINESS CARD
  // ============================================================

  Widget _readinessCard() {
    if (membersLoading) {
      return const SizedBox.shrink();
    }

    final bool ready =
        allParticipantsReady;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ready
            ? const Color(0xFFF3FFF5)
            : const Color(0xFFFFFBF1),
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color: ready
              ? const Color(0xFFD5F0DA)
              : const Color(0xFFF1E3BC),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ready
                    ? Icons
                    .verified_rounded
                    : Icons
                    .groups_2_rounded,
                color:
                ready ? green : orange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ready
                      ? 'Everyone is ready'
                      : 'Ready check',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 16,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '$readyParticipantCount/'
                    '$totalParticipantCount',
                style: TextStyle(
                  color:
                  ready ? green : orange,
                  fontSize: 13,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ready
                ? 'All joined participants have confirmed they are ready.'
                : remainingReadyCount == 1
                ? '1 person still needs to mark ready.'
                : '$remainingReadyCount people still need to mark ready.',
            style: const TextStyle(
              color: textGrey,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (!amIReady) ...[
            const SizedBox(height: 13),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed:
                busy ? null : _markMeReady,
                icon: const Icon(
                  Icons
                      .check_circle_rounded,
                ),
                label:
                const Text("I'm Ready"),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor:
                  Colors.white,
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      18,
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
          ] else ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(
                  Icons
                      .check_circle_rounded,
                  color: green,
                  size: 18,
                ),
                SizedBox(width: 7),
                Text(
                  'You are ready',
                  style: TextStyle(
                    color: green,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // EDIT ITINERARY
  // ============================================================

  Future<void> _openEditItinerary() async {
    if (widget.onEditItinerary != null) {
      widget.onEditItinerary!.call();
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            AIItineraryPage(
              preferences:
              Map<String, dynamic>.from(
                widget.preferences,
              ),
              itinerary: itinerary
                  .map(
                    (day) =>
                Map<String, dynamic>.from(
                  day,
                ),
              )
                  .toList(),
              mode:
              AIItineraryPageMode
                  .editExisting,
              tripId: tripId,
            ),
      ),
    );

    if (!mounted) {
      return;
    }

    await Future.wait([
      _refreshItinerary(),
      _refreshTripStateAndMembers(),
    ]);
  }

  List<Map<String, dynamic>>
  _normalizeItinerary(
      List<Map<String, dynamic>> source,
      ) {
    return source.map(
          (rawDay) {
        final day =
        Map<String, dynamic>.from(
          rawDay,
        );

        final List<dynamic> rawStops =
        day['stops'] is List
            ? day['stops'] as List
            : const <dynamic>[];

        final normalizedStops =
        rawStops.map(
              (rawStop) {
            final stop = rawStop is Map
                ? Map<String, dynamic>.from(
              rawStop,
            )
                : <String, dynamic>{};

            final dynamic nested =
            stop['place'];

            if (nested is Map) {
              final place =
              Map<String, dynamic>.from(
                nested,
              );

              stop['place'] = place;

              const keys = [
                'name',
                'city',
                'state',
                'address',
                'latitude',
                'longitude',
                'image_url',
                'image_path',
                'rating',
                'entry_fee',
                'average_visit_minutes',
                'place_type',
                'is_food_destination',
                'food_role',
                'halal_status',
                'opening_hours_raw',
                'area_name',
                'planning_zone',
              ];

              for (final key in keys) {
                final current =
                stop[key];

                final bool empty =
                    current == null ||
                        current
                            .toString()
                            .trim()
                            .isEmpty;

                if (empty &&
                    place[key] != null) {
                  stop[key] =
                  place[key];
                }
              }

              if ((stop['place_id'] ==
                  null ||
                  stop['place_id']
                      .toString()
                      .trim()
                      .isEmpty) &&
                  place['id'] != null) {
                stop['place_id'] =
                place['id'];
              }

              if ((stop['place_name'] ==
                  null ||
                  stop['place_name']
                      .toString()
                      .trim()
                      .isEmpty) &&
                  place['name'] != null) {
                stop['place_name'] =
                place['name'];
              }
            }

            return stop;
          },
        ).toList();

        day['stops'] =
            normalizedStops;

        return day;
      },
    ).toList();
  }

  Widget _actionCard({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius:
      BorderRadius.circular(18),
      child: Container(
        padding:
        const EdgeInsets.symmetric(
          vertical: 16,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(18),
          border: Border.all(
            color:
            const Color(0xFFE6ECF5),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: blue,
              size: 23,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: navy,
                fontSize: 12,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _checklist() {
    final rows =
    <Map<String, dynamic>>[
      {
        'done': true,
        'label': 'Itinerary saved',
      },
      {
        'done': placeCount > 0,
        'label':
        '$placeCount places planned',
      },
      {
        'done':
        allParticipantsReady,
        'label':
        '$readyParticipantCount / '
            '$totalParticipantCount people ready',
      },
      {
        'done': isReady,
        'label':
        'Trip marked ready to start',
      },
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color:
          const Color(0xFFE7ECF4),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Text(
            'Ready Checklist',
            style: TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight:
              FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          ...rows.map(
                (row) {
              final bool done =
                  row['done'] == true;

              return Padding(
                padding:
                const EdgeInsets.symmetric(
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    Icon(
                      done
                          ? Icons
                          .check_circle_rounded
                          : Icons
                          .radio_button_unchecked_rounded,
                      color: done
                          ? green
                          : const Color(
                        0xFFB9C2D3,
                      ),
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        row['label']
                            .toString(),
                        style:
                        const TextStyle(
                          color: navy,
                          fontSize: 13,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _itineraryPreview() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(22),
        border: Border.all(
          color:
          const Color(0xFFE7ECF4),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.route_rounded,
                color: blue,
              ),
              SizedBox(width: 8),
              Text(
                'Trip Plan',
                style: TextStyle(
                  color: navy,
                  fontSize: 17,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(
            itinerary.length,
                (index) {
              final day =
              itinerary[index];

              final int stops =
              day['stops'] is List
                  ? (day['stops']
              as List)
                  .length
                  : 0;

              final String title =
              (day['custom_title'] ??
                  day['generated_title'] ??
                  day['title'] ??
                  'Day ${index + 1}')
                  .toString();

              return Padding(
                padding:
                const EdgeInsets.only(
                  bottom: 10,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor:
                      const Color(
                        0xFFEAF2FF,
                      ),
                      child: Text(
                        '${index + 1}',
                        style:
                        const TextStyle(
                          color: blue,
                          fontSize: 11,
                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow:
                        TextOverflow
                            .ellipsis,
                        style:
                        const TextStyle(
                          color: navy,
                          fontSize: 13,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '$stops places',
                      style:
                      const TextStyle(
                        color: textGrey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOTTOM ACTION
  // ============================================================

  Widget _bottomAction() {
    if (membersLoading) {
      return const SizedBox(
        height: 58,
        child: Center(
          child:
          CircularProgressIndicator(),
        ),
      );
    }

    // The current participant still needs to mark ready.
    if (!amIReady) {
      return SizedBox(
        height: 58,
        child: ElevatedButton.icon(
          onPressed:
          busy ? null : _markMeReady,
          icon: const Icon(
            Icons.check_circle_rounded,
          ),
          label:
          const Text("I'm Ready"),
          style:
          ElevatedButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                28,
              ),
            ),
            textStyle:
            const TextStyle(
              fontSize: 17,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ),
      );
    }

    // Waiting for other accepted members.
    if (!allParticipantsReady) {
      return Container(
        height: 58,
        padding:
        const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color:
          const Color(0xFFFFF8E8),
          borderRadius:
          BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(
              Icons
                  .hourglass_top_rounded,
              color: orange,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                remainingReadyCount == 1
                    ? 'Waiting for 1 person to get ready.'
                    : 'Waiting for $remainingReadyCount people to get ready.',
                style:
                const TextStyle(
                  color: navy,
                  fontSize: 12.5,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Everyone is ready, but only the owner starts the whole trip.
    if (!isOwner) {
      return Container(
        height: 58,
        padding:
        const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color:
          const Color(0xFFF0F5FF),
          borderRadius:
          BorderRadius.circular(20),
        ),
        child: const Row(
          children: [
            Icon(
              Icons
                  .verified_rounded,
              color: green,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Everyone is ready. Waiting for the trip owner to start the trip.',
                style: TextStyle(
                  color: navy,
                  fontSize: 12.5,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Owner + everyone ready. Date still matters.
    return Column(
      children: [
        if (!canStartToday)
          Container(
            margin:
            const EdgeInsets.only(
              bottom: 10,
            ),
            padding:
            const EdgeInsets.all(
              13,
            ),
            decoration: BoxDecoration(
              color:
              const Color(
                0xFFFFF8E8,
              ),
              borderRadius:
              BorderRadius.circular(
                16,
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  color: orange,
                ),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Everyone is ready. Start Trip becomes available on the trip start date.',
                    style: TextStyle(
                      color: navy,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(
          height: 58,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed:
            busy || !canStartToday
                ? null
                : _startTrip,
            icon: const Icon(
              Icons.play_arrow_rounded,
            ),
            label: Text(
              canStartToday
                  ? 'Start Trip'
                  : 'Waiting for Start Date',
            ),
            style:
            ElevatedButton.styleFrom(
              backgroundColor: blue,
              foregroundColor:
              Colors.white,
              disabledBackgroundColor:
              const Color(
                0xFFD8DFEA,
              ),
              disabledForegroundColor:
              Colors.white,
              shape:
              RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(
                  28,
                ),
              ),
              textStyle:
              const TextStyle(
                fontSize: 17,
                fontWeight:
                FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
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
}



