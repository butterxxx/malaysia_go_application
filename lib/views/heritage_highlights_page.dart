import 'package:flutter/material.dart';

import '../controllers/heritage_highlights_controller.dart';
import '../utils/ar_module_colors.dart';
import '../widgets/bottom_navbar.dart';
import '../widgets/speech_bubble.dart';

class HeritageHighlightsPage extends StatefulWidget {
  const HeritageHighlightsPage({
    super.key,
  });

  @override
  State<HeritageHighlightsPage> createState() =>
      _HeritageHighlightsPageState();
}

class _HeritageHighlightsPageState
    extends State<HeritageHighlightsPage> {
  late final HeritageHighlightsController _controller;

  @override
  void initState() {
    super.initState();

    _controller = HeritageHighlightsController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
                    padding: const EdgeInsets.fromLTRB(
                      18,
                      10,
                      18,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),

                        const SizedBox(height: 14),

                        _buildRecognitionSection(),

                        const SizedBox(height: 2),

                        _buildHeritageOverviewCard(),

                        const SizedBox(height: 14),

                        _buildCheckInButton(),

                        const SizedBox(height: 16),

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

                const MalaysiaGoBottomNavBar(
                  currentIndex: 2,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: () {
            Navigator.of(context).maybePop();
          },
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

        const SizedBox(
          width: 38,
          height: 38,
        ),
      ],
    );
  }

  Widget _buildRecognitionSection() {
    return SizedBox(
      height: 100,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 2,
            bottom: -20,
            child: SizedBox(
              width: 112,
              height: 102,
              child: Image.asset(
                'assets/images/xt/tiger_hold_camera_say_good.png',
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
            right: 10,
            top: 20,
            child: SpeechBubble(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(
                  50,
                  10,
                  18,
                  18,
                ),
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

  Widget _buildLandmarkImage() {
    if (_controller.hasImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(
          _controller.imageUrl!,
          width: 118,
          height: 150,
          fit: BoxFit.cover,
          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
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

  Widget _buildLandmarkName() {
    if (_controller.hasLandmarkName) {
      return Text(
        _controller.landmarkName,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: ARModuleColors.titleBlue,
        ),
      );
    }

    return Container(
      width: 130,
      height: 18,
      decoration: BoxDecoration(
        color: ARModuleColors.lightBlueBackground,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }

  Widget _buildLocation() {
    return Row(
      children: [
        const Icon(
          Icons.location_on_outlined,
          size: 14,
          color: ARModuleColors.descriptionGrey,
        ),

        const SizedBox(width: 4),

        Expanded(
          child: _controller.hasLocation
              ? Text(
            _controller.location,
            style: const TextStyle(
              fontSize: 10.5,
              color: ARModuleColors.descriptionGrey,
            ),
          )
              : Container(
            height: 10,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDescription() {
    if (_controller.hasDescription) {
      return Text(
        _controller.description,
        style: const TextStyle(
          fontSize: 10.5,
          height: 1.35,
          color: ARModuleColors.descriptionGrey,
        ),
      );
    }

    return Column(
      children: [
        _placeholderLine(),

        const SizedBox(height: 5),

        _placeholderLine(),

        const SizedBox(height: 5),

        _placeholderLine(
          widthFactor: 0.78,
        ),
      ],
    );
  }

  Widget _buildBuiltYear() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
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

          _controller.hasBuiltYear
              ? Text(
            'Built in ${_controller.builtYear}',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: ARModuleColors.titleBlue,
            ),
          )
              : Container(
            width: 48,
            height: 9,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholderLine({
    double widthFactor = 1,
  }) {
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
          _controller.isCheckedIn
              ? 'Checked In'
              : 'Check In Attraction',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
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

  Widget _buildHistoricalTimelineCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {},
        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: 88,
                child: Image.asset(
                  'assets/images/xt/historical_timeline.png',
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

  Widget _buildAudioGuideCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {},
        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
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
                      'assets/images/xt/tiger_with_mic_singing.png',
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

  Widget _buildRelatedHeritageCard() {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {},
        child: Container(
          width: double.infinity,
          height: 110,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                height: 88,
                child: Image.asset(
                  'assets/images/xt/related_heritage_recommendations.png',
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

  Widget _buildTipSection() {
    return Container(
      width: double.infinity,
      height: 78,
      padding: const EdgeInsets.fromLTRB(
        14,
        8,
        5,
        7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ARModuleColors.indicatorInactive,
          width: 0.5,
        ),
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
              'assets/images/xt/tiger_hold_magnifier_with_good.png',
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