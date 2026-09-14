import 'package:flutter/material.dart';

import '../controllers/heritage_highlights_controller.dart';

import '../models/heritage_place.dart';
import '../models/historical_place.dart';

import '../services/heritage_place_service.dart';
import '../services/historical_place_service.dart';

import '../utils/ar_module_colors.dart';

import '../widgets/bottom_navbar.dart';
import '../widgets/speech_bubble.dart';

import 'ar_heritage_home_page.dart';
import 'historical_timeline_page.dart';
import 'related_heritage_page.dart';
import 'audio_guide_page.dart';

class HeritageHighlightsPage extends StatefulWidget {
  final HeritagePlace place;

  const HeritageHighlightsPage({super.key, required this.place});

  @override
  State<HeritageHighlightsPage> createState() => _HeritageHighlightsPageState();
}

class _HeritageHighlightsPageState extends State<HeritageHighlightsPage> {
  late final HeritageHighlightsController _controller;

  late final HeritagePlaceService _placeService;
  late final HistoricalPlaceService _historicalPlaceService;

  String? _imageUrl;
  HistoricalPlace? _historicalPlace;
  bool _isHistoricalPlaceLoading = true;

  @override
  void initState() {
    super.initState();

    _controller = HeritageHighlightsController();

    _placeService = HeritagePlaceService();

    _historicalPlaceService = HistoricalPlaceService();

    // Main image still comes from places.image_path
    _imageUrl = _placeService.getPlaceImageUrl(widget.place);

    // AR Heritage information comes from historical_places
    _loadHistoricalPlace();
  }

  // =========================================================
  // LOAD HISTORICAL PLACE
  // =========================================================

  Future<void> _loadHistoricalPlace() async {
    try {
      final HistoricalPlace? historicalPlace = await _historicalPlaceService
          .getHistoricalPlaceByPlaceId(widget.place.id);

      if (!mounted) {
        return;
      }

      setState(() {
        _historicalPlace = historicalPlace;

        _isHistoricalPlaceLoading = false;
      });

      debugPrint('=========================================');

      debugPrint('HISTORICAL PLACE LOADED');

      debugPrint('Place ID: ${widget.place.id}');

      debugPrint('Place: ${widget.place.name}');

      debugPrint(
        'Historical title: '
        '${historicalPlace?.heritageTitle}',
      );

      debugPrint(
        'Built year: '
        '${historicalPlace?.builtYear}',
      );

      debugPrint('=========================================');
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _historicalPlace = null;

        _isHistoricalPlaceLoading = false;
      });

