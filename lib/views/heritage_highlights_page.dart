import 'package:flutter/material.dart';
import '../utils/ar_module_colors.dart';

class HeritageHighlightsPage extends StatelessWidget {
  const HeritageHighlightsPage({super.key});

  @override
  Widget build(BuildContext context) {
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
                    _buildHeader(context),

                    const SizedBox(height: 14),

                    _buildRecognitionSection(),

                    const SizedBox(height: 14),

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

                    _buildHistoricalTimelineCard(context),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: _buildAudioGuideCard(context),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildRelatedHeritageCard(context),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    _buildTipSection(),
                  ],
                ),
              ),
            ),

            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader(BuildContext context) {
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

  // =========================================================
  // RECOGNITION / TIGER SECTION
  // =========================================================

  Widget _buildRecognitionSection() {
    return SizedBox(
      height: 90,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // =================================================
          // TIGER IMAGE PLACEHOLDER
          // Add tiger image here later
          // =================================================

          const Positioned(
            left: 0,
            bottom: 0,
            child: SizedBox(
              width: 95,
              height: 85,
            ),
          ),

          // =================================================
          // RECOGNITION MESSAGE
          // =================================================

          Positioned(
            left: 80,
            right: 0,
            top: 6,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                16,
                11,
                16,
                11,
              ),
              decoration: BoxDecoration(
                color: ARModuleColors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: ARModuleColors.softShadow,
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nice one, Explorer! 🎉',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: ARModuleColors.titleBlue,
                    ),
                  ),

                  SizedBox(height: 4),

                  Text(
                    'We\'ve successfully recognised\nthis heritage landmark.',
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
          // =================================================
          // LANDMARK IMAGE PLACEHOLDER
          // Database image will be displayed here later
          // =================================================

          Container(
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
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =================================================
                // LANDMARK NAME PLACEHOLDER
                // =================================================

                Container(
                  width: 130,
                  height: 18,
                  decoration: BoxDecoration(
                    color: ARModuleColors.lightBlueBackground,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),

                const SizedBox(height: 8),

                // =================================================
                // LOCATION PLACEHOLDER
                // =================================================

                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: ARModuleColors.descriptionGrey,
                    ),

                    const SizedBox(width: 4),

                    Expanded(
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: ARModuleColors.cameraPlaceholder,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // =================================================
                // DESCRIPTION PLACEHOLDER
                // =================================================

                _placeholderLine(),

                const SizedBox(height: 5),

                _placeholderLine(),

                const SizedBox(height: 5),

                _placeholderLine(
                  widthFactor: 0.78,
                ),

                const SizedBox(height: 14),

                // =================================================
                // BUILT YEAR PLACEHOLDER
                // =================================================

                Container(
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

                      Container(
                        width: 48,
                        height: 9,
                        decoration: BoxDecoration(
                          color: ARModuleColors.cameraPlaceholder,
                          borderRadius: BorderRadius.circular(5),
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

  // =========================================================
  // CHECK IN BUTTON
  // =========================================================

  Widget _buildCheckInButton() {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton.icon(
        onPressed: () {
          // Later:
          // Connect check-in logic here
        },
        icon: const Icon(
          Icons.location_on_outlined,
          size: 18,
        ),
        label: const Text(
          'Check In Attraction',
          style: TextStyle(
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

  // =========================================================
  // HISTORICAL TIMELINE CARD
  // =========================================================

  Widget _buildHistoricalTimelineCard(
      BuildContext context,
      ) {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          // Later:
          // Navigator.push(
          //   context,
          //   MaterialPageRoute(
          //     builder: (_) => const HistoricalTimelinePage(),
          //   ),
          // );
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 76,
                height: 72,
                decoration: BoxDecoration(
                  color: ARModuleColors.paleBlueBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.history_edu_rounded,
                  size: 34,
                  color: ARModuleColors.warning,
                ),
              ),

              const SizedBox(width: 13),

              const Expanded(
                child: Column(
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

                    SizedBox(height: 5),

                    Text(
                      'Explore key events and stories\nfrom the past.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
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

  Widget _buildAudioGuideCard(
      BuildContext context,
      ) {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          // Later:
          // Navigate to AudioGuidePage
        },
        child: Container(
          height: 118,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tiger / image placeholder
              const SizedBox(
                width: 48,
                height: 76,
              ),

              const SizedBox(width: 7),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audio Guides\n& Stories',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 5),

                    Text(
                      'Listen to fascinating\nstories and historical\nnarration.',
                      style: TextStyle(
                        fontSize: 8.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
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

  Widget _buildRelatedHeritageCard(
      BuildContext context,
      ) {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          // Later:
          // Navigate to RelatedHeritagePage
        },
        child: Container(
          height: 118,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 76,
                decoration: BoxDecoration(
                  color: ARModuleColors.paleBlueBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  size: 25,
                  color: ARModuleColors.indicatorBlue,
                ),
              ),

              const SizedBox(width: 7),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Related Heritage\nRecommendations',
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    SizedBox(height: 5),

                    Text(
                      'Discover other\nheritage attractions\nnearby.',
                      style: TextStyle(
                        fontSize: 8.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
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
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: 18,
            color: ARModuleColors.warning,
          ),

          SizedBox(width: 8),

          Expanded(
            child: Text(
              'Tip: Explore each section to unlock more knowledge and rewards!',
              style: TextStyle(
                fontSize: 9.5,
                height: 1.3,
                color: ARModuleColors.descriptionGrey,
              ),
            ),
          ),

          SizedBox(
            width: 60,
            height: 40,
          ),
        ],
      ),
    );
  }

  // =========================================================
  // BOTTOM NAVIGATION
  // =========================================================

  Widget _buildBottomNavigation() {
    return Container(
      height: 82,
      margin: const EdgeInsets.fromLTRB(
        15,
        0,
        15,
        9,
      ),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: ARModuleColors.lightShadow,
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _bottomNavItem(
            icon: Icons.home_outlined,
            label: 'Home',
          ),

          _bottomNavItem(
            icon: Icons.explore_outlined,
            label: 'Explore',
          ),

          _scanARBottomItem(),

          _bottomNavItem(
            icon: Icons.groups_outlined,
            label: 'Community',
          ),

          _bottomNavItem(
            icon: Icons.person_outline_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _bottomNavItem({
    required IconData icon,
    required String label,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () {},
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 23,
              color: ARModuleColors.navInactive,
            ),

            const SizedBox(height: 5),

            Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                color: ARModuleColors.navInactive,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanARBottomItem() {
    return Expanded(
      child: Transform.translate(
        offset: const Offset(0, -9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ARModuleColors.accentBlue,
                border: Border.all(
                  color: ARModuleColors.white,
                  width: 5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: ARModuleColors.accentShadow,
                    blurRadius: 12,
                    offset: Offset(
                      0,
                      4,
                    ),
                  ),
                ],
              ),
              child: const Icon(
                Icons.center_focus_strong_rounded,
                color: ARModuleColors.white,
                size: 27,
              ),
            ),

            const SizedBox(height: 1),

            const Text(
              'Scan AR',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.accentBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}