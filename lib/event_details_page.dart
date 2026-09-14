import 'dart:async';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import 'database/database_link.dart';
import 'event_model.dart';
import 'event_check_in_page.dart';
import 'event_rating_page.dart';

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
  bool _openingCheckIn = false;
  bool _showCheckInFromNotification = false;

  Timer? _checkInVisibilityTimer;

  Duration? _selectedReminderBefore;

  // ============================================================
  // EVENT REVIEWS
  // ============================================================

  bool _reviewsLoading = false;
  bool _reviewSaving = false;
  String? _reviewError;

  List<_KyEventReviewItem> _reviews = [];
  _KyEventReviewItem? _myReview;

  KyEventModel get event => widget.event;

  DateTime? _effectiveEventStart() {
    // Reminder time must match the date/time shown to the user on screen.
    // Use the displayed event date/time first. Supabase start_at remains
    // available as a fallback when display text cannot be parsed.
    final DateTime? displayedStart =
    _parseEventStart();

    final DateTime? databaseStart =
    event.startAt?.toLocal();

    if (displayedStart != null &&
        databaseStart != null) {
      final Duration difference =
      displayedStart.difference(
        databaseStart,
      ).abs();

      if (difference.inMinutes >= 1) {
        debugPrint(
          'EVENT TIME MISMATCH: '
              'display=$displayedStart | '
              'database=$databaseStart | '
              'event=${event.id}',
        );
      }
    }

    return displayedStart ??
        databaseStart;
  }

  @override
  void initState() {
    super.initState();

    _loadWishlistState();

    if (event.reviewable) {
      _loadEventReviews();
    }

    _updateCheckInVisibility();

    // Keep the Event Details page updated when the event start time
    // arrives while the user is still on this page.
    _checkInVisibilityTimer =
        Timer.periodic(
          const Duration(seconds: 5),
              (_) => _updateCheckInVisibility(),
        );
  }

  @override
  void dispose() {
    _checkInVisibilityTimer?.cancel();
    super.dispose();
  }

  void _updateCheckInVisibility() {
    if (!mounted) {
      return;
    }

    final DateTime? start =
    _effectiveEventStart();

    if (start == null) {
      if (_showCheckInFromNotification) {
        setState(() {
          _showCheckInFromNotification = false;
        });
      }
      return;
    }

    final DateTime end =
        event.endAt?.toLocal() ??
            start.add(
              _parseEventDuration(),
            );

    final DateTime now =
    DateTime.now();

    // Keep the button hidden before the user has added a reminder.
    // Once the reminder exists, show the blue "I'm Here" button from
    // event start until 60 minutes after the event ends.
    final bool shouldShow =
        reminderAdded &&
            !now.isBefore(start) &&
            !now.isAfter(
              end.add(
                const Duration(hours: 1),
              ),
            );

    if (shouldShow !=
        _showCheckInFromNotification) {
      setState(() {
        _showCheckInFromNotification =
            shouldShow;
      });
    }
  }

  // ============================================================
  // WISHLIST
  // ============================================================

  Future<void> _loadWishlistState() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return;
    }

    try {
      final List<dynamic> response =
      await DatabaseLink.client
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
        DatabaseLink.client.auth.currentUser;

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
        await DatabaseLink.client
            .from('event_wishlist')
            .delete()
            .eq('user_id', user.id)
            .eq('event_id', event.id);
      } else {
        await DatabaseLink.client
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
  // EVENT REVIEWS
  // ============================================================

  Future<void> _loadEventReviews() async {
    if (!event.reviewable) {
      return;
    }

    if (mounted) {
      setState(() {
        _reviewsLoading = true;
        _reviewError = null;
      });
    }

    try {
      final List<dynamic> rawReviews =
      await DatabaseLink.client
          .from('event_reviews')
          .select(
        'id, event_id, user_id, rating, comment, created_at, updated_at',
      )
          .eq('event_id', event.id)
          .order(
        'created_at',
        ascending: false,
      );

      final List<Map<String, dynamic>> reviewRows =
      rawReviews
          .whereType<Map>()
          .map(
            (row) =>
        Map<String, dynamic>.from(row),
      )
          .toList();

      final Set<String> userIds =
      reviewRows
          .map(
            (row) =>
        row['user_id']?.toString() ?? '',
      )
          .where(
            (id) => id.isNotEmpty,
      )
          .toSet();

      final Map<String, String> userNames = {};

      if (userIds.isNotEmpty) {
        final List<dynamic> rawProfiles =
        await DatabaseLink.client
            .from('profiles')
            .select('id, full_name')
            .inFilter(
          'id',
          userIds.toList(),
        );

        for (final dynamic rawProfile
        in rawProfiles) {
          if (rawProfile is! Map) {
            continue;
          }

          final Map<String, dynamic> profile =
          Map<String, dynamic>.from(
            rawProfile,
          );

          final String id =
              profile['id']
                  ?.toString() ??
                  '';

          final String fullName =
              profile['full_name']
                  ?.toString()
                  .trim() ??
                  '';

          if (id.isNotEmpty) {
            userNames[id] =
            fullName.isEmpty
                ? 'Malaysia Go User'
                : fullName;
          }
        }
      }

      final List<_KyEventReviewItem> loaded =
      reviewRows
          .map(
            (row) {
          final String userId =
              row['user_id']
                  ?.toString() ??
                  '';

          return _KyEventReviewItem(
            id:
            row['id']
                ?.toString() ??
                '',
            eventId:
            row['event_id']
                ?.toString() ??
                '',
            userId:
            userId,
            fullName:
            userNames[userId] ??
                'Malaysia Go User',
            rating:
            (row['rating'] as num?)
                ?.toInt() ??
                0,
            comment:
            row['comment']
                ?.toString()
                .trim() ??
                '',
            createdAt:
            DateTime.tryParse(
              row['created_at']
                  ?.toString() ??
                  '',
            )?.toLocal(),
          );
        },
      )
          .toList();

      final String? currentUserId =
          DatabaseLink
              .client
              .auth
              .currentUser
              ?.id;

      _KyEventReviewItem? ownReview;

      if (currentUserId != null) {
        for (final _KyEventReviewItem item
        in loaded) {
          if (item.userId == currentUserId) {
            ownReview = item;
            break;
          }
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _reviews = loaded;
        _myReview = ownReview;
        _reviewsLoading = false;
        _reviewError = null;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'LOAD EVENT REVIEWS ERROR: $e',
      );
      debugPrint(
        'LOAD EVENT REVIEWS STACK: $stackTrace',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _reviewsLoading = false;
        _reviewError =
        'Unable to load reviews right now.';
      });
    }
  }

  double get _averageRating {
    if (_reviews.isEmpty) {
      return 0;
    }

    final int total =
    _reviews.fold<int>(
      0,
          (
          sum,
          review,
          ) =>
      sum + review.rating,
    );

    return total /
        _reviews.length;
  }

  Future<void> _openEventRatingPage() async {
    final bool? reviewChanged =
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EventRatingPage(
          event: event,
        ),
      ),
    );

    // EventRatingPage returns true after a successful submit/update.
    // Refresh immediately so the new review is visible on this page.
    if (reviewChanged == true && mounted) {
      await _loadEventReviews();
    }
  }

  Future<void> _showWriteReviewDialog() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in to write a review.',
      );
      return;
    }

    int selectedRating =
        _myReview?.rating ?? 0;

    final TextEditingController commentController =
    TextEditingController(
      text:
      _myReview?.comment ?? '',
    );

    final bool? shouldSave =
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.58,
      ),
      builder: (
          dialogContext,
          ) {
        return StatefulBuilder(
          builder: (
              context,
              setDialogState,
              ) {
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
                width:
                double.infinity,
                constraints:
                const BoxConstraints(
                  maxWidth: 430,
                ),
                padding:
                const EdgeInsets.fromLTRB(
                  22,
                  22,
                  22,
                  20,
                ),
                decoration:
                BoxDecoration(
                  color:
                  Colors.white,
                  borderRadius:
                  BorderRadius.circular(
                    26,
                  ),
                  boxShadow:
                  const [
                    BoxShadow(
                      color:
                      Color(
                        0x30000000,
                      ),
                      blurRadius:
                      26,
                      offset:
                      Offset(
                        0,
                        12,
                      ),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize:
                  MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration:
                          const BoxDecoration(
                            color:
                            Color(
                              0xFFFFF3D8,
                            ),
                            shape:
                            BoxShape.circle,
                          ),
                          child:
                          const Icon(
                            Icons
                                .rate_review_rounded,
                            color:
                            Color(
                              0xFFF1A900,
                            ),
                            size: 22,
                          ),
                        ),
                        const SizedBox(
                          width: 11,
                        ),
                        Expanded(
                          child: Text(
                            _myReview == null
                                ? 'Write a Review'
                                : 'Edit Your Review',
                            style:
                            const TextStyle(
                              fontFamily:
                              'Poppins',
                              color:
                              navy,
                              fontSize:
                              18,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.pop(
                              dialogContext,
                              false,
                            );
                          },
                          icon:
                          const Icon(
                            Icons.close_rounded,
                          ),
                          color:
                          const Color(
                            0xFF7C8AA8,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    const Text(
                      'How was your experience?',
                      textAlign:
                      TextAlign.center,
                      style:
                      TextStyle(
                        fontFamily:
                        'Poppins',
                        color:
                        Color(
                          0xFF334979,
                        ),
                        fontSize:
                        12.5,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      children:
                      List.generate(
                        5,
                            (index) {
                          final int star =
                              index + 1;

                          final bool selected =
                              star <=
                                  selectedRating;

                          return IconButton(
                            onPressed: () {
                              setDialogState(
                                    () {
                                  selectedRating =
                                      star;
                                },
                              );
                            },
                            padding:
                            const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            constraints:
                            const BoxConstraints(),
                            icon:
                            Icon(
                              selected
                                  ? Icons.star_rounded
                                  : Icons
                                  .star_border_rounded,
                              color:
                              const Color(
                                0xFFFFB800,
                              ),
                              size: 36,
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(
                      height: 17,
                    ),

                    TextField(
                      controller:
                      commentController,
                      maxLength: 30,
                      maxLines: 3,
                      minLines: 2,
                      decoration:
                      InputDecoration(
                        hintText:
                        'Share a short comment...',
                        hintStyle:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          Color(
                            0xFFA0A9BC,
                          ),
                          fontSize:
                          11.5,
                        ),
                        filled: true,
                        fillColor:
                        const Color(
                          0xFFF7F9FD,
                        ),
                        counterStyle:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          fontSize:
                          9.5,
                          color:
                          Color(
                            0xFF8B96AD,
                          ),
                        ),
                        contentPadding:
                        const EdgeInsets.all(
                          14,
                        ),
                        border:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius.circular(
                            15,
                          ),
                          borderSide:
                          const BorderSide(
                            color:
                            Color(
                              0xFFE0E6F0,
                            ),
                          ),
                        ),
                        enabledBorder:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius.circular(
                            15,
                          ),
                          borderSide:
                          const BorderSide(
                            color:
                            Color(
                              0xFFE0E6F0,
                            ),
                          ),
                        ),
                        focusedBorder:
                        OutlineInputBorder(
                          borderRadius:
                          BorderRadius.circular(
                            15,
                          ),
                          borderSide:
                          const BorderSide(
                            color: blue,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    SizedBox(
                      width:
                      double.infinity,
                      height: 50,
                      child:
                      ElevatedButton(
                        onPressed:
                        selectedRating == 0
                            ? null
                            : () {
                          Navigator.pop(
                            dialogContext,
                            true,
                          );
                        },
                        style:
                        ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor:
                          blue,
                          disabledBackgroundColor:
                          const Color(
                            0xFFD4DDF2,
                          ),
                          foregroundColor:
                          Colors.white,
                          shape:
                          RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(
                              15,
                            ),
                          ),
                        ),
                        child:
                        Text(
                          _myReview == null
                              ? 'Submit Review'
                              : 'Save Changes',
                          style:
                          const TextStyle(
                            fontFamily:
                            'Poppins',
                            fontSize:
                            13,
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
      },
    );

    if (shouldSave != true) {
      commentController.dispose();
      return;
    }

    final String comment =
    commentController.text.trim();

    commentController.dispose();

    await _saveReview(
      rating: selectedRating,
      comment: comment,
    );
  }

  Future<void> _saveReview({
    required int rating,
    required String comment,
  }) async {
    if (_reviewSaving) {
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in to write a review.',
      );
      return;
    }

    setState(() {
      _reviewSaving = true;
    });

    try {
      await DatabaseLink.client
          .from('event_reviews')
          .upsert(
        {
          'event_id':
          event.id,
          'user_id':
          user.id,
          'rating':
          rating,
          'comment':
          comment.isEmpty
              ? null
              : comment,
          'updated_at':
          DateTime.now()
              .toUtc()
              .toIso8601String(),
        },
        onConflict:
        'event_id,user_id',
      );

      if (!mounted) {
        return;
      }

      await _loadEventReviews();

      if (!mounted) {
        return;
      }

      _showMessage(
        _myReview == null
            ? 'Review submitted.'
            : 'Review saved.',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'SAVE EVENT REVIEW ERROR: $e',
      );
      debugPrint(
        'SAVE EVENT REVIEW STACK: $stackTrace',
      );

      if (mounted) {
        _showMessage(
          'Unable to save your review right now.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _reviewSaving = false;
        });
      }
    }
  }

  Future<void> _showAllReviews() async {
    if (_reviews.isEmpty) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor:
      Colors.white,
      isScrollControlled:
      true,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top:
          Radius.circular(
            26,
          ),
        ),
      ),
      builder: (
          sheetContext,
          ) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (
                context,
                scrollController,
                ) {
              return Column(
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    margin:
                    const EdgeInsets.only(
                      top: 10,
                      bottom: 13,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFD6DBE7,
                      ),
                      borderRadius:
                      BorderRadius.circular(
                        99,
                      ),
                    ),
                  ),
                  Padding(
                    padding:
                    const EdgeInsets.fromLTRB(
                      20,
                      0,
                      12,
                      12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child:
                          Text(
                            'All Reviews (${_reviews.length})',
                            style:
                            const TextStyle(
                              fontFamily:
                              'Poppins',
                              color:
                              navy,
                              fontSize:
                              18,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                            );
                          },
                          icon:
                          const Icon(
                            Icons.close_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    color:
                    Color(
                      0xFFE7EBF3,
                    ),
                  ),
                  Expanded(
                    child:
                    ListView.separated(
                      controller:
                      scrollController,
                      padding:
                      const EdgeInsets.fromLTRB(
                        20,
                        16,
                        20,
                        24,
                      ),
                      itemCount:
                      _reviews.length,
                      separatorBuilder:
                          (
                          context,
                          index,
                          ) =>
                      const SizedBox(
                        height: 12,
                      ),
                      itemBuilder:
                          (
                          context,
                          index,
                          ) =>
                          _buildReviewCard(
                            _reviews[index],
                          ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildReviewsSection() {
    if (_reviewsLoading) {
      return Container(
        width:
        double.infinity,
        padding:
        const EdgeInsets.symmetric(
          vertical: 26,
        ),
        alignment:
        Alignment.center,
        child:
        const CircularProgressIndicator(
          strokeWidth: 2.4,
          color: blue,
        ),
      );
    }

    if (_reviewError != null) {
      return Container(
        width:
        double.infinity,
        padding:
        const EdgeInsets.all(
          16,
        ),
        decoration:
        BoxDecoration(
          color:
          const Color(
            0xFFFFF7F7,
          ),
          borderRadius:
          BorderRadius.circular(
            16,
          ),
          border:
          Border.all(
            color:
            const Color(
              0xFFFFD9D9,
            ),
          ),
        ),
        child: Column(
          children: [
            Text(
              _reviewError!,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                fontFamily:
                'Poppins',
                color:
                Color(
                  0xFFB63D3D,
                ),
                fontSize:
                11.5,
                fontWeight:
                FontWeight.w500,
              ),
            ),
            const SizedBox(
              height: 8,
            ),
            TextButton(
              onPressed:
              _loadEventReviews,
              child:
              const Text(
                'Try Again',
              ),
            ),
          ],
        ),
      );
    }

    final List<_KyEventReviewItem> preview =
    _reviews.take(3).toList();

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child:
              Text(
                'Reviews',
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  color:
                  navy,
                  fontSize:
                  15,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
            if (_reviews.isNotEmpty)
              Row(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color:
                    Color(
                      0xFFFFB800,
                    ),
                    size: 19,
                  ),
                  const SizedBox(
                    width: 4,
                  ),
                  Text(
                    _averageRating
                        .toStringAsFixed(1),
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      navy,
                      fontSize:
                      13,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                  const SizedBox(
                    width: 5,
                  ),
                  Text(
                    '(${_reviews.length})',
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      Color(
                        0xFF7C8AA8,
                      ),
                      fontSize:
                      10.5,
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),
                ],
              ),
          ],
        ),

        const SizedBox(
          height: 11,
        ),

        if (_reviews.isEmpty)
          Container(
            width:
            double.infinity,
            padding:
            const EdgeInsets.fromLTRB(
              16,
              20,
              16,
              20,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFF7F9FD,
              ),
              borderRadius:
              BorderRadius.circular(
                16,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFE3E8F2,
                ),
              ),
            ),
            child:
            const Column(
              children: [
                Icon(
                  Icons
                      .rate_review_outlined,
                  color:
                  Color(
                    0xFF8290AF,
                  ),
                  size: 27,
                ),
                SizedBox(
                  height: 8,
                ),
                Text(
                  'No reviews yet. Be the first to share your experience.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    color:
                    Color(
                      0xFF65769E,
                    ),
                    fontSize:
                    10.8,
                    height: 1.4,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else
          ...preview.map(
                (review) =>
                Padding(
                  padding:
                  const EdgeInsets.only(
                    bottom: 10,
                  ),
                  child:
                  _buildReviewCard(
                    review,
                  ),
                ),
          ),

        if (_reviews.length > 3) ...[
          const SizedBox(
            height: 1,
          ),
          SizedBox(
            width:
            double.infinity,
            child:
            OutlinedButton(
              onPressed:
              _showAllReviews,
              style:
              OutlinedButton.styleFrom(
                foregroundColor:
                blue,
                side:
                const BorderSide(
                  color:
                  Color(
                    0xFFC9D8FF,
                  ),
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
              ),
              child:
              Text(
                'Show All ${_reviews.length} Reviews',
                style:
                const TextStyle(
                  fontFamily:
                  'Poppins',
                  fontSize:
                  11.5,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ),
        ],

        const SizedBox(
          height: 10,
        ),

        _buildReviewActionButton(),
      ],
    );
  }

  Widget _buildReviewActionButton() {
    final bool isEditing =
        _myReview != null;

    final String title =
    _reviewSaving
        ? 'Saving...'
        : isEditing
        ? 'Edit Your Review'
        : 'Write a Review';

    final String subtitle =
    _reviewSaving
        ? 'Please wait while we save your review.'
        : isEditing
        ? 'Update your rating and comment, explorer.'
        : 'Share your experience with other explorers.';

    return SizedBox(
      width: double.infinity,
      height: 72,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _reviewSaving
              ? null
              : _openEventRatingPage,
          borderRadius:
          BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              color: _reviewSaving
                  ? const Color(0xFFEEDDA6)
                  : const Color(0xFFFFB800),
              borderRadius:
              BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFE5A800),
                width: 1.2,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const SizedBox(width: 8),

                SizedBox(
                  width: 64,
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/ky/tiger_tip_1.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Column(
                    mainAxisAlignment:
                    MainAxisAlignment.center,
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily:
                          'Poppins',
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w800,
                          color: Color(0xFF4B3500),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow:
                        TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily:
                          'Poppins',
                          fontSize: 10,
                          height: 1.25,
                          fontWeight:
                          FontWeight.w600,
                          color: Color(0xFF775700),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                if (_reviewSaving)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color:
                      Color(0xFF4B3500),
                    ),
                  )
                else
                  Icon(
                    isEditing
                        ? Icons.edit_rounded
                        : Icons.rate_review_rounded,
                    size: 21,
                    color: const Color(0xFF4B3500),
                  ),

                const SizedBox(width: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReviewCard(
      _KyEventReviewItem review,
      ) {
    final String initial =
    review.fullName
        .trim()
        .isEmpty
        ? '?'
        : review.fullName
        .trim()
        .substring(
      0,
      1,
    )
        .toUpperCase();

    return Container(
      width:
      double.infinity,
      padding:
      const EdgeInsets.all(
        13,
      ),
      decoration:
      BoxDecoration(
        color:
        const Color(
          0xFFF8FAFD,
        ),
        borderRadius:
        BorderRadius.circular(
          15,
        ),
        border:
        Border.all(
          color:
          const Color(
            0xFFE3E8F2,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment:
            Alignment.center,
            decoration:
            const BoxDecoration(
              color:
              Color(
                0xFFE9EFFF,
              ),
              shape:
              BoxShape.circle,
            ),
            child:
            Text(
              initial,
              style:
              const TextStyle(
                fontFamily:
                'Poppins',
                color:
                blue,
                fontSize:
                14,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(
            width: 10,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child:
                      Text(
                        review.fullName,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        const TextStyle(
                          fontFamily:
                          'Poppins',
                          color:
                          navy,
                          fontSize:
                          11.8,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                    ),
                    if (review.userId ==
                        DatabaseLink
                            .client
                            .auth
                            .currentUser
                            ?.id)
                      Container(
                        margin:
                        const EdgeInsets.only(
                          left: 6,
                        ),
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration:
                        BoxDecoration(
                          color:
                          const Color(
                            0xFFE9EFFF,
                          ),
                          borderRadius:
                          BorderRadius.circular(
                            99,
                          ),
                        ),
                        child:
                        const Text(
                          'You',
                          style:
                          TextStyle(
                            fontFamily:
                            'Poppins',
                            color:
                            blue,
                            fontSize:
                            8.5,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(
                  height: 3,
                ),

                Row(
                  children:
                  List.generate(
                    5,
                        (index) =>
                        Icon(
                          index <
                              review.rating
                              ? Icons
                              .star_rounded
                              : Icons
                              .star_border_rounded,
                          color:
                          const Color(
                            0xFFFFB800,
                          ),
                          size: 16,
                        ),
                  ),
                ),

                if (review.comment
                    .isNotEmpty) ...[
                  const SizedBox(
                    height: 5,
                  ),
                  Text(
                    review.comment,
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      Color(
                        0xFF4C5F87,
                      ),
                      fontSize:
                      10.5,
                      height: 1.4,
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

  // ============================================================
  // REMINDER + CALENDAR
  // ============================================================

  Future<void> _showReminderPicker() async {
    final DateTime? eventStart = _effectiveEventStart();

    if (eventStart == null) {
      _showMessage(
        'This event does not have a fixed date and time yet.',
      );
      return;
    }

    Duration? selected;

    final Duration? pickedReminder =
    await showModalBottomSheet<Duration>(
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
                    const SizedBox(height: 10),

                    const Text(
                      'Select one option to continue.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        color: Color(0xFF8794B2),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 10),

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
                        onPressed: selected == null
                            ? null
                            : () {
                          Navigator.pop(
                            sheetContext,
                            selected,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: blue,
                          disabledBackgroundColor:
                          const Color(0xFFD7E2FA),
                          foregroundColor: Colors.white,
                          disabledForegroundColor:
                          const Color(0xFF8FA3CF),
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

    if (!mounted || pickedReminder == null) {
      return;
    }

    // Let the bottom-sheet route finish disposing before
    // scheduling and showing the success dialog.
    await Future<void>.delayed(
      const Duration(milliseconds: 120),
    );

    if (!mounted) {
      return;
    }

    await _scheduleEventReminder(
      pickedReminder,
    );
  }

  Future<void> _scheduleEventReminder(
      Duration reminderBefore,
      ) async {
    final DateTime? eventStart = _effectiveEventStart();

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
        payload: event.id,
      );

      if (!mounted) return;

      setState(() {
        reminderAdded = true;
        _selectedReminderBefore = reminderBefore;
      });

      _updateCheckInVisibility();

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
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(
        alpha: 0.58,
      ),
      builder: (dialogContext) {
        final Size screen =
        MediaQuery.sizeOf(dialogContext);

        final double dialogWidth =
        (screen.width - 44).clamp(
          300.0,
          520.0,
        );

        return Dialog(
          backgroundColor:
          Colors.transparent,
          elevation: 0,
          insetPadding:
          const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints:
            BoxConstraints(
              maxWidth:
              dialogWidth,
            ),
            child: Container(
              width: double.infinity,
              padding:
              const EdgeInsets.fromLTRB(
                24,
                20,
                24,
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
                      0x26000000,
                    ),
                    blurRadius:
                    24,
                    offset:
                    Offset(
                      0,
                      12,
                    ),
                  ),
                ],
              ),
              child:
              Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  // Success artwork:
                  // green check + confetti + Malaysia Go tiger.
                  SizedBox(
                    width:
                    double.infinity,
                    height:
                    126,
                    child:
                    Image.asset(
                      'assets/images/ky/reminder_success.png',
                      fit:
                      BoxFit.contain,
                      errorBuilder:
                          (
                          context,
                          error,
                          stackTrace,
                          ) {
                        return const Row(
                          mainAxisAlignment:
                          MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 37,
                              backgroundColor:
                              Color(
                                0xFFDDF8E8,
                              ),
                              child: Icon(
                                Icons
                                    .check_rounded,
                                color:
                                Color(
                                  0xFF29C96F,
                                ),
                                size:
                                44,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  const SizedBox(
                    height: 4,
                  ),

                  const Text(
                    'Reminder Set',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      navy,
                      fontSize:
                      26,
                      height:
                      1.1,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),

                  const SizedBox(
                    height: 15,
                  ),

                  Text(
                    'Malaysia Go will notify you ${_reminderSentence(reminderBefore)}.',
                    textAlign:
                    TextAlign.center,
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      Color(
                        0xFF52658F,
                      ),
                      fontSize:
                      13.2,
                      height:
                      1.45,
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),

                  const SizedBox(
                    height: 18,
                  ),

                  Container(
                    width:
                    double.infinity,
                    height: 1,
                    color:
                    const Color(
                      0xFFE3E8F1,
                    ),
                  ),

                  const SizedBox(
                    height: 18,
                  ),

                  const Text(
                    'Would you also like to add this event to your phone calendar? '
                        'The event details will be filled in automatically.',
                    textAlign:
                    TextAlign.center,
                    style:
                    TextStyle(
                      fontFamily:
                      'Poppins',
                      color:
                      Color(
                        0xFF52658F,
                      ),
                      fontSize:
                      12.8,
                      height:
                      1.5,
                      fontWeight:
                      FontWeight.w500,
                    ),
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  Row(
                    children: [
                      Expanded(
                        child:
                        SizedBox(
                          height: 52,
                          child:
                          TextButton(
                            onPressed:
                                () {
                              Navigator.pop(
                                dialogContext,
                                false,
                              );
                            },
                            style:
                            TextButton.styleFrom(
                              foregroundColor:
                              const Color(
                                0xFF4E648F,
                              ),
                              backgroundColor:
                              const Color(
                                0xFFF0F4FA,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  24,
                                ),
                              ),
                            ),
                            child:
                            const Text(
                              'Not Now',
                              style:
                              TextStyle(
                                fontFamily:
                                'Poppins',
                                fontSize:
                                13,
                                fontWeight:
                                FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        width: 12,
                      ),

                      Expanded(
                        flex: 2,
                        child:
                        SizedBox(
                          height: 52,
                          child:
                          ElevatedButton.icon(
                            onPressed:
                                () {
                              Navigator.pop(
                                dialogContext,
                                true,
                              );
                            },
                            style:
                            ElevatedButton.styleFrom(
                              elevation:
                              0,
                              backgroundColor:
                              blue,
                              foregroundColor:
                              Colors.white,
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  24,
                                ),
                              ),
                            ),
                            icon:
                            const Icon(
                              Icons
                                  .calendar_month_rounded,
                              size: 20,
                            ),
                            label:
                            const Text(
                              'Add to Calendar',
                              maxLines: 1,
                              overflow:
                              TextOverflow.ellipsis,
                              style:
                              TextStyle(
                                fontFamily:
                                'Poppins',
                                fontSize:
                                12.5,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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
    final DateTime? start = _effectiveEventStart();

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
      return '${event.title} is starting now • Tap to check in when you arrive.';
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
  // EVENT CHECK-IN
  // ============================================================

  Future<void> _openEventCheckIn() async {
    if (!mounted || _openingCheckIn) {
      return;
    }

    setState(() {
      _openingCheckIn = true;
    });

    try {
      // Let any active button ripple / popup / route transition finish
      // before pushing the check-in page. This prevents overlapping
      // Navigator operations that can trigger framework lifecycle errors.
      await Future<void>.delayed(
        const Duration(milliseconds: 180),
      );

      if (!mounted) {
        return;
      }

      final NavigatorState navigator = Navigator.of(context);

      await navigator.push(
        MaterialPageRoute(
          builder: (_) => EventCheckInPage(
            event: event,
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('EVENT CHECK-IN NAV ERROR: $e');
      debugPrint('EVENT CHECK-IN NAV STACK: $stackTrace');

      if (mounted) {
        _showMessage(
          'Unable to open event check-in right now.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingCheckIn = false;
        });
      }
    }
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

                        if (_showCheckInFromNotification) ...[
                          const SizedBox(height: 12),

                          // =========================================
                          // EVENT CHECK-IN
                          // Only visible after opening this event
                          // from its reminder notification and once
                          // the event has started.
                          // =========================================

                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: _openingCheckIn
                                  ? null
                                  : () async {
                                await _openEventCheckIn();
                              },
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: blue,
                                disabledBackgroundColor:
                                const Color(0xFF9EB7F7),
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                  BorderRadius.circular(14),
                                ),
                              ),
                              icon: _openingCheckIn
                                  ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                                  : const Icon(
                                Icons.my_location_rounded,
                                size: 20,
                              ),
                              label: Text(
                                _openingCheckIn
                                    ? 'Opening Check-In...'
                                    : 'I\'m Here',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 7),

                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: Color(0xFF7C8AA8),
                              ),
                              SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'You can now check in at the event venue.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    color: Color(0xFF7C8AA8),
                                    fontSize: 9.8,
                                    height: 1.3,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 17),
                        ] else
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

                        if (event.reviewable) ...[
                          const SizedBox(height: 22),

                          // =========================================
                          // REVIEWS
                          // Only events with reviewable = true
                          // will display this section.
                          // =========================================
                          _buildReviewsSection(),

                          const SizedBox(height: 23),
                        ] else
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
// EVENT REVIEW ITEM
// =============================================================

class _KyEventReviewItem {
  final String id;
  final String eventId;
  final String userId;
  final String fullName;
  final int rating;
  final String comment;
  final DateTime? createdAt;

  const _KyEventReviewItem({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.fullName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });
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
