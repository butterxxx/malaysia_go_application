import 'package:flutter/material.dart';

import '../controllers/audio_guide_controller.dart';

import '../models/audio_guide_item.dart';
import '../models/heritage_place.dart';
import '../models/historical_place.dart';

import '../services/heritage_place_service.dart';

import '../utils/ar_module_colors.dart';

import '../widgets/bottom_navbar.dart';

class AudioGuidePage extends StatefulWidget {
  final HeritagePlace place;
  final HistoricalPlace historicalPlace;

  const AudioGuidePage({
    super.key,
    required this.place,
    required this.historicalPlace,
  });

  @override
  State<AudioGuidePage> createState() => _AudioGuidePageState();
}

class _AudioGuidePageState extends State<AudioGuidePage> {
  // =========================================================
  // CONTROLLER
  // =========================================================

  late final AudioGuideController _controller;

  // =========================================================
  // PLACE IMAGE
  // =========================================================

  late final HeritagePlaceService _placeService;

  String? _placeImageUrl;

  // =========================================================
  // SPOTLIGHT / AUTO SCROLL
  // =========================================================

  final Map<int, GlobalKey> _scriptRowKeys = {};

  int? _lastSpotlightIndex;

  bool _lastWasPlaying = false;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _controller = AudioGuideController();

    _placeService = HeritagePlaceService();

    _placeImageUrl = _placeService.getPlaceImageUrl(widget.place);

