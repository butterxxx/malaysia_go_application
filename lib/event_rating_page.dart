import 'package:flutter/material.dart';

import 'database/database_link.dart';
import 'event_model.dart';
import 'app_back_button.dart';

class EventRatingPage extends StatefulWidget {
  const EventRatingPage({
    super.key,
    required this.event,
  });

  final KyEventModel event;

  @override
  State<EventRatingPage> createState() =>
      _EventRatingPageState();
}

class _EventRatingPageState
    extends State<EventRatingPage> {
  static const Color _navy =
  Color(0xFF07156A);
  static const Color _blue =
  Color(0xFF1687F8);
  static const Color _lightBlue =
  Color(0xFFEAF4FF);
  static const Color _softText =
  Color(0xFF6D7FA5);
  static const Color _star =
  Color(0xFFFFB814);

  final TextEditingController
  _reviewController =
  TextEditingController();

  int _rating = 0;
  bool _isSubmitting = false;
  bool _isLoadingExistingReview = true;
  bool _hasExistingReview = false;

  KyEventModel get event => widget.event;

  @override
  void initState() {
    super.initState();

    _loadExistingReview();
  }

  // ============================================================
  // LOAD EXISTING REVIEW
  // If the current user already reviewed this event, opening this
  // page becomes an Edit Review flow automatically.
  // ============================================================

  Future<void> _loadExistingReview() async {
    final user = DatabaseLink.client.auth.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoadingExistingReview = false;
        });
      }
      return;
    }

    try {
      final dynamic row =
      await DatabaseLink.client
          .from('event_reviews')
          .select('rating, comment')
          .eq('event_id', event.id)
          .eq('user_id', user.id)
          .maybeSingle();

      if (!mounted) {
        return;
      }

      if (row is Map) {
        final Map<String, dynamic> review =
        Map<String, dynamic>.from(row);

        final int existingRating =
            (review['rating'] as num?)?.toInt() ?? 0;

        final String existingComment =
            review['comment']?.toString().trim() ?? '';

        setState(() {
          _rating = existingRating;

          _reviewController.value =
              TextEditingValue(
                text: existingComment,
                selection: TextSelection.collapsed(
                  offset: existingComment.length,
                ),
              );

          _hasExistingReview = true;
          _isLoadingExistingReview = false;
        });
      } else {
        setState(() {
          _isLoadingExistingReview = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('LOAD EXISTING EVENT REVIEW ERROR: $e');
      debugPrint('LOAD EXISTING EVENT REVIEW STACK: $stackTrace');

      if (mounted) {
        setState(() {
          _isLoadingExistingReview = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  int get _wordCount {
    final String text =
    _reviewController.text.trim();

    if (text.isEmpty) {
      return 0;
    }

    return text
        .split(RegExp(r'\s+'))
        .where(
          (word) => word.trim().isNotEmpty,
    )
        .length;
  }

  void _selectRating(int value) {
    setState(() {
      _rating = value;
    });
  }

  void _showMessage(
      String message, {
        bool error = false,
      }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          backgroundColor: error
              ? const Color(0xFFD64545)
              : _navy,
          content: Text(
            message,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
  }

  // ============================================================
  // REVIEW VALIDATION
  // ============================================================

  Future<bool> _validateReviewEligibility() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    // 1. User must be logged in.
    if (user == null) {
      _showMessage(
        'Please sign in before submitting a review.',
        error: true,
      );
      return false;
    }

    // 2. The event must still exist and still be reviewable.
    // Re-check Supabase instead of trusting only the page model,
    // because the admin may change the event while this page is open.
    try {
      final dynamic eventRow =
      await DatabaseLink.client
          .from('events')
          .select('id, reviewable')
          .eq('id', event.id)
          .maybeSingle();

      if (eventRow == null) {
        _showMessage(
          'This event is no longer available.',
          error: true,
        );
        return false;
      }

      final Map<String, dynamic> eventData =
      Map<String, dynamic>.from(
        eventRow as Map,
      );

      if (eventData['reviewable'] != true) {
        _showMessage(
          'Reviews are not available for this event.',
          error: true,
        );
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint(
        'REVIEW EVENT VALIDATION ERROR: $e',
      );
      debugPrint(
        'REVIEW EVENT VALIDATION STACK: $stackTrace',
      );

      _showMessage(
        'Unable to verify this event right now. Please try again.',
        error: true,
      );
      return false;
    }

    // 3. User must have a successful attendance/check-in record.
    // Your Event History already uses event_attendance with
    // status = successful, so review eligibility follows the same rule.
    try {
      final List<dynamic> attendanceRows =
      await DatabaseLink.client
          .from('event_attendance')
          .select('id')
          .eq('user_id', user.id)
          .eq('event_id', event.id)
          .eq('status', 'successful')
          .limit(1);

      if (attendanceRows.isEmpty) {
        _showMessage(
          'You can review this event only after a successful check-in.',
          error: true,
        );
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint(
        'REVIEW ATTENDANCE VALIDATION ERROR: $e',
      );
      debugPrint(
        'REVIEW ATTENDANCE VALIDATION STACK: $stackTrace',
      );

      _showMessage(
        'Unable to verify your event attendance right now.',
        error: true,
      );
      return false;
    }

    return true;
  }

  Future<void> _submitReview() async {
    if (_isSubmitting ||
        _isLoadingExistingReview) {
      return;
    }

    // ----------------------------------------------------------
    // LOCAL VALIDATION
    // ----------------------------------------------------------

    if (_rating < 1 ||
        _rating > 5) {
      _showMessage(
        'Please choose a star rating from 1 to 5.',
        error: true,
      );
      return;
    }

    if (_wordCount > 30) {
      _showMessage(
        'Your review can contain up to 30 words.',
        error: true,
      );
      return;
    }

    final String comment =
    _reviewController.text.trim();

    // Do not allow an apparently-empty comment made only from
    // line breaks/spaces to be stored as text.
    if (comment.isNotEmpty &&
        comment.replaceAll(
          RegExp(r'\s+'),
          '',
        ).isEmpty) {
      _showMessage(
        'Please enter a valid review comment.',
        error: true,
      );
      return;
    }

    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      _showMessage(
        'Please sign in before submitting a review.',
        error: true,
      );
      return;
    }

    // Lock the button before network validation so users cannot
    // submit twice while eligibility is being checked.
    setState(() {
      _isSubmitting = true;
    });

    try {
      final bool eligible =
      await _validateReviewEligibility();

      if (!eligible) {
        return;
      }

      await DatabaseLink.client
          .from('event_reviews')
          .upsert(
        {
          'event_id': event.id,
          'user_id': user.id,
          'rating': _rating,
          'comment':
          comment.isEmpty ? null : comment,
          'updated_at':
          DateTime.now()
              .toUtc()
              .toIso8601String(),
        },
        onConflict: 'event_id,user_id',
      );

      if (!mounted) {
        return;
      }

      await _showThankYouDialog();

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint(
        'EVENT REVIEW SUBMIT ERROR: $e',
      );

      _showMessage(
        'Unable to submit your review right now.',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // ============================================================
  // HOW RATING WORKS POPUP
  // ============================================================

  Future<void> _showHowRatingWorksDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(
        alpha: 0.55,
      ),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 30,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              24,
              20,
              24,
              20,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(
                32,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: 0.15,
                  ),
                  blurRadius: 28,
                  offset: const Offset(
                    0,
                    12,
                  ),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 210,
                  height: 165,
                  child: Image.asset(
                    'assets/images/ky/event_rating_popup_tiger.png',
                    fit: BoxFit.contain,
                    errorBuilder: (
                        _,
                        __,
                        ___,
                        ) {
                      return const SizedBox(
                        height: 165,
                      );
                    },
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                const Text(
                  'How Rating Works',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                const Text(
                  'Rate your visit from 1 to 5 stars and optionally share a short review up to 30 words.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                    color: _softText,
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(
                    0xFFDCE4EF,
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                const Text(
                  'You can submit now or come back later.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: _softText,
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(
                        dialogContext,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          999,
                        ),
                      ),
                    ),
                    child: const Text(
                      'Got It',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 10,
                ),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(
                        dialogContext,
                      );
                      Navigator.pop(
                        context,
                        false,
                      );
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(
                        0xFFEAF2FD,
                      ),
                      foregroundColor: _softText,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          999,
                        ),
                      ),
                    ),
                    child: const Text(
                      'Maybe Later',
                      style: TextStyle(
                        fontFamily: 'Poppins',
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
  }

  Future<void>
  _showThankYouDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.45,
      ),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          elevation: 0,
          child: Container(
            padding:
            const EdgeInsets.fromLTRB(
              24,
              28,
              24,
              22,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration:
                  const BoxDecoration(
                    color:
                    Color(0xFFEAF7EF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons
                        .check_circle_rounded,
                    color:
                    Color(0xFF20A451),
                    size: 40,
                  ),
                ),
                const SizedBox(
                  height: 16,
                ),
                const Text(
                  'Thank You!',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 23,
                    fontWeight:
                    FontWeight.w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(
                  height: 7,
                ),
                Text(
                  _hasExistingReview
                      ? 'Your review has been updated.'
                      : 'Your review has been submitted.',
                  textAlign:
                  TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    height: 1.4,
                    color: _softText,
                    fontWeight:
                    FontWeight.w500,
                  ),
                ),
                const SizedBox(
                  height: 18,
                ),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child:
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(
                        dialogContext,
                      );
                    },
                    style:
                    ElevatedButton
                        .styleFrom(
                      elevation: 0,
                      backgroundColor:
                      _blue,
                      foregroundColor:
                      Colors.white,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          17,
                        ),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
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

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFFDFEFF),
      body: Stack(
        children: [
          const Positioned.fill(
            child:
            _RatingBackground(),
          ),
          SafeArea(
            child:
            SingleChildScrollView(
              physics:
              const BouncingScrollPhysics(),
              padding:
              const EdgeInsets.only(
                bottom: 28,
              ),
              child: Column(
                children: [
                  _buildHeader(),
                  const SizedBox(
                    height: 8,
                  ),
                  Padding(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 16,
                    ),
                    child: Column(
                      children: [
                        _buildEventCard(),
                        const SizedBox(
                          height: 14,
                        ),
                        _buildRatingCard(),
                        const SizedBox(
                          height: 14,
                        ),
                        _buildReviewCard(),
                        const SizedBox(
                          height: 18,
                        ),
                        _buildSubmitButton(),
                        const SizedBox(
                          height: 7,
                        ),
                        TextButton(
                          onPressed:
                          _isSubmitting
                              ? null
                              : () {
                            Navigator
                                .pop(
                              context,
                              false,
                            );
                          },
                          child:
                          const Text(
                            'Maybe Later',
                            style:
                            TextStyle(
                              fontFamily:
                              'Poppins',
                              fontSize:
                              14,
                              fontWeight:
                              FontWeight
                                  .w700,
                              color:
                              _blue,
                            ),
                          ),
                        ),
                        const SizedBox(
                          height: 26,
                        ),
                      ],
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

  Widget _buildHeader() {
    return Container(
      color: const Color(0xFFFDFEFF),
      padding: const EdgeInsets.fromLTRB(
        AppBackButton.left,
        AppBackButton.top,
        18,
        18,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppBackButton(),
              const Spacer(),
              _CircleHeaderButton(
                icon:
                Icons.help_outline_rounded,
                onTap: () {
                  _showHowRatingWorksDialog();
                },
              ),
            ],
          ),
          const SizedBox(
            height: 18,
          ),
          Row(
            crossAxisAlignment:
            CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Text(
                  'Rate Your\nExperience',
                  style: TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 30,
                    height: 1.08,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    _navy,
                  ),
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              SizedBox(
                width: 86,
                height: 86,
                child: Image.asset(
                  'assets/images/ky/event_rating_tiger.png',
                  fit:
                  BoxFit.contain,
                  errorBuilder:
                      (_, __, ___) {
                    return const SizedBox
                        .shrink();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 8,
          ),
          const FittedBox(
            fit: BoxFit.scaleDown,
            alignment:
            Alignment.centerLeft,
            child: Text(
              'Small reviews make a big difference ♡',
              maxLines: 1,
              style: TextStyle(
                fontFamily:
                'Poppins',
                fontSize: 13,
                height: 1.3,
                fontWeight:
                FontWeight.w500,
                color:
                _softText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard() {
    return _WhiteCard(
      padding:
      const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius:
            BorderRadius.circular(
              16,
            ),
            child: SizedBox(
              width: 104,
              height: 104,
              child:
              _buildEventImage(),
            ),
          ),
          const SizedBox(
            width: 13,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Container(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFDDEEFF,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      999,
                    ),
                  ),
                  child: Text(
                    event.category
                        .trim()
                        .isEmpty
                        ? 'EVENT'
                        : event.category
                        .toUpperCase(),
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      fontFamily:
                      'Poppins',
                      fontSize: 8.5,
                      fontWeight:
                      FontWeight
                          .w800,
                      color:
                      Color(
                        0xFF1687F8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(
                  height: 7,
                ),
                Text(
                  event.title,
                  maxLines: 2,
                  overflow:
                  TextOverflow
                      .ellipsis,
                  style:
                  const TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 17,
                    height: 1.15,
                    fontWeight:
                    FontWeight
                        .w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(
                  height: 7,
                ),
                _SmallInfoRow(
                  icon: Icons
                      .location_on_rounded,
                  text:
                  event.location,
                ),
                const SizedBox(
                  height: 6,
                ),
                const _SmallInfoRow(
                  icon: Icons
                      .event_available_rounded,
                  text:
                  'You checked in earlier today',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventImage() {
    if (event.image.trim().isEmpty) {
      return Container(
        color:
        const Color(0xFFEAF1FB),
        alignment:
        Alignment.center,
        child: const Icon(
          Icons
              .image_not_supported_outlined,
          color:
          Color(0xFF7B8BAA),
          size: 34,
        ),
      );
    }

    return Image.network(
      event.image,
      fit: BoxFit.cover,
      errorBuilder:
          (_, __, ___) {
        return Container(
          color:
          const Color(0xFFEAF1FB),
          alignment:
          Alignment.center,
          child: const Icon(
            Icons
                .image_not_supported_outlined,
            color:
            Color(0xFF7B8BAA),
            size: 34,
          ),
        );
      },
    );
  }

  Widget _buildRatingCard() {
    return Align(
      alignment: Alignment.center,
      child: FractionallySizedBox(
        widthFactor: 0.92,
        child: _WhiteCard(
          padding:
          const EdgeInsets.fromLTRB(
            16,
            14,
            16,
            13,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Text(
                          'How was your visit?',
                          style:
                          TextStyle(
                            fontFamily:
                            'Poppins',
                            fontSize: 19.5,
                            height: 1.1,
                            fontWeight:
                            FontWeight
                                .w800,
                            color:
                            _navy,
                          ),
                        ),
                        SizedBox(
                          height: 7,
                        ),
                        Text(
                          'Tap a star to rate your experience.',
                          style:
                          TextStyle(
                            fontFamily:
                            'Poppins',
                            fontSize: 11.5,
                            color:
                            _softText,
                            fontWeight:
                            FontWeight
                                .w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height: 10,
              ),
              Row(
                children:
                List.generate(
                  5,
                      (index) {
                    final int value =
                        index + 1;
                    final bool active =
                        value <= _rating;

                    return Expanded(
                      child:
                      GestureDetector(
                        behavior:
                        HitTestBehavior
                            .opaque,
                        onTap: () =>
                            _selectRating(
                              value,
                            ),
                        child: Center(
                          child: Icon(
                            active
                                ? Icons
                                .star_rounded
                                : Icons
                                .star_border_rounded,
                            size: 36,
                            color: active
                                ? _star
                                : const Color(
                              0xFFC3CDDD,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(
                height: 8,
              ),
              const Center(
                child: Text(
                  'Your feedback helps other users decide whether to visit.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 10,
                    height: 1.4,
                    color:
                    _softText,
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

  Widget _buildReviewCard() {
    return _WhiteCard(
      padding:
      const EdgeInsets.fromLTRB(
        18,
        17,
        18,
        17,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _hasExistingReview
                      ? 'Edit your review'
                      : 'Write a short review',
                  style:
                  const TextStyle(
                    fontFamily:
                    'Poppins',
                    fontSize: 19,
                    fontWeight:
                    FontWeight
                        .w800,
                    color:
                    _navy,
                  ),
                ),
              ),
              Text(
                '$_wordCount / 30 words',
                style:
                TextStyle(
                  fontFamily:
                  'Poppins',
                  fontSize: 10.5,
                  fontWeight:
                  FontWeight
                      .w600,
                  color:
                  _wordCount > 30
                      ? const Color(
                    0xFFD64545,
                  )
                      : _softText,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 12,
          ),
          TextField(
            controller:
            _reviewController,
            minLines: 4,
            maxLines: 5,
            onChanged: (_) {
              setState(() {});
            },
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              fontSize: 12,
              height: 1.4,
              color: _navy,
            ),
            decoration:
            InputDecoration(
              hintText:
              'Share your thoughts in 30 words or less...',
              hintStyle:
              const TextStyle(
                fontFamily:
                'Poppins',
                fontSize: 12,
                color:
                Color(
                  0xFF9CAAC4,
                ),
              ),
              filled: true,
              fillColor:
              const Color(
                0xFFFBFDFF,
              ),
              contentPadding:
              const EdgeInsets
                  .all(
                15,
              ),
              enabledBorder:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  17,
                ),
                borderSide:
                const BorderSide(
                  color:
                  Color(
                    0xFFD7E1EF,
                  ),
                ),
              ),
              focusedBorder:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  17,
                ),
                borderSide:
                const BorderSide(
                  color:
                  _blue,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child:
      ElevatedButton(
        onPressed:
        (_isSubmitting || _isLoadingExistingReview)
            ? null
            : _submitReview,
        style:
        ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor:
          _blue,
          disabledBackgroundColor:
          const Color(
            0xFFAECFF5,
          ),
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
        child:
        (_isSubmitting || _isLoadingExistingReview)
            ? const SizedBox(
          width: 21,
          height: 21,
          child:
          CircularProgressIndicator(
            strokeWidth:
            2.2,
            color:
            Colors.white,
          ),
        )
            : Row(
          mainAxisAlignment:
          MainAxisAlignment
              .center,
          children: [
            Text(
              _hasExistingReview
                  ? 'Save Changes'
                  : 'Submit Review',
              style:
              const TextStyle(
                fontFamily:
                'Poppins',
                fontSize: 15,
                fontWeight:
                FontWeight
                    .w800,
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            const Icon(
              Icons
                  .arrow_forward_rounded,
              size: 23,
            ),
          ],
        ),
      ),
    );
  }
}

class _WhiteCard
    extends StatelessWidget {
  const _WhiteCard({
    required this.child,
    required this.padding,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color:
            const Color(
              0xFF6CAEFF,
            ).withValues(
              alpha: 0.12,
            ),
            blurRadius: 18,
            offset:
            const Offset(
              0,
              6,
            ),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SmallInfoRow
    extends StatelessWidget {
  const _SmallInfoRow({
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
          size: 17,
          color:
          const Color(
            0xFF6076A0,
          ),
        ),
        const SizedBox(
          width: 7,
        ),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow:
            TextOverflow.ellipsis,
            style:
            const TextStyle(
              fontFamily:
              'Poppins',
              fontSize: 10.5,
              height: 1.3,
              color:
              Color(
                0xFF60709B,
              ),
              fontWeight:
              FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleHeaderButton
    extends StatelessWidget {
  const _CircleHeaderButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.10,
            ),
            blurRadius: 12,
            offset: const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Material(
        color:
        Colors.transparent,
        shape:
        const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder:
          const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              color:
              const Color(
                0xFF07156A,
              ),
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

class _RatingBackground
    extends StatelessWidget {
  const _RatingBackground();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color:
              Color(0xFFFDFEFF),
            ),
          ),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.78,
              child: Image.asset(
                'assets/images/ky/event_rating_grass_left.png',
                width: 112,
                fit:
                BoxFit.contain,
                errorBuilder:
                    (_, __, ___) {
                  return const SizedBox
                      .shrink();
                },
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.78,
              child: Image.asset(
                'assets/images/ky/event_rating_grass_right.png',
                width: 112,
                fit:
                BoxFit.contain,
                errorBuilder:
                    (_, __, ___) {
                  return const SizedBox
                      .shrink();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
