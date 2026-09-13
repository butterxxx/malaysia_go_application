import 'package:flutter/material.dart';

import '../controllers/historical_timeline_controller.dart';

import '../models/heritage_place.dart';
import '../models/historical_place.dart';
import '../models/heritage_timeline_event.dart';

import '../services/heritage_place_service.dart';

import '../utils/ar_module_colors.dart';
import '../widgets/speech_bubble.dart';

import 'past_present_page.dart';

class HistoricalTimelinePage extends StatefulWidget {
  final HeritagePlace place;
  final HistoricalPlace historicalPlace;

  const HistoricalTimelinePage({
    super.key,
    required this.place,
    required this.historicalPlace,
  });

  @override
  State<HistoricalTimelinePage> createState() => _HistoricalTimelinePageState();
}

class _HistoricalTimelinePageState extends State<HistoricalTimelinePage> {
  // =========================================================
  // CONTROLLER
  // =========================================================

  late final HistoricalTimelineController _controller;

  // =========================================================
  // PLACE IMAGE SERVICE
  // =========================================================

  late final HeritagePlaceService _placeService;

  String? _placeImageUrl;

  // =========================================================
  // SCROLL CONTROLLERS
  // =========================================================

  final ScrollController _pageScrollController = ScrollController();

  final ScrollController _yearScrollController = ScrollController();

  // =========================================================
  // TIMELINE ITEM KEYS
  // =========================================================

  final Map<String, GlobalKey> _timelineItemKeys = {};

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _controller = HistoricalTimelineController();

    _placeService = HeritagePlaceService();

