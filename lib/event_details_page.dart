import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'event_model.dart';

class KyEventDetailsPage extends StatefulWidget {
  final KyEventModel event;

  const KyEventDetailsPage({
    super.key,
    required this.event,
  });

  @override
  State<KyEventDetailsPage> createState() =>
      _KyEventDetailsPageState();
}

class _KyEventDetailsPageState extends State<KyEventDetailsPage> {
  static const Color blue = Color(0xFF1155F5);
  static const Color navy = Color(0xFF07156A);

  bool isLiked = false;
  bool reminderAdded = false;
  bool _wishlistBusy = false;

  Duration? _selectedReminderBefore;

  KyEventModel get event => widget.event;

  @override
  void initState() {
    super.initState();
    _loadWishlistState();
  }

  // ============================================================
  // WISHLIST
  // ============================================================

  Future<void> _loadWishlistState() async {
    final user =
        Supabase.instance.client.auth.currentUser;

    if (user == null) {
      return;
    }

    try {
      final List<dynamic> response =
          await Supabase.instance.client
              .from('event_wishlist')
              .select('event_id')
              .eq('user_id', user.id)
              .eq('event_id', event.id)
              .limit(1);

      if (!mounted) {
        return;
      }

      setState(() {
        isLiked = response.isNotEmpty;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'DETAIL WISHLIST LOAD ERROR: $e',
      );
      debugPrint(
        'DETAIL WISHLIST LOAD STACK: $stackTrace',
      );
    }
  }

  Future<void> _toggleWishlist() async {
    if (_wishlistBusy) {
      return;
    }

    final user =
        Supabase.instance.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in to use Wishlist.',
      );
      return;
    }

    final bool wasWishlisted =
        isLiked;

    setState(() {
      _wishlistBusy = true;
      isLiked = !wasWishlisted;
    });

    try {
      if (wasWishlisted) {
        await Supabase.instance.client
            .from('event_wishlist')
            .delete()
            .eq('user_id', user.id)
            .eq('event_id', event.id);
      } else {
        await Supabase.instance.client
            .from('event_wishlist')
            .upsert(
          {
            'user_id': user.id,
            'event_id': event.id,
          },
          onConflict: 'user_id,event_id',
        );
      }

      if (!mounted) {
        return;
      }

      _showMessage(
        wasWishlisted
            ? 'Removed from Wishlist.'
            : 'Added to Wishlist.',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'DETAIL WISHLIST TOGGLE ERROR: $e',
      );
      debugPrint(
        'DETAIL WISHLIST TOGGLE STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        isLiked = wasWishlisted;
      });

