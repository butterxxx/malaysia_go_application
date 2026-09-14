import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/related_heritage_controller.dart';

import '../models/heritage_place.dart';
import '../models/historical_place.dart';
import '../models/related_heritage_recommendation.dart';

import '../services/heritage_place_service.dart';
import '../services/place_explore_service.dart';

import '../utils/ar_module_colors.dart';

import '../../place_detail_page.dart';

class RelatedHeritagePage extends StatefulWidget {
  final HeritagePlace place;
  final HistoricalPlace historicalPlace;

  const RelatedHeritagePage({
    super.key,
    required this.place,
    required this.historicalPlace,
  });

  @override
  State<RelatedHeritagePage> createState() => _RelatedHeritagePageState();
}

class _RelatedHeritagePageState extends State<RelatedHeritagePage> {
  // =========================================================
  // CONTROLLER
  // =========================================================

  late final RelatedHeritageController _controller;

  // =========================================================
  // SERVICES
  // =========================================================

  late final HeritagePlaceService _placeService;

  final SupabaseClient _supabase = Supabase.instance.client;

  // =========================================================
  // CURRENT PLACE IMAGE
  // =========================================================

  String? _currentPlaceImageUrl;

  // =========================================================
  // PLACE DETAIL NAVIGATION
  // =========================================================

  bool _isOpeningPlaceDetail = false;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _controller = RelatedHeritageController();

    _placeService = HeritagePlaceService();

    _currentPlaceImageUrl = _placeService.getPlaceImageUrl(widget.place);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadRecommendations(currentPlaceId: widget.place.id);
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
            child: RefreshIndicator(
              onRefresh: _controller.refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),

                    const SizedBox(height: 12),

                    _buildCurrentLandmarkCard(),

                    const SizedBox(height: 12),

                    _buildRecommendationIntro(),

                    const SizedBox(height: 16),