    _placeImageUrl = _placeService.getPlaceImageUrl(widget.place);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadTimeline(widget.historicalPlace.id);
    });
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _controller.dispose();

    _pageScrollController.dispose();

    _yearScrollController.dispose();

    super.dispose();
  }

  // =========================================================
  // SCROLL TO SELECTED TIMELINE EVENT
  // =========================================================

  Future<void> _scrollToTimelineEvent(HeritageTimelineEvent event) async {
    await Future.delayed(const Duration(milliseconds: 80));

    if (!mounted) {
      return;
    }

    final GlobalKey? key = _timelineItemKeys[event.id];

    if (key == null) {
      return;
    }

    final BuildContext? itemContext = key.currentContext;

    if (itemContext == null) {
      return;
    }

    await Scrollable.ensureVisible(
      itemContext,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
      alignment: 0.15,
    );
  }

  // =========================================================
  // SELECT TIMELINE EVENT
  // =========================================================

  Future<void> _selectTimelineEvent(
    HeritageTimelineEvent event, {
    bool scrollToEvent = true,
  }) async {
    _controller.selectEvent(event);

    if (scrollToEvent) {
      await _scrollToTimelineEvent(event);
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Scaffold(
          backgroundColor: ARModuleColors.pageBackground,
          body: SafeArea(
            child: SingleChildScrollView(
              controller: _pageScrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),

                  const SizedBox(height: 8),

                  _buildIntroduction(),

                  const SizedBox(height: 14),

                  _buildLandmarkSummaryCard(),

                  const SizedBox(height: 16),

                  _buildYearSelectionSection(),

                  const SizedBox(height: 18),

                  _buildTimelineSection(),

                  const SizedBox(height: 20),

                  _buildSelectedYearSection(),

                  const SizedBox(height: 18),

                  _buildComparisonSection(),
                ],
              ),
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
      children: [
        Material(
          color: ARModuleColors.white,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              Navigator.pop(context);
            },
            child: const SizedBox(
              width: 38,
              height: 38,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 17,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),
        ),

        const Expanded(
          child: Text(
            'Historical Timeline',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),
        ),

        const SizedBox(width: 38),
      ],
    );
  }

  // =========================================================
  // INTRODUCTION
  // =========================================================

  Widget _buildIntroduction() {
    return SizedBox(
      width: double.infinity,
      height: 100,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // =====================================================
          // SPEECH BUBBLE
          // =====================================================
          Positioned(
            left: 88,
            right: 0,
            top: 8,
            bottom: 0,
            child: SpeechBubble(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(
                  54,
                  12,
                  18,
                  18,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explore the past!',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'Discover the important moments '
                          'that shaped this landmark.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // =====================================================
          // TIGER
          // =====================================================
          Positioned(
            left: 0,
            bottom: -15,
            child: SizedBox(
              width: 110,
              height: 100,
              child: Image.asset(
                'assets/images/xt/tiger_wink.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomLeft,
                errorBuilder: (
                    context,
                    error,
                    stackTrace,
                    ) {
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LANDMARK SUMMARY
  // =========================================================

  Widget _buildLandmarkSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.8),
        boxShadow: const [
          BoxShadow(
            color: ARModuleColors.lightShadow,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCurrentLandmarkImage(),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.historicalPlace.heritageTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: ARModuleColors.titleBlue,
                  ),
                ),

                const SizedBox(height: 7),

                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: ARModuleColors.descriptionGrey,
                    ),

                    const SizedBox(width: 4),

                    Expanded(
                      child: Text(
                        _buildLocationText(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: ARModuleColors.descriptionGrey,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Text(
                  widget.historicalPlace.heritageDescription,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.2,
                    height: 1.35,
                    color: ARModuleColors.descriptionGrey,
                  ),
                ),

                const SizedBox(height: 11),

                if (widget.historicalPlace.builtYear != null)
                  _buildBuiltYearBadge(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _buildLocationText() {
    final List<String> location = [widget.place.city];

    final String? state = widget.place.state;

    if (state != null && state.trim().isNotEmpty) {
      location.add(state.trim());
    }

    return location.join(', ');
  }

  Widget _buildCurrentLandmarkImage() {
    if (_placeImageUrl == null || _placeImageUrl!.isEmpty) {
      return _buildImagePlaceholder(width: 120, height: 150);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(
        _placeImageUrl!,
        width: 120,
        height: 150,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _buildImagePlaceholder(width: 120, height: 150);
        },
      ),
    );
  }

  Widget _buildBuiltYearBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: ARModuleColors.paleBlueBackground,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            size: 12,
            color: ARModuleColors.indicatorBlue,
          ),

          const SizedBox(width: 5),

          Text(
            'Built in '
            '${widget.historicalPlace.builtYear}',
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: ARModuleColors.titleBlue,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // YEAR SELECTION
  // =========================================================

  Widget _buildYearSelectionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 17,
              color: ARModuleColors.indicatorBlue,
            ),

            SizedBox(width: 6),

            Text(
              'Choose a Historical Year',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (_controller.isLoading)
          _buildYearLoading()
        else if (!_controller.hasEvents)
          _buildNoYearAvailable()
        else
          SizedBox(
            height: 42,
            child: ListView.separated(
              controller: _yearScrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _controller.events.length,
              separatorBuilder: (context, index) {
                return const SizedBox(width: 8);
              },
              itemBuilder: (context, index) {
                final event = _controller.events[index];

                return _buildYearChip(event);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildYearChip(HeritageTimelineEvent event) {
    final bool selected = _controller.selectedEvent?.id == event.id;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        await _selectTimelineEvent(event, scrollToEvent: true);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? ARModuleColors.primaryBlue : ARModuleColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? ARModuleColors.primaryBlue
                : ARModuleColors.indicatorInactive,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: ARModuleColors.lightShadow,
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          '${event.eventYear}',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? ARModuleColors.white
                : ARModuleColors.indicatorBlue,
          ),
        ),
      ),
    );
  }

  Widget _buildYearLoading() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 4,
        separatorBuilder: (context, index) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          return Container(
            width: 62,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(18),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNoYearAvailable() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Historical timeline records '
        'are not available yet.',
        style: TextStyle(fontSize: 10.5, color: ARModuleColors.descriptionGrey),
      ),
    );
  }

  // =========================================================
  // TIMELINE SECTION
  // =========================================================

  Widget _buildTimelineSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.timeline_rounded,
              size: 18,
              color: ARModuleColors.indicatorBlue,
            ),

            SizedBox(width: 6),

            Text(
              'Timeline of Key Events',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (_controller.isLoading)
          _buildTimelineLoading()
        else if (_controller.errorMessage != null)
          _buildTimelineError()
        else if (!_controller.hasEvents)
          _buildTimelineEmpty()
        else
          Column(
            children: List.generate(_controller.events.length, (index) {
              final event = _controller.events[index];

              _timelineItemKeys.putIfAbsent(event.id, () => GlobalKey());

              final bool isLast = index == _controller.events.length - 1;

              return _buildTimelineItem(event, isLast: isLast);
            }),
          ),
      ],
    );
  }

  Widget _buildTimelineItem(
    HeritageTimelineEvent event, {
    required bool isLast,
  }) {
    final bool selected = _controller.selectedEvent?.id == event.id;

    final String? imageUrl = _controller.getImageUrl(event);

    final GlobalKey itemKey = _timelineItemKeys.putIfAbsent(
      event.id,
      () => GlobalKey(),
    );

    return Container(
      key: itemKey,
      child: InkWell(
        onTap: () async {
          await _selectTimelineEvent(event, scrollToEvent: true);
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 36,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: selected ? 15 : 11,
                      height: selected ? 15 : 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? ARModuleColors.primaryBlue
                            : ARModuleColors.white,
                        border: Border.all(
                          color: ARModuleColors.indicatorBlue,
                          width: selected ? 2.5 : 2,
                        ),
                        boxShadow: selected
                            ? const [
                                BoxShadow(
                                  color: ARModuleColors.lightShadow,
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                    ),

                    if (!isLast)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: selected ? 2.5 : 2,
                          color: selected
                              ? ARModuleColors.indicatorBlue
                              : ARModuleColors.indicatorInactive,
                        ),
                      ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: selected
                          ? ARModuleColors.paleBlueBackground
                          : ARModuleColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? ARModuleColors.primaryBlue
                            : ARModuleColors.indicatorInactive,
                        width: selected ? 1.6 : 0.7,
                      ),
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: ARModuleColors.lightShadow,
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${event.eventYear}',
                                style: TextStyle(
                                  fontSize: selected ? 11.5 : 11,
                                  fontWeight: FontWeight.w800,
                                  color: ARModuleColors.indicatorBlue,
                                ),
                              ),

                              const SizedBox(height: 4),

                              Text(
                                event.eventTitle,
                                style: TextStyle(
                                  fontSize: selected ? 11.5 : 11,
                                  fontWeight: FontWeight.w800,
                                  color: ARModuleColors.titleBlue,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                event.eventDescription,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  height: 1.35,
                                  color: ARModuleColors.descriptionGrey,
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (imageUrl != null) ...[
                          const SizedBox(width: 10),

                          ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Image.network(
                              imageUrl,
                              width: 88,
                              height: 76,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildImagePlaceholder(
                                  width: 88,
                                  height: 76,
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SELECTED YEAR DETAIL
  // =========================================================

  Widget _buildSelectedYearSection() {
    if (_controller.isLoading || _controller.selectedEvent == null) {
      return const SizedBox.shrink();
    }

    final HeritageTimelineEvent event = _controller.selectedEvent!;

    final String? imageUrl = _controller.getImageUrl(event);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Selected Historical Year',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ARModuleColors.titleBlue,
          ),
        ),

        const SizedBox(height: 10),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ARModuleColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ARModuleColors.indicatorInactive),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageUrl != null)
                GestureDetector(
                  onTap: () {
                    _showFullScreenImage(imageUrl, event);
                  },
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          imageUrl,
                          width: double.infinity,
                          height: 175,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildImagePlaceholder(
                              width: double.infinity,
                              height: 175,
                            );
                          },
                        ),
                      ),

                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.fullscreen_rounded,
                            size: 21,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                _buildImagePlaceholder(width: double.infinity, height: 175),

              const SizedBox(height: 12),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ARModuleColors.primaryBlue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${event.eventYear}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.white,
                      ),
                    ),
                  ),

                  const SizedBox(width: 9),

                  Expanded(
                    child: Text(
                      event.eventTitle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Text(
                event.eventDescription,
                style: const TextStyle(
                  fontSize: 10.5,
                  height: 1.45,
                  color: ARModuleColors.descriptionGrey,
                ),
              ),

              if (event.imageCaption != null &&
                  event.imageCaption!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.photo_outlined,
                      size: 14,
                      color: ARModuleColors.indicatorBlue,
                    ),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        event.imageCaption!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          height: 1.35,
                          fontStyle: FontStyle.italic,
                          color: ARModuleColors.mutedText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // FULL SCREEN IMAGE VIEWER
  // =========================================================

  void _showFullScreenImage(String imageUrl, HeritageTimelineEvent event) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) {
          return Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      boundaryMargin: const EdgeInsets.all(80),
                      child: Center(
                        child: Image.network(
                          imageUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                size: 52,
                                color: Colors.white70,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 14,
                    left: 14,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          Navigator.pop(context);
                        },
                        child: const SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 18,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.50),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            size: 16,
                            color: Colors.white,
                          ),

                          SizedBox(width: 5),

                          Text(
                            'Pinch to zoom',
                            style: TextStyle(fontSize: 10, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 18,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: ARModuleColors.primaryBlue,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${event.eventYear}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 9),

                              Expanded(
                                child: Text(
                                  event.eventTitle,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          if (event.imageCaption != null &&
                              event.imageCaption!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),

                            Text(
                              event.imageCaption!,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.35,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // COMPARISON SECTION
  // =========================================================

  Widget _buildComparisonSection() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(13, 8, 13, 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFAE8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 65,
                height: 58,
                child: Image.asset(
                  'assets/images/xt/'
                  'tiger_hold_magnifier_with_good.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const SizedBox.shrink();
                  },
                ),
              ),

              const SizedBox(width: 8),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Let\'s see how it changed!',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 3),

                    Text(
                      'Compare the historical view '
                      'with the landmark today.',
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PastPresentPage(
                    place: widget.place,
                    historicalPlace: widget.historicalPlace,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: ARModuleColors.primaryBlue,
              foregroundColor: ARModuleColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'View Past vs Present Comparison',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 7),
                Icon(Icons.arrow_forward_rounded, size: 17),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TIMELINE STATES
  // =========================================================

  Widget _buildTimelineLoading() {
    return Column(
      children: List.generate(3, (index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            width: double.infinity,
            height: 95,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildTimelineError() {
    return _buildMessageCard(
      icon: Icons.error_outline_rounded,
      title: 'Unable to load timeline',
      message: _controller.errorMessage ?? 'Please try again later.',
    );
  }

  Widget _buildTimelineEmpty() {
    return _buildMessageCard(
      icon: Icons.history_rounded,
      title: 'Timeline coming soon',
      message:
          'Historical events have not '
          'been added for this landmark yet.',
    );
  }

  Widget _buildMessageCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ARModuleColors.indicatorInactive),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: ARModuleColors.indicatorBlue),

          const SizedBox(height: 8),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              height: 1.35,
              color: ARModuleColors.descriptionGrey,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // IMAGE PLACEHOLDER
  // =========================================================

  Widget _buildImagePlaceholder({
    required double width,
    required double height,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ARModuleColors.cameraPlaceholder,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 30,
          color: ARModuleColors.iconBlue,
        ),
      ),
    );
  }
}