      debugPrint('Failed to load historical place: $e');
    }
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
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),

                        const SizedBox(height: 4),

                        _buildRecognitionSection(),

                        const SizedBox(height: 0),

                        _buildHeritageOverviewCard(),

                        const SizedBox(height: 14),

                        const Text(
                          'What would you like to explore?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: ARModuleColors.titleBlue,
                          ),
                        ),

                        const SizedBox(height: 3),

                        Container(
                          width: 86,
                          height: 2,
                          decoration: BoxDecoration(
                            color: ARModuleColors.warning,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),

                        const SizedBox(height: 12),

                        _buildHistoricalTimelineCard(),

                        const SizedBox(height: 10),

                        _buildAudioGuideCard(),

                        const SizedBox(height: 10),

                        _buildRelatedHeritageCard(),

                        const SizedBox(height: 14),

                        _buildTipSection(),
                      ],
                    ),
                  ),
                ),

                const MalaysiaGoBottomNavBar(currentIndex: 2),
              ],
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
        InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: _goBackToScanner,
          child: const SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: ARModuleColors.titleBlue,
            ),
          ),
        ),

        const Expanded(
          child: Text(
            'Heritage Knowledge Highlights',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),
        ),

        const SizedBox(width: 38, height: 38),
      ],
    );
  }

  void _goBackToScanner() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const ARHeritageHomePage()),
    );
  }

  // =========================================================
  // RECOGNITION SECTION
  // =========================================================

  Widget _buildRecognitionSection() {
    return SizedBox(
      height: 88,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 2,
            bottom: -14,
            child: SizedBox(
              width: 112,
              height: 102,
              child: Image.asset(
                'assets/images/xt/'
                'tiger_hold_camera_say_good.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) {
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),

          Positioned(
            left: 90,
            right: 20,
            top: 8,
            child: SpeechBubble(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(50, 10, 18, 18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nice one, Explorer! 🎉',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'We\'ve successfully recognised\n'
                      'this heritage landmark.',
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
        ],
      ),
    );
  }

  // =========================================================
  // HERITAGE OVERVIEW CARD
  // =========================================================

  Widget _buildHeritageOverviewCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: ARModuleColors.lightShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLandmarkImage(),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLandmarkName(),

                const SizedBox(height: 8),

                _buildLocation(),

                const SizedBox(height: 12),

                _buildDescription(),

                const SizedBox(height: 14),

                _buildBuiltYear(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LANDMARK IMAGE
  // =========================================================

  Widget _buildLandmarkImage() {
    if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(
          _imageUrl!,
          width: 118,
          height: 150,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            debugPrint(
              'Failed to load heritage image: '
              '$error',
            );

            debugPrint('Image URL: $_imageUrl');

            return _imagePlaceholder();
          },
        ),
      );
    }

    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 118,
      height: 150,
      decoration: BoxDecoration(
        color: ARModuleColors.cameraPlaceholder,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 34,
          color: ARModuleColors.iconBlue,
        ),
      ),
    );
  }

  // =========================================================
  // LANDMARK NAME
  // =========================================================

  Widget _buildLandmarkName() {
    final String title = _historicalPlace?.heritageTitle.trim() ?? '';

    final String displayTitle = title.isNotEmpty ? title : widget.place.name;

    return Text(
      displayTitle,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: ARModuleColors.titleBlue,
      ),
    );
  }

  // =========================================================
  // LOCATION
  // =========================================================

  Widget _buildLocation() {
    final String location = [
      widget.place.city,

      if (widget.place.state != null && widget.place.state!.trim().isNotEmpty)
        widget.place.state!.trim(),
    ].join(', ');

    return Row(
      children: [
        const Icon(
          Icons.location_on_outlined,
          size: 14,
          color: ARModuleColors.descriptionGrey,
        ),

        const SizedBox(width: 4),

        Expanded(
          child: Text(
            location,
            style: const TextStyle(
              fontSize: 10.5,
              color: ARModuleColors.descriptionGrey,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // DESCRIPTION FROM historical_places
  // =========================================================

  Widget _buildDescription() {
    // Loading from Supabase
    if (_isHistoricalPlaceLoading) {
      return Column(
        children: [
          _placeholderLine(),

          const SizedBox(height: 5),

          _placeholderLine(),

          const SizedBox(height: 5),

          _placeholderLine(widthFactor: 0.78),
        ],
      );
    }

    // No historical_places record found
    if (_historicalPlace == null) {
      return const Text(
        'Historical information '
        'is not available yet.',
        style: TextStyle(
          fontSize: 10.5,
          height: 1.35,
          color: ARModuleColors.descriptionGrey,
        ),
      );
    }

    final String description = _historicalPlace!.heritageDescription.trim();

    if (description.isEmpty) {
      return const Text(
        'Historical information '
        'is not available yet.',
        style: TextStyle(
          fontSize: 10.5,
          height: 1.35,
          color: ARModuleColors.descriptionGrey,
        ),
      );
    }

    return Text(
      description,
      style: const TextStyle(
        fontSize: 10.5,
        height: 1.35,
        color: ARModuleColors.descriptionGrey,
      ),
    );
  }

  // =========================================================
  // BUILT YEAR FROM historical_places
  // =========================================================

  Widget _buildBuiltYear() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: ARModuleColors.paleBlueBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            size: 13,
            color: ARModuleColors.indicatorBlue,
          ),

          const SizedBox(width: 5),

          if (_isHistoricalPlaceLoading)
            Container(
              width: 48,
              height: 9,
              decoration: BoxDecoration(
                color: ARModuleColors.cameraPlaceholder,
                borderRadius: BorderRadius.circular(5),
              ),
            )
          else if (_historicalPlace?.builtYear != null)
            Text(
              'Built in '
              '${_historicalPlace!.builtYear}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: ARModuleColors.titleBlue,
              ),
            )
          else
            const Text(
              'Year unavailable',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: ARModuleColors.mutedText,
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // PLACEHOLDER LINE
  // =========================================================

  Widget _placeholderLine({double widthFactor = 1}) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: 9,
        decoration: BoxDecoration(
          color: ARModuleColors.cameraPlaceholder,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
  }

  // =========================================================
  // CHECK IN
  // =========================================================

  Widget _buildCheckInButton() {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton.icon(
        onPressed: () {
          _controller.checkIn();

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _controller.isCheckedIn
                    ? 'Attraction checked in successfully!'
                    : 'Unable to check in.',
              ),
            ),
          );
        },
        icon: Icon(
          _controller.isCheckedIn
              ? Icons.check_circle_outline_rounded
              : Icons.location_on_outlined,
          size: 18,
        ),
        label: Text(
          _controller.isCheckedIn ? 'Checked In' : 'Check In Attraction',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: ARModuleColors.accentBlue,
          foregroundColor: ARModuleColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HISTORICAL TIMELINE CARD
  // =========================================================

  Widget _buildHistoricalTimelineCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),

        onTap: () {
          if (_isHistoricalPlaceLoading) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Historical information is still loading.'),
              ),
            );

            return;
          }

          if (_historicalPlace == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Historical information is not available yet.'),
              ),
            );

            return;
          }

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => HistoricalTimelinePage(
                place: widget.place,
                historicalPlace: _historicalPlace!,
              ),
            ),
          );
        },

        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ARModuleColors.indicatorInactive),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: 88,
                child: Image.asset(
                  'assets/images/xt/'
                  'historical_timeline.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) {
                    return const SizedBox.shrink();
                  },
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Historical Timeline',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 6),

                    Text(
                      'Explore key events and stories\n'
                      'from the past.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.35,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: ARModuleColors.indicatorBlue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // AUDIO GUIDE CARD
  // =========================================================

  Widget _buildAudioGuideCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (_isHistoricalPlaceLoading) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Historical information is still loading.',
                ),
              ),
            );

            return;
          }

          if (_historicalPlace == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Historical information is not available yet.',
                ),
              ),
            );

            return;
          }

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AudioGuidePage(
                place: widget.place,
                historicalPlace: _historicalPlace!,
              ),
            ),
          );
        },
        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ARModuleColors.indicatorInactive),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: 82,
                child: Center(
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: Image.asset(
                      'assets/images/xt/'
                      'tiger_with_mic_singing.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) {
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audio Guides & Stories',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 6),

                    Text(
                      'Listen to fascinating stories and historical\n'
                      'narration about this heritage landmark.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.35,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: ARModuleColors.indicatorBlue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // RELATED HERITAGE CARD
  // =========================================================

  Widget _buildRelatedHeritageCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (_isHistoricalPlaceLoading) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Historical information is still loading.',
                ),
              ),
            );

            return;
          }

          if (_historicalPlace == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Historical information is not available yet.',
                ),
              ),
            );

            return;
          }

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RelatedHeritagePage(
                place: widget.place,
                historicalPlace: _historicalPlace!,
              ),
            ),
          );
        },
        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ARModuleColors.indicatorInactive),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: 88,
                child: Image.asset(
                  'assets/images/xt/'
                  'related_heritage_recommendations.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) {
                    return const SizedBox.shrink();
                  },
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Related Heritage Recommendations',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 6),

                    Text(
                      'Discover other heritage attractions\n'
                      'and historical places nearby.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.35,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: ARModuleColors.indicatorBlue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TIP SECTION
  // =========================================================

  Widget _buildTipSection() {
    return Container(
      width: double.infinity,
      height: 78,
      padding: const EdgeInsets.fromLTRB(14, 8, 5, 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            child: const Icon(
              Icons.lightbulb_outline_rounded,
              size: 22,
              color: ARModuleColors.warning,
            ),
          ),

          const SizedBox(width: 6),

          const Text(
            'Tip:',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: ARModuleColors.titleBlue,
            ),
          ),

          const SizedBox(width: 8),

          const Expanded(
            child: Text(
              'Explore each section to unlock more\n'
              'knowledge and rewards!',
              style: TextStyle(
                fontSize: 9.5,
                height: 1.35,
                color: ARModuleColors.descriptionGrey,
              ),
            ),
          ),

          SizedBox(
            width: 82,
            height: 72,
            child: Image.asset(
              'assets/images/xt/'
              'tiger_hold_magnifier_with_good.png',
              fit: BoxFit.contain,
              alignment: Alignment.bottomRight,
              errorBuilder: (_, __, ___) {
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }
}