    // Listen specifically for playback/index changes
    // so the UI can auto-scroll to the active chapter.
    _controller.addListener(_handleControllerUpdate);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadAudioGuide(widget.historicalPlace.id);
    });
  }

  // =========================================================
  // CONTROLLER UPDATE
  // =========================================================

  void _handleControllerUpdate() {
    if (!mounted) {
      return;
    }

    final bool isPlaying = _controller.isPlaying;

    final int currentIndex = _controller.currentIndex;

    // ---------------------------------------------------------
    // Auto-scroll when:
    //
    // 1. Playback starts
    // OR
    // 2. Full Story moves to another chapter
    // ---------------------------------------------------------

    final bool playbackJustStarted = isPlaying && !_lastWasPlaying;

    final bool chapterChanged =
        isPlaying && _lastSpotlightIndex != currentIndex;

    if (playbackJustStarted || chapterChanged) {
      _lastSpotlightIndex = currentIndex;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToCurrentScript();
      });
    }

    _lastWasPlaying = isPlaying;
  }

  // =========================================================
  // GET SCRIPT KEY
  // =========================================================

  GlobalKey _getScriptRowKey(int index) {
    return _scriptRowKeys.putIfAbsent(index, () => GlobalKey());
  }

  // =========================================================
  // AUTO SCROLL TO ACTIVE AUDIO SCRIPT
  // =========================================================

  Future<void> _scrollToCurrentScript() async {
    if (!mounted) {
      return;
    }

    final int index = _controller.currentIndex;

    final GlobalKey? key = _scriptRowKeys[index];

    if (key == null) {
      return;
    }

    final BuildContext? rowContext = key.currentContext;

    if (rowContext == null) {
      return;
    }

    try {
      await Scrollable.ensureVisible(
        rowContext,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
        alignment: 0.28,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    } catch (_) {
      // Ignore scroll errors if widget disappears
      // while navigation / rebuilding happens.
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _controller.removeListener(_handleControllerUpdate);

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
                  child: RefreshIndicator(
                    onRefresh: _controller.refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeader(),

                          const SizedBox(height: 12),

                          _buildLandmarkCard(),

                          const SizedBox(height: 14),

                          _buildHeroAudioCard(),

                          if (_controller.isTranslating) ...[
                            const SizedBox(height: 12),
                            _buildTranslationStatus(),
                          ],

                          if (_controller.hasTranslationError) ...[
                            const SizedBox(height: 12),
                            _buildTranslationError(),
                          ],

                          const SizedBox(height: 18),

                          _buildAudioContent(),
                        ],
                      ),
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
            'Audio Guides & Stories',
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

  // =========================================================
  // LANDMARK CARD
  // =========================================================

  Widget _buildLandmarkCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.7),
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
          _buildPlaceImage(),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.historicalPlace.heritageTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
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
                          fontSize: 9.5,
                          color: ARModuleColors.descriptionGrey,
                        ),
                      ),
                    ),
                  ],
                ),

                if (widget.historicalPlace.builtYear != null) ...[
                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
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
                          size: 12,
                          color: ARModuleColors.indicatorBlue,
                        ),

                        const SizedBox(width: 5),

                        Text(
                          'Built in '
                          '${widget.historicalPlace.builtYear}',
                          style: const TextStyle(
                            fontSize: 8.8,
                            fontWeight: FontWeight.w700,
                            color: ARModuleColors.titleBlue,
                          ),
                        ),
                      ],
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

  Widget _buildPlaceImage() {
    if (_placeImageUrl == null || _placeImageUrl!.isEmpty) {
      return _imagePlaceholder(width: 92, height: 76);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        _placeImageUrl!,
        width: 92,
        height: 76,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _imagePlaceholder(width: 92, height: 76);
        },
      ),
    );
  }

  String _locationText() {
    final List<String> parts = [widget.place.city];

    final String? state = widget.place.state;

    if (state != null && state.trim().isNotEmpty) {
      parts.add(state.trim());
    }

    return parts.join(', ');
  }

  // =========================================================
  // HERO AUDIO CARD
  // =========================================================

  Widget _buildHeroAudioCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F7FF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFDCEBFF)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 95,
                height: 90,
                child: Image.asset(
                  'assets/images/xt/'
                  'tiger_with_mic_singing.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const SizedBox.shrink();
                  },
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'The Story Behind '
                      '${widget.historicalPlace.heritageTitle}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Listen to the historical story '
                      'and discover how this landmark '
                      'changed through time.',
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.35,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          _buildCurrentChapterInfo(),

          const SizedBox(height: 10),

          _buildLanguageSelector(),

          const SizedBox(height: 8),

          _buildPlaybackSettings(),

          const SizedBox(height: 12),

          _buildAudioControls(),
        ],
      ),
    );
  }

  // =========================================================
  // CURRENT CHAPTER
  // =========================================================

  Widget _buildCurrentChapterInfo() {
    final AudioGuideItem? item = _controller.currentItem;

    if (_controller.isLoading) {
      return Container(
        width: double.infinity,
        height: 42,
        decoration: BoxDecoration(
          color: ARModuleColors.cameraPlaceholder,
          borderRadius: BorderRadius.circular(12),
        ),
      );
    }

    if (item == null) {
      return const SizedBox.shrink();
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: _controller.isPlaying
            ? const Color(0xFFEAF4FF)
            : ARModuleColors.white,
        borderRadius: BorderRadius.circular(12),
        border: _controller.isPlaying
            ? Border.all(color: ARModuleColors.indicatorBlue, width: 1)
            : null,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: ARModuleColors.primaryBlue,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '${item.eventYear}',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: ARModuleColors.white,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _controller.getDisplayTitle(item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),

          if (_controller.isPlaying)
            Container(
              margin: const EdgeInsets.only(left: 6),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: ARModuleColors.primaryBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.graphic_eq_rounded,
                    size: 11,
                    color: ARModuleColors.white,
                  ),

                  const SizedBox(width: 3),

                  Text(
                    _controller.isPlayingFullStory ? 'Full Story' : 'Playing',
                    style: const TextStyle(
                      fontSize: 7.2,
                      fontWeight: FontWeight.w800,
                      color: ARModuleColors.white,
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
  // LANGUAGE SELECTOR
  // =========================================================

  Widget _buildLanguageSelector() {
    return Container(
      height: 46,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.7),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.language_rounded,
            size: 18,
            color: ARModuleColors.indicatorBlue,
          ),

          const SizedBox(width: 7),

          const Text(
            'Language',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: ARModuleColors.titleBlue,
            ),
          ),

          const Spacer(),

          if (_controller.isTranslating)
            const Padding(
              padding: EdgeInsets.only(right: 7),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: ARModuleColors.indicatorBlue,
                ),
              ),
            ),

          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _controller.selectedLanguage,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: ARModuleColors.indicatorBlue,
              ),
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.titleBlue,
              ),
              items: AudioGuideController.availableLanguages.entries.map((
                entry,
              ) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              onChanged: _controller.isTranslating
                  ? null
                  : (value) {
                      if (value != null) {
                        _controller.changeLanguage(value);
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TRANSLATION STATUS
  // =========================================================

  Widget _buildTranslationStatus() {
    String languageName = _controller.selectedLanguageName;

    if (_controller.selectedLanguage == 'zh') {
      languageName = 'Chinese';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ARModuleColors.paleBlueBackground,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: ARModuleColors.indicatorBlue,
            ),
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              'Preparing $languageName translation...',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TRANSLATION ERROR
  // =========================================================

  Widget _buildTranslationError() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F1),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.translate_rounded,
            size: 18,
            color: Color(0xFFCF5D45),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _controller.translationErrorMessage ??
                  'Unable to translate this story.',
              style: const TextStyle(
                fontSize: 9.2,
                height: 1.35,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PLAYBACK SETTINGS
  // =========================================================

  Widget _buildPlaybackSettings() {
    return Row(
      children: [
        Expanded(child: _buildSpeedSelector()),

        const SizedBox(width: 8),

        Expanded(child: _buildVoiceSelector()),
      ],
    );
  }

  // =========================================================
  // SPEED SELECTOR
  // =========================================================

  Widget _buildSpeedSelector() {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.7),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.speed_rounded,
            size: 17,
            color: ARModuleColors.indicatorBlue,
          ),

          const SizedBox(width: 6),

          const Text(
            'Speed',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: ARModuleColors.titleBlue,
            ),
          ),

          const Spacer(),

          DropdownButtonHideUnderline(
            child: DropdownButton<double>(
              value: _controller.selectedSpeed,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: ARModuleColors.indicatorBlue,
              ),
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.titleBlue,
              ),
              items: AudioGuideController.availableSpeeds.map((speed) {
                return DropdownMenuItem<double>(
                  value: speed,
                  child: Text('${speed.toString()}x'),
                );
              }).toList(),
              onChanged: _controller.isTranslating
                  ? null
                  : (value) {
                      if (value != null) {
                        _controller.changeSpeed(value);
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // VOICE SELECTOR
  // =========================================================

  Widget _buildVoiceSelector() {
    final bool disabled =
        _controller.isLoadingVoices || _controller.isTranslating;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: disabled ? null : _showVoiceSelectionSheet,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ARModuleColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: ARModuleColors.indicatorInactive,
            width: 0.7,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.record_voice_over_rounded,
              size: 17,
              color: ARModuleColors.indicatorBlue,
            ),

            const SizedBox(width: 6),

            const Text(
              'Voice',
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: ARModuleColors.titleBlue,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                _controller.isLoadingVoices
                    ? 'Loading...'
                    : _controller.selectedVoiceDisplayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: ARModuleColors.titleBlue,
                ),
              ),
            ),

            const SizedBox(width: 3),

            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: ARModuleColors.indicatorBlue,
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // AUDIO CONTROLS
  // =========================================================

  Widget _buildAudioControls() {
    final bool interactionEnabled =
        _controller.hasItems && !_controller.isTranslating;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _controlButton(
          icon: Icons.skip_previous_rounded,
          onTap: interactionEnabled && _controller.canGoPrevious
              ? _controller.previousChapter
              : null,
        ),

        const SizedBox(width: 14),

        _controlButton(
          icon: _controller.isPlaying
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          size: 54,
          iconSize: 30,
          primary: true,
          onTap: interactionEnabled ? _controller.togglePlayPause : null,
        ),

        const SizedBox(width: 14),

        _controlButton(
          icon: Icons.skip_next_rounded,
          onTap: interactionEnabled && _controller.canGoNext
              ? _controller.nextChapter
              : null,
        ),

        const SizedBox(width: 14),

        _controlButton(
          icon: Icons.library_music_rounded,
          onTap: interactionEnabled ? _controller.playFullStory : null,
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required Future<void> Function()? onTap,
    double size = 42,
    double iconSize = 22,
    bool primary = false,
  }) {
    final bool enabled = onTap != null;

    return Material(
      color: primary
          ? enabled
                ? ARModuleColors.primaryBlue
                : const Color(0xFFB8C7DA)
          : enabled
          ? ARModuleColors.white
          : const Color(0xFFE9EDF3),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled
            ? () {
                onTap();
              }
            : null,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: primary
                ? ARModuleColors.white
                : enabled
                ? ARModuleColors.indicatorBlue
                : ARModuleColors.mutedText,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // CONTENT
  // =========================================================

  Widget _buildAudioContent() {
    if (_controller.isLoading) {
      return _buildLoadingState();
    }

    if (_controller.hasError && !_controller.hasItems) {
      return _buildErrorState();
    }

    if (!_controller.hasItems) {
      return _buildEmptyState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Audio Script'),

        const SizedBox(height: 10),

        _buildAudioScript(),

        const SizedBox(height: 18),

        _buildSectionTitle('Story Chapters'),

        const SizedBox(height: 10),

        _buildStoryChapters(),

        const SizedBox(height: 16),

        _buildTipSection(),
      ],
    );
  }

  // =========================================================
  // AUDIO SCRIPT
  // =========================================================

  Widget _buildAudioScript() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ARModuleColors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: ARModuleColors.indicatorInactive, width: 0.7),
      ),
      child: Column(
        children: List.generate(_controller.items.length, (index) {
          final AudioGuideItem item = _controller.items[index];

          final bool selected = index == _controller.currentIndex;

          final bool isNowPlaying = selected && _controller.isPlaying;

          return Container(
            key: _getScriptRowKey(index),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: index == _controller.items.length - 1 ? 0 : 7,
              ),
              child: _buildScriptRow(item, index, selected, isNowPlaying),
            ),
          );
        }),
      ),
    );
  }

  // =========================================================
  // SCRIPT ROW + SPOTLIGHT
  // =========================================================

  Widget _buildScriptRow(
    AudioGuideItem item,
    int index,
    bool selected,
    bool isNowPlaying,
  ) {
    final String displayTitle = _controller.getDisplayTitle(item);

    final String displayDescription = _controller.getDisplayDescription(item);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isNowPlaying
            ? const Color(0xFFE5F2FF)
            : selected
            ? ARModuleColors.paleBlueBackground
            : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        border: isNowPlaying
            ? Border.all(color: ARModuleColors.primaryBlue, width: 1.5)
            : selected
            ? Border.all(color: const Color(0xFFCCE2FA), width: 0.8)
            : Border.all(color: Colors.transparent, width: 0.8),
        boxShadow: isNowPlaying
            ? const [
                BoxShadow(
                  color: Color(0x22064A86),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: _controller.isTranslating
              ? null
              : () {
                  _controller.selectChapter(index);
                },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =============================================
                // YEAR
                // =============================================

                Container(
                  width: 45,
                  alignment: Alignment.topLeft,
                  child: Text(
                    '${item.eventYear}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isNowPlaying
                          ? ARModuleColors.primaryBlue
                          : selected
                          ? ARModuleColors.indicatorBlue
                          : ARModuleColors.mutedText,
                    ),
                  ),
                ),

                // =============================================
                // TITLE + DESCRIPTION
                // =============================================
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              displayTitle,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isNowPlaying
                                    ? ARModuleColors.primaryBlue
                                    : ARModuleColors.titleBlue,
                              ),
                            ),
                          ),

                          if (isNowPlaying) ...[
                            const SizedBox(width: 6),

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: ARModuleColors.primaryBlue,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.graphic_eq_rounded,
                                    size: 9,
                                    color: ARModuleColors.white,
                                  ),

                                  SizedBox(width: 3),

                                  Text(
                                    'NOW PLAYING',
                                    style: TextStyle(
                                      fontSize: 6.8,
                                      fontWeight: FontWeight.w800,
                                      color: ARModuleColors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 4),

                      Text(
                        displayDescription,
                        maxLines: selected ? 6 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.2,
                          height: 1.4,
                          color: isNowPlaying
                              ? const Color(0xFF4F6478)
                              : ARModuleColors.descriptionGrey,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 7),

                // =============================================
                // SPEAKER BUTTON
                // =============================================
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _controller.isTranslating
                      ? null
                      : () {
                          _controller.playChapter(index);
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: isNowPlaying ? 34 : 30,
                    height: isNowPlaying ? 34 : 30,
                    decoration: BoxDecoration(
                      color: isNowPlaying || selected
                          ? ARModuleColors.primaryBlue
                          : ARModuleColors.paleBlueBackground,
                      shape: BoxShape.circle,
                      boxShadow: isNowPlaying
                          ? const [
                              BoxShadow(
                                color: Color(0x33064A86),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ]
                          : const [],
                    ),
                    child: Icon(
                      isNowPlaying
                          ? Icons.graphic_eq_rounded
                          : Icons.volume_up_rounded,
                      size: isNowPlaying ? 19 : 17,
                      color: isNowPlaying || selected
                          ? ARModuleColors.white
                          : ARModuleColors.indicatorBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // STORY CHAPTERS
  // =========================================================

  Widget _buildStoryChapters() {
    return Column(
      children: List.generate(_controller.items.length, (index) {
        final AudioGuideItem item = _controller.items[index];

        final bool selected = index == _controller.currentIndex;

        final bool isNowPlaying = selected && _controller.isPlaying;

        return Padding(
          padding: EdgeInsets.only(
            bottom: index == _controller.items.length - 1 ? 0 : 8,
          ),
          child: _buildChapterCard(item, index, selected, isNowPlaying),
        );
      }),
    );
  }

  Widget _buildChapterCard(
    AudioGuideItem item,
    int index,
    bool selected,
    bool isNowPlaying,
  ) {
    final String? imageUrl = _controller.getImageUrl(item);

    final String displayTitle = _controller.getDisplayTitle(item);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: isNowPlaying ? const Color(0xFFF0F7FF) : ARModuleColors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: isNowPlaying
            ? const [
                BoxShadow(
                  color: Color(0x1F064A86),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: _controller.isTranslating
              ? null
              : () {
                  _controller.playChapter(index);
                },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: isNowPlaying
                    ? ARModuleColors.primaryBlue
                    : selected
                    ? ARModuleColors.indicatorBlue
                    : ARModuleColors.indicatorInactive,
                width: isNowPlaying
                    ? 1.5
                    : selected
                    ? 1.2
                    : 0.7,
              ),
            ),
            child: Row(
              children: [
                if (imageUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      imageUrl,
                      width: 72,
                      height: 62,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return _imagePlaceholder(width: 72, height: 62);
                      },
                    ),
                  )
                else
                  _imagePlaceholder(width: 72, height: 62),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${item.eventYear}',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: ARModuleColors.indicatorBlue,
                            ),
                          ),

                          if (isNowPlaying) ...[
                            const SizedBox(width: 6),

                            const Icon(
                              Icons.graphic_eq_rounded,
                              size: 12,
                              color: ARModuleColors.primaryBlue,
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 3),

                      Text(
                        displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: isNowPlaying
                              ? ARModuleColors.primaryBlue
                              : ARModuleColors.titleBlue,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected
                        ? ARModuleColors.primaryBlue
                        : ARModuleColors.paleBlueBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isNowPlaying
                        ? Icons.graphic_eq_rounded
                        : Icons.play_arrow_rounded,
                    size: 19,
                    color: selected
                        ? ARModuleColors.white
                        : ARModuleColors.indicatorBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SECTION TITLE
  // =========================================================

  Widget _buildSectionTitle(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ARModuleColors.titleBlue,
          ),
        ),

        const SizedBox(height: 4),

        Container(
          width: 60,
          height: 2,
          decoration: BoxDecoration(
            color: ARModuleColors.warning,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TIP
  // =========================================================

  Widget _buildTipSection() {
    return Container(
      width: double.infinity,
      height: 76,
      padding: const EdgeInsets.fromLTRB(13, 7, 5, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAE8),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.headphones_rounded,
            size: 21,
            color: ARModuleColors.warning,
          ),

          const SizedBox(width: 7),

          const Expanded(
            child: Text(
              'Tip: Put on your headphones '
              'for the best storytelling experience!',
              style: TextStyle(
                fontSize: 9,
                height: 1.3,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),

          SizedBox(
            width: 74,
            height: 70,
            child: Image.asset(
              'assets/images/xt/'
              'tiger_with_mic_singing.png',
              fit: BoxFit.contain,
              alignment: Alignment.bottomRight,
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
  // STATES
  // =========================================================

  Widget _buildLoadingState() {
    return Column(
      children: List.generate(3, (index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            width: double.infinity,
            height: 100,
            decoration: BoxDecoration(
              color: ARModuleColors.cameraPlaceholder,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildErrorState() {
    return _buildMessageState(
      icon: Icons.error_outline_rounded,
      title: 'Unable to load audio guide',
      message: _controller.errorMessage ?? 'Please try again later.',
    );
  }

  Widget _buildEmptyState() {
    return _buildMessageState(
      icon: Icons.headphones_outlined,
      title: 'Audio stories coming soon',
      message: 'Historical stories are not available yet for this landmark.',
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
          Icon(icon, size: 34, color: ARModuleColors.indicatorBlue),

          const SizedBox(height: 9),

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
      decoration: BoxDecoration(
        color: ARModuleColors.cameraPlaceholder,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 26,
          color: ARModuleColors.iconBlue,
        ),
      ),
    );
  }

  // =========================================================
  // VOICE SELECTION SHEET
  // =========================================================

  void _showVoiceSelectionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),

              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8DDE7),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),

              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Icon(
                      Icons.record_voice_over_rounded,
                      color: ARModuleColors.indicatorBlue,
                      size: 22,
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: Text(
                        'Choose a Voice · '
                        '${_controller.selectedLanguageName}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ARModuleColors.titleBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 5),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Available voices depend on your device and installed TTS languages.',
                    style: TextStyle(
                      fontSize: 10,
                      color: ARModuleColors.descriptionGrey,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              const Divider(height: 1),

              Flexible(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 22),
                  children: [
                    _buildVoiceOption(
                      voiceKey: 'default',
                      title: 'Default Voice',
                      subtitle:
                          'Use the system recommended '
                          '${_controller.selectedLanguageName} voice',
                      selected: _controller.isUsingDefaultVoice,
                    ),

                    if (_controller.availableVoices.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
                        child: Text(
                          'No additional '
                          '${_controller.selectedLanguageName} '
                          'voices were found on this device.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            height: 1.4,
                            color: ARModuleColors.descriptionGrey,
                          ),
                        ),
                      ),

                    ...List.generate(_controller.availableVoices.length, (
                      index,
                    ) {
                      final voice = _controller.availableVoices[index];

                      final String voiceKey = _controller.getVoiceKey(voice);

                      final bool selected =
                          voiceKey == _controller.selectedVoiceKey;

                      return _buildVoiceOption(
                        voiceKey: voiceKey,
                        title: _controller.getVoiceDisplayName(voice),
                        subtitle: _controller.getVoiceDescription(voice),
                        selected: selected,
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // VOICE OPTION
  // =========================================================

  Widget _buildVoiceOption({
    required String voiceKey,
    required String title,
    required String subtitle,
    required bool selected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? ARModuleColors.paleBlueBackground
            : ARModuleColors.white,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () async {
            Navigator.pop(context);

            await _controller.changeVoice(voiceKey);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected
                    ? ARModuleColors.primaryBlue
                    : ARModuleColors.indicatorInactive,
                width: selected ? 1.3 : 0.7,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? ARModuleColors.primaryBlue
                        : ARModuleColors.paleBlueBackground,
                  ),
                  child: Icon(
                    Icons.record_voice_over_rounded,
                    size: 21,
                    color: selected
                        ? ARModuleColors.white
                        : ARModuleColors.indicatorBlue,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: ARModuleColors.titleBlue,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9,
                          height: 1.3,
                          color: ARModuleColors.descriptionGrey,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 22,
                    color: ARModuleColors.primaryBlue,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 21,
                    color: ARModuleColors.mutedText,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}