import 'package:flutter/material.dart';

import '../controllers/past_present_controller.dart';

import '../models/heritage_place.dart';
import '../models/historical_place.dart';
import '../models/heritage_timeline_event.dart';
import '../models/past_present_model.dart';

import '../services/heritage_place_service.dart';

import '../utils/ar_module_colors.dart';

class PastPresentPage extends StatefulWidget {
  final HeritagePlace place;
  final HistoricalPlace historicalPlace;

  const PastPresentPage({
    super.key,
    required this.place,
    required this.historicalPlace,
  });

  @override
  State<PastPresentPage> createState() => _PastPresentPageState();
}

class _PastPresentPageState extends State<PastPresentPage> {
  // =========================================================
  // CONTROLLER
  // =========================================================

  late final PastPresentController _controller;

  // =========================================================
  // PLACE IMAGE
  // =========================================================

  late final HeritagePlaceService _placeService;

  String? _placeImageUrl;

  // =========================================================
  // RESIZABLE COMPARISON AREA
  // =========================================================

  double _comparisonHeight = 380.0;

  static const double _minComparisonHeight = 280.0;
  static const double _maxComparisonHeight = 540.0;
  static const double _defaultComparisonHeight = 380.0;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _controller = PastPresentController();

    _placeService = HeritagePlaceService();