      _showMessage(
        'Unable to update Wishlist right now.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _wishlistBusy = false;
        });
      }
    }
  }


  // ============================================================
  // REMINDER + CALENDAR
  // ============================================================

  Future<void> _showReminderPicker() async {
    final DateTime? eventStart = event.startAt ?? _parseEventStart();

    if (eventStart == null) {
      _showMessage(
        'This event does not have a fixed date and time yet.',
      );
      return;
    }

    Duration selected =
        _selectedReminderBefore ?? const Duration(days: 1);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final options = <_KyReminderOption>[
              const _KyReminderOption(
                label: 'At time of event',
                before: Duration.zero,
                icon: Icons.notifications_active_outlined,
              ),
              const _KyReminderOption(
                label: '1 day before',
                before: Duration(days: 1),
                icon: Icons.today_outlined,
              ),
              const _KyReminderOption(
                label: '3 days before',
                before: Duration(days: 3),
                icon: Icons.date_range_outlined,
              ),
              const _KyReminderOption(
                label: '1 week before',
                before: Duration(days: 7),
                icon: Icons.calendar_view_week_outlined,
              ),
            ];

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD3D7E0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EFFF),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            color: blue,
                            size: 21,
                          ),
                        ),
                        SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Set Event Reminder',
                                style: TextStyle(
                                  color: navy,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'When should Malaysia Go remind you?',
                                style: TextStyle(
                                  color: Color(0xFF60709B),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ...options.map((option) {
                      final bool isSelected =
                          selected == option.before;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setSheetState(() {
                              selected = option.before;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFF0F5FF)
                                  : const Color(0xFFF9FAFD),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? blue
                                    : const Color(0xFFE3E8F3),
                                width: isSelected ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  option.icon,
                                  color: isSelected
                                      ? blue
                                      : const Color(0xFF65769E),
                                  size: 21,
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    option.label,
                                    style: TextStyle(
                                      color: navy,
                                      fontSize: 12.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected
                                        ? blue
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected
                                          ? blue
                                          : const Color(0xFFAAB4C9),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: isSelected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 8),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _scheduleEventReminder(selected);
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 20,
                        ),
                        label: const Text(
                          'Set Reminder',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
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
      },
    );
  }

  Future<void> _scheduleEventReminder(
    Duration reminderBefore,
  ) async {
    final DateTime? eventStart = event.startAt ?? _parseEventStart();

    if (eventStart == null) {
      _showMessage(
        'This event does not have a fixed date and time yet.',
      );
      return;
    }

    final DateTime reminderTime =
        eventStart.subtract(reminderBefore);

    if (!reminderTime.isAfter(DateTime.now())) {
      _showMessage(
        'That reminder time has already passed. Please choose a later reminder.',
      );
      return;
    }

    try {
      await _KyReminderService.initialize();

      final bool permissionGranted =
          await _KyReminderService.requestPermissions();

      if (!permissionGranted) {
        _showMessage(
          'Notification permission is needed to send this reminder.',
        );
        return;
      }

      await _KyReminderService.schedule(
        id: _notificationId(reminderTime),
        title: 'Event Reminder',
        body: _notificationBody(reminderBefore),
        scheduledDate: reminderTime,
        payload: event.title,
      );

      if (!mounted) return;

      setState(() {
        reminderAdded = true;
        _selectedReminderBefore = reminderBefore;
      });

      await _showReminderSuccessDialog(
        reminderBefore,
      );
    } catch (e, stackTrace) {
      debugPrint('REMINDER ERROR: $e');
      debugPrint('REMINDER STACK: $stackTrace');

      _showMessage(
        'Unable to schedule reminder: $e',
      );
    }
  }

  Future<void> _showReminderSuccessDialog(
    Duration reminderBefore,
  ) async {
    if (!mounted) return;

    final bool? addCalendar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: Color(0xFFE8F7ED),
                child: Icon(
                  Icons.check_rounded,
                  color: Color(0xFF1A9B50),
                  size: 21,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Reminder Set',
                  style: TextStyle(
                    color: navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Malaysia Go will notify you ${_reminderSentence(reminderBefore)}.\n\n'
            'Would you also like to add this event to your phone calendar? '
            'The event details will be filled in automatically.',
            style: const TextStyle(
              color: Color(0xFF334677),
              fontSize: 12,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Not Now'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: blue,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(
                Icons.calendar_month_outlined,
                size: 18,
              ),
              label: const Text('Add to Calendar'),
            ),
          ],
        );
      },
    );

    if (addCalendar == true) {
      await _addEventToCalendar(
        reminderBefore,
      );
    }
  }

  Future<void> _addEventToCalendar(
    Duration reminderBefore,
  ) async {
    final DateTime? start = event.startAt ?? _parseEventStart();

    if (start == null) {
      _showMessage(
        'This event does not have a fixed date and time yet.',
      );
      return;
    }

    final DateTime end =
        event.endAt ?? start.add(_parseEventDuration());

    try {
      final calendarEvent = Event(
        title: event.title,
        description: event.description,
        location: event.location,
        startDate: start,
        endDate: end,
        allDay: false,
        iosParams: IOSParams(
          reminder: reminderBefore,
        ),
      );

      final bool success =
          await Add2Calendar.addEvent2Cal(calendarEvent);

      if (!mounted) return;

      if (success) {
        _showMessage(
          'Calendar opened with the event details filled in. Review them and tap Save.',
        );
      }
    } catch (e) {
      _showMessage(
        'Unable to open your phone calendar.',
      );
    }
  }

  DateTime? _parseEventStart() {
    final String dateText = event.date.trim();
    final String timeText = event.time.trim().toUpperCase();

    final dateMatch = RegExp(
      r'^([A-Za-z]{3})\s+(\d{1,2}),\s*(\d{4})$',
    ).firstMatch(dateText);

    if (dateMatch == null) {
      return null;
    }

    const months = <String, int>{
      'JAN': 1,
      'FEB': 2,
      'MAR': 3,
      'APR': 4,
      'MAY': 5,
      'JUN': 6,
      'JUL': 7,
      'AUG': 8,
      'SEP': 9,
      'OCT': 10,
      'NOV': 11,
      'DEC': 12,
    };

    final int? month =
        months[dateMatch.group(1)!.toUpperCase()];

    final int? day =
        int.tryParse(dateMatch.group(2)!);

    final int? year =
        int.tryParse(dateMatch.group(3)!);

    if (month == null ||
        day == null ||
        year == null) {
      return null;
    }

    final timeMatch = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
    ).firstMatch(timeText);

    if (timeMatch == null) {
      return null;
    }

    int? hour =
        int.tryParse(timeMatch.group(1)!);

    final int? minute =
        int.tryParse(timeMatch.group(2)!);

    final String period =
        timeMatch.group(3)!;

    if (hour == null ||
        minute == null ||
        hour < 1 ||
        hour > 12 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    if (period == 'AM') {
      if (hour == 12) {
        hour = 0;
      }
    } else {
      if (hour != 12) {
        hour += 12;
      }
    }

    return DateTime(
      year,
      month,
      day,
      hour,
      minute,
    );
  }

  Duration _parseEventDuration() {
    final match = RegExp(
      r'(\d+(?:\.\d+)?)',
    ).firstMatch(event.duration);

    final double? hours = match == null
        ? null
        : double.tryParse(match.group(1)!);

    if (hours == null || hours <= 0) {
      return const Duration(hours: 2);
    }

    return Duration(
      minutes: (hours * 60).round(),
    );
  }

  int _notificationId(DateTime reminderTime) {
    final String raw =
        '${event.title}|${reminderTime.millisecondsSinceEpoch}';

    int hash = 0;

    for (final int codeUnit in raw.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7fffffff;
    }

    return hash;
  }

  String _notificationBody(
    Duration reminderBefore,
  ) {
    if (reminderBefore == Duration.zero) {
      return '${event.title} is starting now • ${event.location}';
    }

    if (reminderBefore.inDays == 1) {
      return '${event.title} starts tomorrow • ${event.location}';
    }

    if (reminderBefore.inDays == 3) {
      return '${event.title} starts in 3 days • ${event.location}';
    }

    if (reminderBefore.inDays == 7) {
      return '${event.title} starts in 1 week • ${event.location}';
    }

    return '${event.title} is coming up • ${event.location}';
  }

  String _reminderSentence(
    Duration reminderBefore,
  ) {
    if (reminderBefore == Duration.zero) {
      return 'at the event start time';
    }

    if (reminderBefore.inDays == 1) {
      return '1 day before the event';
    }

    if (reminderBefore.inDays == 3) {
      return '3 days before the event';
    }

    if (reminderBefore.inDays == 7) {
      return '1 week before the event';
    }

    return 'before the event';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }


  // ============================================================
  // SHARE EVENT
  // ============================================================

  Future<void> _shareEvent() async {
    final String mapsLink =
        'https://www.google.com/maps/search/?api=1'
        '&query=${event.latitude},${event.longitude}';

    final String shareText = '''
🐯 Malaysia Go

${event.title}

📅 ${event.date}
🕒 ${event.time}
📍 ${event.location}

${event.description}

View location:
$mapsLink
''';

    try {
      await SharePlus.instance.share(
        ShareParams(
          title: event.title,
          subject: event.title,
          text: shareText,
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('SHARE ERROR: $e');
      debugPrint('SHARE STACK: $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open sharing options.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // DIRECTION OPTIONS
  // ============================================================

  Future<void> _showDirectionsOptions() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              16,
              20,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Navigation App',
                  style: TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  event.location,
                  style: const TextStyle(
                    color: Color(0xFF60709B),
                    fontSize: 11.5,
                  ),
                ),

                const SizedBox(height: 14),

                // ===============================================
                // GOOGLE MAPS
                // ===============================================

                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(context);
                    _openGoogleMaps();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE1E8FA),
                      ),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EFFF),
                          child: Icon(
                            Icons.map_outlined,
                            color: blue,
                            size: 21,
                          ),
                        ),

                        SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'Google Maps',
                            style: TextStyle(
                              color: navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8290AF),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // ===============================================
                // WAZE
                // ===============================================

                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(context);
                    _openWaze();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE1E8FA),
                      ),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EFFF),
                          child: Icon(
                            Icons.navigation_rounded,
                            color: blue,
                            size: 21,
                          ),
                        ),

                        SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'Waze',
                            style: TextStyle(
                              color: navy,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8290AF),
                        ),
                      ],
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

  // ============================================================
  // GOOGLE MAPS
  // ============================================================

  Future<void> _openGoogleMaps() async {
    final double lat = event.latitude;
    final double lng = event.longitude;

    final Uri googleMapsApp = Uri.parse(
      'google.navigation:q=$lat,$lng',
    );

    final Uri googleMapsWeb = Uri.parse(
      'https://www.google.com/maps/dir/'
      '?api=1'
      '&destination=$lat,$lng'
      '&travelmode=driving',
    );

    if (await canLaunchUrl(googleMapsApp)) {
      await launchUrl(
        googleMapsApp,
        mode: LaunchMode.externalApplication,
      );
    } else {
      final bool opened = await launchUrl(
        googleMapsWeb,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to open Google Maps.',
            ),
          ),
        );
      }
    }
  }

  // ============================================================
  // WAZE
  // ============================================================

  Future<void> _openWaze() async {
    final double lat = event.latitude;
    final double lng = event.longitude;

    final Uri wazeApp = Uri.parse(
      'waze://?ll=$lat,$lng&navigate=yes',
    );

    final Uri wazeWeb = Uri.parse(
      'https://waze.com/ul'
      '?ll=$lat,$lng'
      '&navigate=yes',
    );

    if (await canLaunchUrl(wazeApp)) {
      await launchUrl(
        wazeApp,
        mode: LaunchMode.externalApplication,
      );
    } else {
      final bool opened = await launchUrl(
        wazeWeb,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to open Waze.',
            ),
          ),
        );
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);

    // 接近你参考图的照片高度
    final double heroHeight = screen.height * 0.34;

    return Scaffold(
      backgroundColor: Colors.white,

      body: CustomScrollView(
        physics: const ClampingScrollPhysics(),

        slivers: [
          // =====================================================
          // IMPORTANT
          //
          // PHOTO + WHITE CARD + TIGER
          // ALL INSIDE THE SAME STACK
          //
          // This prevents the tiger from being covered.
          // =====================================================

          SliverToBoxAdapter(
            child: Stack(
              clipBehavior: Clip.none,

              children: [
                // =================================================
                // 1. HERO PHOTO
                // =================================================

                SizedBox(
                  width: double.infinity,
                  height: heroHeight,

                  child: Stack(
                    fit: StackFit.expand,

                    children: [
                      // ===========================================
                      // EVENT PHOTO
                      // ===========================================

                      event.image.trim().isEmpty
                          ? Container(
                              color: const Color(0xFFEFF3FA),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.image_not_supported_outlined,
                                size: 48,
                                color: Color(0xFF8290AF),
                              ),
                            )
                          : Image.network(
                              event.image,
                              fit: BoxFit.cover,
                              loadingBuilder: (
                                context,
                                child,
                                loadingProgress,
                              ) {
                                if (loadingProgress == null) {
                                  return child;
                                }

                                double? progressValue;
                                final int? totalBytes =
                                    loadingProgress.expectedTotalBytes;

                                if (totalBytes != null && totalBytes > 0) {
                                  progressValue =
                                      loadingProgress.cumulativeBytesLoaded /
                                          totalBytes;
                                }

                                return Container(
                                  color: const Color(0xFFEFF3FA),
                                  alignment: Alignment.center,
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      value: progressValue,
                                      color: blue,
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (
                                context,
                                error,
                                stackTrace,
                              ) {
                                debugPrint(
                                  'EVENT DETAIL IMAGE ERROR: ${event.image}',
                                );
                                debugPrint(
                                  'EVENT DETAIL IMAGE DETAILS: $error',
                                );

                                return Container(
                                  color: const Color(0xFFEFF3FA),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.image_not_supported_outlined,
                                    size: 48,
                                    color: Color(0xFF8290AF),
                                  ),
                                );
                              },
                            ),

                      // ===========================================
                      // SMALL TOP GRADIENT
                      // ===========================================

                      Align(
                        alignment: Alignment.topCenter,

                        child: Container(
                          height: 95,

                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withOpacity(0.18),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ===========================================
                      // TOP BUTTONS
                      // ===========================================

                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            12,
                            7,
                            12,
                            0,
                          ),

                          child: Align(
                            alignment: Alignment.topCenter,

                            child: Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,

                              children: [
                                // BACK
                                _KyTopButton(
                                  icon: Icons
                                      .arrow_back_ios_new_rounded,

                                  onTap: () {
                                    Navigator.pop(context);
                                  },
                                ),

                                Row(
                                  children: [
                                    // HEART
                                    _KyTopButton(
                                      icon: isLiked
                                          ? Icons.favorite_rounded
                                          : Icons
                                              .favorite_border_rounded,

                                      iconColor:
                                          isLiked ? Colors.red : navy,

                                      onTap:
                                          _wishlistBusy
                                              ? () {}
                                              : _toggleWishlist,
                                    ),

                                    const SizedBox(width: 8),

                                    // SHARE
                                    _KyTopButton(
                                      icon: Icons.ios_share_rounded,
                                      onTap: _shareEvent,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // =================================================
                // 2. WHITE ROUNDED CONTENT CARD
                //
                // This paints AFTER the photo,
                // therefore it overlaps the bottom of photo.
                // =================================================

                Padding(
                  padding: EdgeInsets.only(
                    top: heroHeight - 18,
                  ),

                  child: Container(
                    width: double.infinity,

                    decoration: const BoxDecoration(
                      color: Colors.white,

                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),

                      boxShadow: [
                        BoxShadow(
                          color: Color(0x10000000),
                          blurRadius: 10,
                          offset: Offset(0, -2),
                        ),
                      ],
                    ),

                    padding: const EdgeInsets.fromLTRB(
                      20,
                      22,
                      20,
                      35,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        // =========================================
                        // TITLE + CATEGORY
                        // =========================================

                        SizedBox(
                          height: 112,

                          child: Stack(
                            clipBehavior: Clip.none,

                            children: [
                              // -----------------------------------
                              // TITLE
                              // -----------------------------------

                              Positioned(
                                left: 0,
                                top: 0,
                                right: 105,

                                child: Text(
                                  event.title,

                                  maxLines: 3,

                                  overflow:
                                      TextOverflow.ellipsis,

                                  style: const TextStyle(
                                    color: navy,

                                    fontSize: 22,

                                    height: 1.08,

                                    fontWeight:
                                        FontWeight.w800,
                                  ),
                                ),
                              ),

                              // -----------------------------------
                              // CATEGORY
                              // -----------------------------------

                              Positioned(
                                left: 0,
                                bottom: 4,

                                child: Container(
                                  constraints:
                                      const BoxConstraints(
                                    maxWidth: 220,
                                  ),

                                  padding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),

                                  decoration: BoxDecoration(
                                    color:
                                        const Color(0xFFE8EEFF),

                                    borderRadius:
                                        BorderRadius.circular(18),
                                  ),

                                  child: Row(
                                    mainAxisSize:
                                        MainAxisSize.min,

                                    children: [
                                      Icon(
                                        event.icon,
                                        size: 14,
                                        color: blue,
                                      ),

                                      const SizedBox(width: 5),

                                      Flexible(
                                        child: Text(
                                          event.category,

                                          maxLines: 1,

                                          overflow:
                                              TextOverflow.ellipsis,

                                          style: const TextStyle(
                                            color: blue,

                                            fontSize: 10.5,

                                            fontWeight:
                                                FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 6),

                        // =========================================
                        // DESCRIPTION
                        // =========================================

                        Text(
                          event.description,

                          style: const TextStyle(
                            color: Color(0xFF253878),

                            fontSize: 11.8,

                            height: 1.48,
                          ),
                        ),

                        const SizedBox(height: 17),

                        // =========================================
                        // EVENT INFO BOX
                        // =========================================

                        Container(
                          width: double.infinity,

                          padding: const EdgeInsets.fromLTRB(
                            14,
                            15,
                            14,
                            15,
                          ),

                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5FF),

                            borderRadius:
                                BorderRadius.circular(17),

                            border: Border.all(
                              color:
                                  const Color(0xFFD0DDFF),
                            ),
                          ),

                          child: Column(
                            children: [
                              _KyDetailRow(
                                icon: Icons
                                    .calendar_month_outlined,

                                title: 'When',

                                value:
                                    '${event.date} • ${event.time}',
                              ),

                              const SizedBox(height: 16),

                              _KyDetailRow(
                                icon:
                                    Icons.location_on_outlined,

                                title: 'Location',

                                value: event.location,
                              ),

                              const SizedBox(height: 16),

                              _KyDetailRow(
                                icon:
                                    Icons.access_time_rounded,

                                title: 'Duration',

                                value: event.duration,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 13),

                        // =========================================
                        // ADD REMINDER
                        // =========================================

                        SizedBox(
                          width: double.infinity,

                          height: 48,

                          child: OutlinedButton.icon(
                            onPressed: _showReminderPicker,

                            style:
                                OutlinedButton.styleFrom(
                              foregroundColor: blue,

                              side: const BorderSide(
                                color: blue,
                                width: 1.35,
                              ),

                              shape:
                                  RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(14),
                              ),
                            ),

                            icon: Icon(
                              reminderAdded
                                  ? Icons
                                      .notifications_active_rounded
                                  : Icons
                                      .notifications_none_rounded,

                              size: 20,
                            ),

                            label: Text(
                              reminderAdded
                                  ? 'Reminder Added'
                                  : 'Add Reminder',

                              style: const TextStyle(
                                fontSize: 12.5,

                                fontWeight:
                                    FontWeight.w600,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 17),

                        // =========================================
                        // EXPLORER TIP
                        // =========================================

                        Container(
                          width: double.infinity,

                          constraints:
                              const BoxConstraints(
                            minHeight: 108,
                          ),

                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFF4F7FF),

                            borderRadius:
                                BorderRadius.circular(17),

                            border: Border.all(
                              color:
                                  const Color(0xFFD4E0FF),
                            ),
                          ),

                          child: Stack(
                            clipBehavior: Clip.none,

                            children: [
                              // TIGER TIP
                              Positioned(
                                left: 2,
                                bottom: 0,

                                width: 92,
                                height: 102,

                                child: Image.asset(
                                  'assets/images/ky/tiger_tip_1.png',

                                  fit: BoxFit.contain,
                                ),
                              ),

                              // TIP CONTENT
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(
                                  96,
                                  13,
                                  12,
                                  13,
                                ),

                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,

                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons
                                              .lightbulb_outline_rounded,

                                          color:
                                              Color(0xFFFFA500),

                                          size: 17,
                                        ),

                                        SizedBox(width: 5),

                                        Text(
                                          'Explorer Tip',

                                          style: TextStyle(
                                            color: navy,

                                            fontSize: 12.5,

                                            fontWeight:
                                                FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 6),

                                    Text(
                                      event.tip,

                                      style:
                                          const TextStyle(
                                        color:
                                            Color(0xFF2D417C),

                                        fontSize: 10.2,

                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 19),

                        // =========================================
                        // ABOUT
                        // =========================================

                        const Text(
                          'About This Activity',

                          style: TextStyle(
                            color: navy,

                            fontSize: 15,

                            fontWeight:
                                FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 7),

                        Text(
                          event.about,

                          style: const TextStyle(
                            color: Color(0xFF2A3C75),

                            fontSize: 11.2,

                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 21),

                        // =========================================
                        // GET DIRECTIONS
                        // =========================================

                        SizedBox(
                          width: double.infinity,

                          height: 53,

                          child: ElevatedButton.icon(
                            onPressed:
                                _showDirectionsOptions,

                            style:
                                ElevatedButton.styleFrom(
                              elevation: 0,

                              backgroundColor: blue,

                              foregroundColor:
                                  Colors.white,

                              shape:
                                  RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(15),
                              ),
                            ),

                            icon: const Icon(
                              Icons.navigation_rounded,

                              size: 20,
                            ),

                            label: const Text(
                              'Get Directions',

                              style: TextStyle(
                                fontSize: 14,

                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),

                // =================================================
                // 3. TIGER
                //
                // IMPORTANT:
                // LAST child in the SAME Stack.
                //
                // It paints over BOTH:
                // - Event photo
                // - White rounded card
                //
                // It cannot be hidden by the photo anymore.
                // =================================================

                Positioned(
                  right: 10,

                  top: heroHeight - 92,

                  width: 120,

                  height: 130,

                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/ky/tiger_detail_1.png',

                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


// =============================================================
// REMINDER OPTION
// =============================================================

class _KyReminderOption {
  final String label;
  final Duration before;
  final IconData icon;

  const _KyReminderOption({
    required this.label,
    required this.before,
    required this.icon,
  });
}

// =============================================================
// LOCAL NOTIFICATION SERVICE
//
// This is initialized lazily when the user taps Add Reminder,
// so you do not need to modify main.dart just to test this page.
// =============================================================

class _KyReminderService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  // ============================================================
  // INITIALIZE
  // ============================================================

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz.initializeTimeZones();

    try {
      final TimezoneInfo current =
          await FlutterTimezone.getLocalTimezone();

      tz.setLocalLocation(
        tz.getLocation(current.identifier),
      );
    } catch (_) {
      // Malaysia fallback for development/testing.
      tz.setLocalLocation(
        tz.getLocation('Asia/Kuala_Lumpur'),
      );
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings settings =
        InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      settings: settings,
    );

    _initialized = true;
  }

  // ============================================================
  // REQUEST PERMISSION
  // ============================================================

  static Future<bool> requestPermissions() async {
    await initialize();

    bool granted = true;

    final AndroidFlutterLocalNotificationsPlugin? android =
        _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (android != null) {
      final bool? notificationPermission =
          await android.requestNotificationsPermission();

      if (notificationPermission == false) {
        granted = false;
      }
    }

    final IOSFlutterLocalNotificationsPlugin? ios =
        _notifications.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    if (ios != null) {
      final bool? iosPermission =
          await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      if (iosPermission == false) {
        granted = false;
      }
    }

    return granted;
  }

  // ============================================================
  // SCHEDULE NOTIFICATION
  // ============================================================

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    await initialize();

    final tz.TZDateTime zonedDate =
        tz.TZDateTime(
      tz.local,
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      scheduledDate.hour,
      scheduledDate.minute,
      scheduledDate.second,
    );

    const NotificationDetails details =
        NotificationDetails(
      android: AndroidNotificationDetails(
        'malaysia_go_event_reminders',
        'Event Reminders',
        channelDescription:
            'Notifications for saved Malaysia Go event reminders.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _notifications.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: zonedDate,
      notificationDetails: details,
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }
}

// =============================================================
// DETAIL ROW
// =============================================================

class _KyDetailRow extends StatelessWidget {
  final IconData icon;

  final String title;

  final String value;

  const _KyDetailRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        Container(
          width: 34,

          height: 34,

          alignment:
              Alignment.center,

          decoration:
              const BoxDecoration(
            color:
                Color(0xFFE0E9FF),

            shape:
                BoxShape.circle,
          ),

          child: Icon(
            icon,

            color:
                const Color(
              0xFF1155F5,
            ),

            size: 18,
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  color:
                      Color(0xFF102160),

                  fontSize: 10.2,

                  fontWeight:
                      FontWeight.w700,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                value,

                style: const TextStyle(
                  color:
                      Color(0xFF253979),

                  fontSize: 11.5,

                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================
// TOP CIRCLE BUTTON
// =============================================================

class _KyTopButton extends StatelessWidget {
  final IconData icon;

  final VoidCallback onTap;

  final Color iconColor;

  const _KyTopButton({
    required this.icon,
    required this.onTap,
    this.iconColor = const Color(
      0xFF07156A,
    ),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,

      elevation: 2,

      shadowColor:
          Colors.black.withOpacity(
        0.14,
      ),

      shape:
          const CircleBorder(),

      child: InkWell(
        onTap: onTap,

        customBorder:
            const CircleBorder(),

        child: SizedBox(
          width: 40,

          height: 40,

          child: Icon(
            icon,

            color: iconColor,

            size: 19,
          ),
        ),
      ),
    );
  }
}