                    _buildRecommendationContent(),
                  ],
                ),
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
            'Related Heritage Recommendations',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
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
  // CURRENT LANDMARK
  // =========================================================

  Widget _buildCurrentLandmarkCard() {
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
          _buildCurrentLandmarkImage(),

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
                        _currentLocationText(),
                        style: const TextStyle(
                          fontSize: 9.5,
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
                    color: ARModuleColors.paleBlueBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 12,
                        color: ARModuleColors.indicatorBlue,
                      ),

                      SizedBox(width: 5),

                      Text(
                        'Based on your current landmark',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: ARModuleColors.titleBlue,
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

  Widget _buildCurrentLandmarkImage() {
    if (_currentPlaceImageUrl == null || _currentPlaceImageUrl!.isEmpty) {
      return _imagePlaceholder(width: 92, height: 75);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        _currentPlaceImageUrl!,
        width: 92,
        height: 75,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _imagePlaceholder(width: 92, height: 75);
        },
      ),
    );
  }

  String _currentLocationText() {
    final List<String> location = [widget.place.city];

    final String? state = widget.place.state;

    if (state != null && state.trim().isNotEmpty) {
      location.add(state.trim());
    }

    return location.join(', ');
  }

  // =========================================================
  // INTRO
  // =========================================================

  Widget _buildRecommendationIntro() {
    return Container(
      width: double.infinity,
      height: 105,
      decoration: BoxDecoration(
        color: ARModuleColors.lightBlueBackground,
        borderRadius: BorderRadius.circular(17),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            Positioned(
              left: -4,
              bottom: -8,
              child: IgnorePointer(
                child: Row(
                  children: [
                    Icon(
                      Icons.eco_rounded,
                      size: 48,
                      color: const Color(0xFF9EDB62),
                    ),

                    Transform.translate(
                      offset: const Offset(-14, 6),
                      child: Icon(
                        Icons.eco_rounded,
                        size: 58,
                        color: const Color(0xFFB7E66F),
                      ),
                    ),

                    Transform.translate(
                      offset: const Offset(-28, 2),
                      child: Icon(
                        Icons.eco_rounded,
                        size: 42,
                        color: const Color(0xFF89CE4F),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              left: 4,
              bottom: 0,
              child: IgnorePointer(
                child: SizedBox(
                  width: 110,
                  height: 95,
                  child: Image.asset(
                    'assets/images/xt/tiger_holding_map.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomLeft,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),

            const Positioned(
              left: 138,
              right: 14,
              top: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Explore more\n'
                    'heritage nearby! ✨',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: ARModuleColors.titleBlue,
                    ),
                  ),

                  SizedBox(height: 6),

                  Text(
                    'Here are related attractions\n'
                    'selected for you.',
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.35,
                      color: ARModuleColors.descriptionGrey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CONTENT STATE
  // =========================================================

  Widget _buildRecommendationContent() {
    if (_controller.isLoading) {
      return _buildLoadingState();
    }

    if (_controller.hasError) {
      return _buildErrorState();
    }

    if (!_controller.hasRecommendations) {
      return _buildEmptyState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Recommended for You'),

        const SizedBox(height: 10),

        ...List.generate(_controller.recommendedForYou.length, (index) {
          final recommendation = _controller.recommendedForYou[index];

          return Padding(
            padding: EdgeInsets.only(
              bottom: index == _controller.recommendedForYou.length - 1
                  ? 0
                  : 10,
            ),
            child: _buildMainRecommendationCard(recommendation),
          );
        }),

        if (_controller.moreHeritage.isNotEmpty) ...[
          const SizedBox(height: 18),

          _buildSectionTitle('More Heritage to Explore'),

          const SizedBox(height: 10),

          _buildMoreHeritageGrid(),

          const SizedBox(height: 16),

          _buildTipSection(),
        ],
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: ARModuleColors.titleBlue,
          ),
        ),

        const SizedBox(height: 4),

        Container(
          width: 58,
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
  // MAIN RECOMMENDATION CARD
  // =========================================================

  Widget _buildMainRecommendationCard(
    RelatedHeritageRecommendation recommendation,
  ) {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        // =====================================================
        // OPEN REAL PLACE DETAIL PAGE
        // =====================================================
        onTap: _isOpeningPlaceDetail
            ? null
            : () {
                _openPlaceDetail(recommendation);
              },

        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
              width: 0.7,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildRecommendationImage(recommendation, width: 105, height: 92),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildThemeBadge(recommendation),

                    const SizedBox(height: 5),

                    Text(
                      recommendation.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: ARModuleColors.titleBlue,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 11,
                          color: ARModuleColors.descriptionGrey,
                        ),

                        const SizedBox(width: 3),

                        Expanded(
                          child: Text(
                            _recommendationLocation(recommendation),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 8.5,
                              color: ARModuleColors.descriptionGrey,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _sharedThemeText(recommendation),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 8.5,
                        height: 1.3,
                        color: ARModuleColors.descriptionGrey,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(
                          Icons.directions_walk_rounded,
                          size: 11,
                          color: ARModuleColors.indicatorBlue,
                        ),

                        const SizedBox(width: 4),

                        Text(
                          '${recommendation.distanceKm.toStringAsFixed(1)} km away',
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: ARModuleColors.indicatorBlue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 5),

              Align(
                alignment: Alignment.center,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: ARModuleColors.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: ARModuleColors.white,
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
  // MORE HERITAGE GRID
  // =========================================================

  Widget _buildMoreHeritageGrid() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(_controller.moreHeritage.length, (index) {
        final recommendation = _controller.moreHeritage[index];

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index == 0 && _controller.moreHeritage.length > 1 ? 6 : 0,
              left: index == 1 ? 6 : 0,
            ),
            child: _buildSmallRecommendationCard(recommendation),
          ),
        );
      }),
    );
  }

  Widget _buildSmallRecommendationCard(
    RelatedHeritageRecommendation recommendation,
  ) {
    return Material(
      color: ARModuleColors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),

        // =====================================================
        // OPEN REAL PLACE DETAIL PAGE
        // =====================================================
        onTap: _isOpeningPlaceDetail
            ? null
            : () {
                _openPlaceDetail(recommendation);
              },

        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: ARModuleColors.indicatorInactive,
              width: 0.7,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildRecommendationImage(
                recommendation,
                width: double.infinity,
                height: 90,
              ),

              const SizedBox(height: 7),

              _buildThemeBadge(recommendation),

              const SizedBox(height: 5),

              Text(
                recommendation.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: ARModuleColors.titleBlue,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                _recommendationLocation(recommendation),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8,
                  color: ARModuleColors.descriptionGrey,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                '${recommendation.distanceKm.toStringAsFixed(1)} km away',
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  color: ARModuleColors.indicatorBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // IMAGE
  // =========================================================

  Widget _buildRecommendationImage(
    RelatedHeritageRecommendation recommendation, {
    required double width,
    required double height,
  }) {
    final String? imageUrl = recommendation.imageUrl;

    if (imageUrl == null || imageUrl.isEmpty) {
      return _imagePlaceholder(width: width, height: height);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _imagePlaceholder(width: width, height: height);
        },
      ),
    );
  }

  Widget _imagePlaceholder({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ARModuleColors.cameraPlaceholder,
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Center(
        child: Icon(
          Icons.account_balance_rounded,
          size: 28,
          color: ARModuleColors.iconBlue,
        ),
      ),
    );
  }

  // =========================================================
  // BADGE
  // =========================================================

  Widget _buildThemeBadge(RelatedHeritageRecommendation recommendation) {
    final int count = recommendation.sharedThemes.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: ARModuleColors.paleBlueBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count Shared '
        '${count == 1 ? 'Theme' : 'Themes'}',
        style: const TextStyle(
          fontSize: 7.8,
          fontWeight: FontWeight.w700,
          color: ARModuleColors.indicatorBlue,
        ),
      ),
    );
  }

  // =========================================================
  // TIP
  // =========================================================

  Widget _buildTipSection() {
    return Container(
      width: double.infinity,
      height: 72,
      padding: const EdgeInsets.fromLTRB(13, 7, 5, 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAE8),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            size: 21,
            color: ARModuleColors.warning,
          ),

          const SizedBox(width: 7),

          const Expanded(
            child: Text(
              'Tip: Visit nearby landmarks to unlock more heritage stories!',
              style: TextStyle(
                fontSize: 9,
                height: 1.3,
                color: ARModuleColors.titleBlue,
              ),
            ),
          ),

          Transform.translate(
            offset: const Offset(-10, 0),
            child: SizedBox(
              width: 78,
              height: 70,
              child: Image.asset(
                'assets/images/xt/tiger_holding_location.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (context, error, stackTrace) {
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
  // HELPERS
  // =========================================================

  String _recommendationLocation(RelatedHeritageRecommendation recommendation) {
    final List<String> parts = [recommendation.city];

    if (recommendation.state != null &&
        recommendation.state!.trim().isNotEmpty) {
      parts.add(recommendation.state!.trim());
    }

    return parts.join(', ');
  }

  String _sharedThemeText(RelatedHeritageRecommendation recommendation) {
    if (recommendation.sharedThemes.isEmpty) {
      return 'Related heritage attraction nearby.';
    }

    return 'Shared heritage: '
        '${recommendation.sharedThemes.join(' • ')}';
  }

  // =========================================================
  // OPEN PLACE DETAIL
  // =========================================================

  Future<void> _openPlaceDetail(
    RelatedHeritageRecommendation recommendation,
  ) async {
    if (_isOpeningPlaceDetail) {
      return;
    }

    setState(() {
      _isOpeningPlaceDetail = true;
    });

    try {
      // -------------------------------------------------------
      // LOAD THE COMPLETE PLACE FROM SUPABASE
      // -------------------------------------------------------

      final Map<String, dynamic>? placeData = await _supabase
          .from('places')
          .select()
          .eq('id', recommendation.placeId)
          .maybeSingle();

      if (!mounted) {
        return;
      }

      // -------------------------------------------------------
      // PLACE NOT FOUND
      // -------------------------------------------------------

      if (placeData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to load this place.')),
        );

        return;
      }

      final Map<String, dynamic> raw = Map<String, dynamic>.from(placeData);

      // -------------------------------------------------------
      // PREPARE PLACE IMAGE
      //
      // PlaceDetailPage / ExplorePlace expects image_url
      // or a complete HTTP image_path.
      //
      // Our places table may store:
      //
      // image_path = folder/image.jpg
      //
      // Therefore convert it to a public Supabase URL.
      // -------------------------------------------------------

      final String imageUrl = (raw['image_url'] ?? '').toString().trim();

      final String imagePath = (raw['image_path'] ?? '').toString().trim();

      if (imageUrl.isEmpty && imagePath.isNotEmpty) {
        if (imagePath.startsWith('http://') ||
            imagePath.startsWith('https://')) {
          raw['image_url'] = imagePath;
        } else {
          raw['image_url'] = _supabase.storage
              .from('place-images')
              .getPublicUrl(imagePath);
        }
      }

      // -------------------------------------------------------
      // CONVERT TO TEAMMATE'S EXPLORE PLACE MODEL
      //
      // We are USING their ExplorePlace class,
      // but NOT modifying their service.
      // -------------------------------------------------------

      final ExplorePlace explorePlace = ExplorePlace(
        raw: raw,
        distanceKm: recommendation.distanceKm,
        source: 'supabase',
      );

      if (!mounted) {
        return;
      }

      // -------------------------------------------------------
      // OPEN TEAMMATE'S PLACE DETAIL PAGE
      // -------------------------------------------------------

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) {
            return PlaceDetailPage(
              place: explorePlace,

              // Use the recognised heritage landmark
              // as the reference position.
              currentLatitude: widget.place.latitude,

              currentLongitude: widget.place.longitude,
            );
          },
        ),
      );
    } catch (e) {
      debugPrint('Failed to open place detail: $e');

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open place details.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningPlaceDetail = false;
        });
      }
    }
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
            height: 112,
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
      title: 'Unable to load recommendations',
      message: _controller.errorMessage ?? 'Please try again later.',
    );
  }

  Widget _buildEmptyState() {
    return _buildMessageState(
      icon: Icons.explore_outlined,
      title: 'No nearby heritage found',
      message: 'There are no related heritage attractions nearby yet.',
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
}