    _placeImageUrl = _placeService.getPlaceImageUrl(widget.place);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadComparison(widget.historicalPlace.id);
    });
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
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
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),

                  const SizedBox(height: 10),

                  _buildLandmarkSummary(),

                  const SizedBox(height: 18),

                  _buildHistoricalYearSection(),

                  const SizedBox(height: 15),

                  _buildComparisonContent(),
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
              width: 40,
              height: 40,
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
            'Past vs Present Comparison',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),
        ),

        const SizedBox(width: 40, height: 40),
      ],
    );
  }

  // =========================================================
  // LANDMARK SUMMARY
  // =========================================================

  Widget _buildLandmarkSummary() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 62, 12),
          decoration: BoxDecoration(
            color: ARModuleColors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
              width: 0.7,
            ),
            boxShadow: const [
              BoxShadow(
                color: ARModuleColors.lightShadow,
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              _buildPlaceThumbnail(),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.historicalPlace.heritageTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: ARModuleColors.descriptionGrey,
                        ),

                        const SizedBox(width: 4),

                        Expanded(
                          child: Text(
                            _locationText(),
                            style: const TextStyle(
                              fontSize: 9.8,
                              color: ARModuleColors.descriptionGrey,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF5D8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.account_balance_outlined,
                            size: 12,
                            color: Color(0xFFE6A400),
                          ),

                          SizedBox(width: 5),

                          Text(
                            'Heritage Landmark',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB57B00),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        Positioned(
          right: -5,
          top: -35,
          child: IgnorePointer(
            child: SizedBox(
              width: 85,
              height: 85,
              child: Image.asset(
                'assets/images/xt/'
                'tiger_hold_magnifier_yeah.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomRight,
                errorBuilder: (context, error, stackTrace) {
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceThumbnail() {
    if (_placeImageUrl == null || _placeImageUrl!.isEmpty) {
      return _imagePlaceholder(width: 92, height: 78);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        _placeImageUrl!,
        width: 92,
        height: 78,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _imagePlaceholder(width: 92, height: 78);
        },
      ),
    );
  }

  String _locationText() {
    final List<String> parts = [widget.place.city];

    if (widget.place.state != null && widget.place.state!.trim().isNotEmpty) {
      parts.add(widget.place.state!.trim());
    }

    return parts.join(', ');
  }

  // =========================================================
  // HISTORICAL YEAR
  // =========================================================

  Widget _buildHistoricalYearSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Historical Year',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: ARModuleColors.titleBlue,
          ),
        ),

        const SizedBox(height: 4),

        Container(
          width: 52,
          height: 2,
          decoration: BoxDecoration(
            color: ARModuleColors.warning,
            borderRadius: BorderRadius.circular(10),
          ),
        ),

        const SizedBox(height: 10),

        if (_controller.isLoading)
          _buildYearLoading()
        else if (_controller.historicalEvents.isEmpty)
          _buildNoHistoricalYears()
        else
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _controller.historicalEvents.length,
              separatorBuilder: (context, index) {
                return const SizedBox(width: 8);
              },
              itemBuilder: (context, index) {
                final event = _controller.historicalEvents[index];

                return _buildYearChip(event);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildYearChip(HeritageTimelineEvent event) {
    final bool selected = _controller.selectedHistoricalEvent?.id == event.id;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        _controller.selectHistoricalEvent(event);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? ARModuleColors.primaryBlue : ARModuleColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? ARModuleColors.primaryBlue
                : ARModuleColors.indicatorBlue,
            width: 1,
          ),
        ),
        child: Text(
          '${event.eventYear}',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: selected
                ? ARModuleColors.white
                : ARModuleColors.indicatorBlue,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // COMPARISON CONTENT
  // =========================================================

  Widget _buildComparisonContent() {
    if (_controller.isLoading) {
      return _buildLoadingState();
    }

    if (_controller.errorMessage != null) {
      return _buildMessageState(
        icon: Icons.error_outline_rounded,
        title: 'Unable to load comparison',
        message: _controller.errorMessage!,
      );
    }

    if (!_controller.hasComparisonData) {
      return _buildMessageState(
        icon: Icons.compare_arrows_rounded,
        title: 'Comparison unavailable',
        message: 'Past and present images are not available yet.',
      );
    }

    return Column(
      children: [
        _buildComparisonSlider(),

        const SizedBox(height: 7),

        _buildResizeHandle(),

        const SizedBox(height: 5),

        _buildDragHint(),

        const SizedBox(height: 16),

        _buildChangesThroughTime(),

        const SizedBox(height: 15),

        _buildTigerTip(),

        const SizedBox(height: 12),

        _buildTimelineButton(),
      ],
    );
  }

  // =========================================================
  // COMPARISON SLIDER
  // =========================================================

  Widget _buildComparisonSlider() {
    final HeritageTimelineEvent pastEvent =
        _controller.selectedHistoricalEvent!;

    final HeritageTimelineEvent presentEvent = _controller.presentEvent!;

    final String? pastImageUrl = _controller.getImageUrl(pastEvent);

    final String? presentImageUrl = _controller.getImageUrl(presentEvent);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      width: double.infinity,
      height: _comparisonHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;

          final double handleX = width * _controller.sliderPosition;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,

            onTapDown: (details) {
              _updateSliderFromPosition(details.localPosition.dx, width);
            },

            onHorizontalDragStart: (details) {
              _updateSliderFromPosition(details.localPosition.dx, width);
            },

            onHorizontalDragUpdate: (details) {
              _updateSliderFromPosition(details.localPosition.dx, width);
            },

            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // ==========================================
                  // PRESENT IMAGE
                  // ==========================================

                  _comparisonImage(presentImageUrl, presentEvent),

                  // ==========================================
                  // PAST IMAGE
                  // ==========================================
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ClipRect(
                      child: SizedBox(
                        width: handleX,
                        height: double.infinity,
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: width,
                          maxWidth: width,
                          child: _comparisonImage(pastImageUrl, pastEvent),
                        ),
                      ),
                    ),
                  ),

                  // ==========================================
                  // LABELS
                  // ==========================================
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _comparisonLabel('Past (${pastEvent.eventYear})'),
                  ),

                  Positioned(
                    top: 10,
                    right: 10,
                    child: _comparisonLabel(
                      'Present (${presentEvent.eventYear})',
                    ),
                  ),

                  // ==========================================
                  // DIVIDER
                  // ==========================================
                  Positioned(
                    left: handleX - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: Colors.white),
                  ),

                  // ==========================================
                  // SLIDER HANDLE
                  // ==========================================
                  Positioned(
                    left: handleX - 22,
                    top: constraints.maxHeight / 2 - 22,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: ARModuleColors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ARModuleColors.primaryBlue,
                          width: 2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.swap_horiz_rounded,
                        color: ARModuleColors.primaryBlue,
                        size: 24,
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
  // RESIZE HANDLE
  // =========================================================

  Widget _buildResizeHandle() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,

      onVerticalDragUpdate: (details) {
        setState(() {
          _comparisonHeight = (_comparisonHeight + details.delta.dy)
              .clamp(_minComparisonHeight, _maxComparisonHeight)
              .toDouble();
        });
      },

      onDoubleTap: () {
        setState(() {
          _comparisonHeight = _defaultComparisonHeight;
        });
      },

      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 5,
              decoration: BoxDecoration(
                color: ARModuleColors.indicatorInactive,
                borderRadius: BorderRadius.circular(20),
              ),
            ),

            const SizedBox(height: 4),

            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.unfold_more_rounded,
                  size: 13,
                  color: ARModuleColors.mutedText,
                ),

                SizedBox(width: 3),

                Text(
                  'Drag to resize',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                    color: ARModuleColors.mutedText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // UPDATE SLIDER POSITION
  // =========================================================

  void _updateSliderFromPosition(double dx, double width) {
    if (width <= 0) {
      return;
    }

    _controller.updateSliderPosition(dx / width);
  }

  // =========================================================
  // COMPARISON IMAGE
  // =========================================================

  Widget _comparisonImage(String? imageUrl, HeritageTimelineEvent event) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return _imagePlaceholder(width: double.infinity, height: double.infinity);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double imageScale = _controller.getImageScale(event);

        final double translateX = _controller.getImageTranslateX(
          event: event,
          containerWidth: constraints.maxWidth,
        );

        final double translateY = _controller.getImageTranslateY(
          event: event,
          containerHeight: constraints.maxHeight,
        );

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),

              Transform.translate(
                offset: Offset(translateX, translateY),
                child: Transform.scale(
                  scale: imageScale,
                  alignment: Alignment.center,
                  child: Image.network(
                    imageUrl,
                    fit: _controller.getImageFit(event),
                    alignment: Alignment.center,
                    errorBuilder: (context, error, stackTrace) {
                      return _imagePlaceholder(
                        width: double.infinity,
                        height: double.infinity,
                      );
                    },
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
  // COMPARISON LABEL
  // =========================================================

  Widget _comparisonLabel(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  // =========================================================
  // DRAG HINT
  // =========================================================

  Widget _buildDragHint() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.swipe_left_alt_rounded,
          size: 15,
          color: ARModuleColors.indicatorBlue,
        ),

        SizedBox(width: 5),

        Text(
          'Drag the slider to compare both views',
          style: TextStyle(fontSize: 9.5, color: ARModuleColors.mutedText),
        ),
      ],
    );
  }

  // =========================================================
  // CHANGES THROUGH TIME
  // =========================================================

  Widget _buildChangesThroughTime() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Changes Through Time',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),

          const SizedBox(height: 10),

          ...List.generate(_controller.comparisonPoints.length, (index) {
            final PastPresentComparisonPoint point =
                _controller.comparisonPoints[index];

            return _buildChangeRow(point, index);
          }),
        ],
      ),
    );
  }

  Widget _buildChangeRow(PastPresentComparisonPoint point, int index) {
    final List<IconData> icons = [
      Icons.location_city_rounded,
      Icons.account_balance_rounded,
      Icons.auto_awesome_rounded,
      Icons.history_rounded,
    ];

    return Padding(
      padding: EdgeInsets.only(
        bottom: index == _controller.comparisonPoints.length - 1 ? 0 : 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: ARModuleColors.paleBlueBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icons[index % icons.length],
              size: 15,
              color: ARModuleColors.indicatorBlue,
            ),
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  point.title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ARModuleColors.titleBlue,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  point.description,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.3,
                    color: ARModuleColors.descriptionGrey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TIGER TIP
  // =========================================================

  Widget _buildTigerTip() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 5, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAE8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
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
                  'Drag the slider to explore '
                  'the transformation!',
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.3,
                    color: ARModuleColors.descriptionGrey,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 7),

          SizedBox(
            width: 70,
            height: 62,
            child: Image.asset(
              'assets/images/xt/'
              'tiger_hold_magnifier_with_good.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TIMELINE BUTTON
  // =========================================================

  Widget _buildTimelineButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: () {
          Navigator.pop(context);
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
              'Explore Historical Timeline',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),

            SizedBox(width: 7),

            Icon(Icons.arrow_forward_rounded, size: 17),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // STATES
  // =========================================================

  Widget _buildYearLoading() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 4,
        separatorBuilder: (context, index) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          return Container(
            width: 64,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(20),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNoHistoricalYears() {
    return const Text(
      'No historical years are available yet.',
      style: TextStyle(fontSize: 10, color: ARModuleColors.descriptionGrey),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      height: 260,
      decoration: BoxDecoration(
        color: ARModuleColors.cameraPlaceholder,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: ARModuleColors.primaryBlue),
      ),
    );
  }

  Widget _buildMessageState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: ARModuleColors.indicatorInactive),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: ARModuleColors.indicatorBlue),

          const SizedBox(height: 8),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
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

  Widget _imagePlaceholder({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      color: ARModuleColors.cameraPlaceholder,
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