import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';

import '../services/place_explore_service.dart';
import '../services/transport_multi_destination_service.dart';

import '../widgets/reminder_error_dialog.dart';

import '../views/transport_multi_destination_route_details_page.dart';
import '../views/ar_heritage_home_page.dart';

class PlaceDetailPage extends StatefulWidget {
  final ExplorePlace place;
  final double? currentLatitude;
  final double? currentLongitude;

  const PlaceDetailPage({
    super.key,
    required this.place,
    this.currentLatitude,
    this.currentLongitude,
  });

  @override
  State<PlaceDetailPage> createState() => _PlaceDetailPageState();
}

class _PlaceDetailPageState extends State<PlaceDetailPage> {
  // =========================================================
  // COLORS
  // =========================================================

  static const Color navy = Color(0xFF102257);
  static const Color blue = Color(0xFF2E7CF6);

  static const Color green = Color(0xFF2FB866);
  static const Color orange = Color(0xFFFFA61B);
  static const Color purple = Color(0xFF9566F8);

  static const Color grey = Color(0xFF75809A);

  static const Color pageBackground = Color(0xFFFAFBFE);
  static const Color border = Color(0xFFE5EAF2);

  static const Color paleBlue = Color(0xFFEAF3FF);
  static const Color paleGreen = Color(0xFFEAF8EF);
  static const Color paleOrange = Color(0xFFFFF4E5);
  static const Color palePurple = Color(0xFFF3EDFF);

  // =========================================================
  // SERVICES
  // =========================================================

  final PlaceExploreService service = PlaceExploreService();

  final TransportMultiDestinationService _transportMultiDestinationService =
      TransportMultiDestinationService();

  final SupabaseClient _supabase = Supabase.instance.client;

  // =========================================================
  // MAP
  // =========================================================

  String get _geoapifyKey => (dotenv.env['GEOAPIFY_API_KEY'] ?? '').trim();

  String get _mapTileUrl {
    if (_geoapifyKey.isNotEmpty) {
      return 'https://maps.geoapify.com/v1/tile/osm-bright/'
          '{z}/{x}/{y}.png?apiKey=$_geoapifyKey';
    }

    return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  }

  String get _mapUserAgent => 'com.malaysiago.malaysia_go_application';

  // =========================================================
  // STATE
  // =========================================================

  bool loading = true;

  bool _transportLoading = false;

  bool _checkingArAvailability = false;

  List<Map<String, dynamic>> opening = [];

  List<Map<String, dynamic>> prices = [];

  List<ExplorePlace> nearby = [];

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _loadExtras();
  }

  // =========================================================
  // LOAD EXTRAS
  // =========================================================

  Future<void> _loadExtras() async {
    try {
      final hours = await service.loadOpeningHours(widget.place.id);

      final priceRows = await service.loadPrices(widget.place.id);

      final nearbyPlaces = await service.loadNearbyPlaces(
        place: widget.place,
        currentLatitude: widget.currentLatitude,
        currentLongitude: widget.currentLongitude,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        opening = hours;
        prices = priceRows;
        nearby = nearbyPlaces;
        loading = false;
      });
    } catch (e) {
      debugPrint('Place detail loading error: $e');

      if (!mounted) {
        return;
      }

      setState(() {
        loading = false;
      });
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final ExplorePlace place = widget.place;

    return Scaffold(
      backgroundColor: pageBackground,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadExtras,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _buildBackButton(),

              const SizedBox(height: 6),

              _buildHero(),

              const SizedBox(height: 14),

              if (place.description.trim().isNotEmpty) ...[
                _buildDescription(),

                const SizedBox(height: 14),
              ],

              _buildVisitorInfo(),

              const SizedBox(height: 14),

              _buildLocationCard(),

              const SizedBox(height: 20),

              _buildSectionTitle('Navigate to...'),

              const SizedBox(height: 9),

              Row(
                children: [
                  Expanded(
                    child: _buildNavigationCard(
                      icon: Icons.map_rounded,
                      title: 'Google Maps',
                      subtitle: 'Best for driving',
                      foreground: blue,
                      background: paleBlue,
                      onTap: _openGoogleMaps,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: _buildNavigationCard(
                      icon: Icons.navigation_rounded,
                      title: 'Open Waze',
                      subtitle: 'Live traffic',
                      foreground: purple,
                      background: palePurple,
                      onTap: _openWaze,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              _buildTransportCard(),

              const SizedBox(height: 20),

              _buildNearbySection(),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // BACK BUTTON
  // =========================================================

  Widget _buildBackButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            Navigator.maybePop(context);
          },
          child: Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: border),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: navy,
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // HERO
  // =========================================================

  Widget _buildHero() {
    final ExplorePlace place = widget.place;

    return SizedBox(
      height: 375,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // =====================================================
          // HERO IMAGE
          // =====================================================

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: SizedBox(
                height: 275,
                child: place.imageUrl.isNotEmpty
                    ? Image.network(
                        place.imageUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return _fallbackImage();
                        },
                      )
                    : _fallbackImage(),
              ),
            ),
          ),

          // =====================================================
          // SOFT IMAGE GRADIENT
          // =====================================================
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 275,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.02),
                      Colors.black.withOpacity(0.10),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // =====================================================
          // SCAN AR BUTTON
          // =====================================================
          Positioned(top: 14, right: 14, child: _buildScanArButton()),

          // =====================================================
          // OVERLAPPING WHITE INFO CARD
          // =====================================================
          Positioned(
            top: 226,
            left: 13,
            right: 13,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border.withOpacity(0.8)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.09),
                    blurRadius: 20,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 17, 16, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // =============================================
                    // NAME + RATING
                    // =============================================

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                place.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: navy,
                                  fontSize: 22,
                                  height: 1.05,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                _areaName(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: navy,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (place.rating != null) ...[
                          const SizedBox(width: 10),

                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: orange,
                                    size: 23,
                                  ),

                                  const SizedBox(width: 3),

                                  Text(
                                    place.rating!.toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: navy,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),

                              if (_reviewText().isNotEmpty) ...[
                                const SizedBox(height: 1),

                                Text(
                                  _reviewText(),
                                  style: const TextStyle(
                                    color: grey,
                                    fontSize: 7,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 8),

                    // =============================================
                    // CATEGORY BADGE
                    // =============================================
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: paleBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.account_balance_outlined,
                            color: blue,
                            size: 10,
                          ),

                          const SizedBox(width: 4),

                          Text(
                            place.categoryLabel,
                            style: const TextStyle(
                              color: blue,
                              fontSize: 8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // =============================================
                    // DISTANCE + OPEN STATUS
                    // =============================================
                    Row(
                      children: [
                        if (place.distanceKm != null)
                          Expanded(
                            child: _buildHeroInfo(
                              icon: Icons.location_on_outlined,
                              title:
                                  '${place.distanceKm!.toStringAsFixed(1)} km',
                              subtitle: 'from you',
                              color: blue,
                            ),
                          ),

                        if (place.distanceKm != null &&
                            _todayHoursText().isNotEmpty)
                          Container(
                            width: 1,
                            height: 32,
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            color: border,
                          ),

                        if (_todayHoursText().isNotEmpty)
                          Expanded(
                            child: _buildHeroInfo(
                              icon: Icons.schedule_rounded,
                              title: _isClosedToday() ? 'Closed' : 'Open',
                              subtitle: _todayHoursText(),
                              color: _isClosedToday()
                                  ? Colors.redAccent
                                  : green,
                            ),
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
    );
  }

  // =========================================================
  // SCAN AR BUTTON
  // =========================================================

  Widget _buildScanArButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _checkingArAvailability ? null : _openArScanner,
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: blue,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.14),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: _checkingArAvailability
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.view_in_ar_rounded,
                      color: Colors.white,
                      size: 22,
                    ),

                    SizedBox(height: 2),

                    Text(
                      'Scan AR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 7.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // =========================================================
  // OPEN AR SCANNER
  // =========================================================

  Future<void> _openArScanner() async {
    if (_checkingArAvailability) {
      return;
    }

    setState(() {
      _checkingArAvailability = true;
    });

    try {
      // =====================================================
      // CHECK WHETHER THIS PLACE EXISTS IN THE TRAINED /
      // ACTIVE HISTORICAL PLACE LIST
      // =====================================================

      final Map<String, dynamic>? historicalPlace = await _supabase
          .from('historical_places')
          .select('id, place_id, recognition_label, is_active')
          .eq('place_id', widget.place.id)
          .eq('is_active', true)
          .maybeSingle();

      if (!mounted) {
        return;
      }

      setState(() {
        _checkingArAvailability = false;
      });

      // =====================================================
      // PLACE IS NOT SUPPORTED BY AR
      // =====================================================

      if (historicalPlace == null) {
        await showReminderErrorDialog(
          context: context,
          title: 'AR Scan Unavailable',
          message:
              'AR landmark scanning is not available for this place yet. '
              'Please choose a supported heritage landmark.',
          primaryLabel: 'Place',
          primaryValue: widget.place.name,
          buttonText: 'Got It',
        );

        return;
      }

      // =====================================================
      // PLACE IS SUPPORTED -> OPEN AR CAMERA
      // =====================================================

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) {
            return const ARHeritageHomePage();
          },
        ),
      );
    } catch (e) {
      debugPrint('AR availability check error: $e');

      if (!mounted) {
        return;
      }

      setState(() {
        _checkingArAvailability = false;
      });

      await showReminderErrorDialog(
        context: context,
        title: 'Unable to Open AR',
        message:
            'We could not check AR availability right now. '
            'Please try again.',
        buttonText: 'Try Again',
      );
    }
  }

  // =========================================================
  // HERO INFO
  // =========================================================

  Widget _buildHeroInfo({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),

        const SizedBox(width: 6),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 1),

              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: grey, fontSize: 7.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // DESCRIPTION
  // =========================================================

  Widget _buildDescription() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        widget.place.description,
        style: const TextStyle(color: navy, fontSize: 11, height: 1.55),
      ),
    );
  }

  // =========================================================
  // VISITOR INFO
  // =========================================================

  Widget _buildVisitorInfo() {
    final String fee = _feeText();

    final dynamic visitMinutes = widget.place.raw['average_visit_minutes'];

    final String hours = _todayHoursText();

    final List<_VisitorInfoData> items = [];

    if (hours.isNotEmpty) {
      items.add(
        _VisitorInfoData(
          icon: Icons.wb_sunny_outlined,
          label: 'Opening',
          value: hours,
          color: orange,
          background: paleOrange,
        ),
      );
    }

    if (fee.isNotEmpty) {
      items.add(
        _VisitorInfoData(
          icon: Icons.confirmation_number_outlined,
          label: 'Entrance Fee',
          value: fee,
          color: green,
          background: paleGreen,
        ),
      );
    }

    if (visitMinutes != null) {
      items.add(
        _VisitorInfoData(
          icon: Icons.timer_outlined,
          label: 'Visit Time',
          value: '$visitMinutes min',
          color: purple,
          background: palePurple,
        ),
      );
    }

    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: border),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline_rounded, color: blue, size: 18),

            SizedBox(width: 8),

            Expanded(
              child: Text(
                'Visitor information is not available yet.',
                style: TextStyle(color: grey, fontSize: 9.5),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Expanded(child: _buildVisitorInfoItem(items[i])),

            if (i < items.length - 1)
              Container(width: 1, height: 45, color: border),
          ],
        ],
      ),
    );
  }

  Widget _buildVisitorInfoItem(_VisitorInfoData item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: BoxDecoration(
              color: item.background,
              shape: BoxShape.circle,
            ),
            child: Icon(item.icon, color: item.color, size: 17),
          ),

          const SizedBox(height: 5),

          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: navy,
              fontSize: 8.2,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 2),

          Text(
            item.value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: grey, fontSize: 7.3, height: 1.2),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LOCATION
  // =========================================================

  Widget _buildLocationCard() {
    final double? lat = widget.place.latitude;

    final double? lng = widget.place.longitude;

    return Container(
      height: 108,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 8, 11),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.location_on_rounded, color: blue, size: 17),

                      SizedBox(width: 5),

                      Text(
                        'Location',
                        style: TextStyle(
                          color: navy,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 7),

                  Text(
                    widget.place.address.trim().isNotEmpty
                        ? widget.place.address
                        : _areaName(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: grey,
                      fontSize: 8.3,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (lat != null && lng != null)
            SizedBox(
              width: 148,
              child: ClipRRect(
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(17),
                ),
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(lat, lng),
                    initialZoom: 15,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _mapTileUrl,
                      userAgentPackageName: _mapUserAgent,
                      maxZoom: 20,
                    ),

                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(lat, lng),
                          width: 36,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              color: purple.withOpacity(0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: purple,
                              size: 28,
                            ),
                          ),
                        ),
                      ],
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
  // SECTION TITLE
  // =========================================================

  Widget _buildSectionTitle(String title, {String? action}) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: navy,
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
          ),
        ),

        const Spacer(),

        if (action != null)
          Text(
            action,
            style: const TextStyle(
              color: blue,
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }

  // =========================================================
  // NAVIGATION CARD
  // =========================================================

  Widget _buildNavigationCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color foreground,
    required Color background,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: foreground, size: 20),
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 9.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: grey, fontSize: 7.4),
                    ),
                  ],
                ),
              ),

              const Icon(Icons.chevron_right_rounded, color: navy, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TRANSPORT CARD
  // =========================================================

  Widget _buildTransportCard() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _transportLoading ? null : _openTransitOptions,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: paleBlue,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: _transportLoading
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: blue,
                        ),
                      )
                    : const Icon(
                        Icons.directions_bus_rounded,
                        color: blue,
                        size: 21,
                      ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _transportLoading
                          ? 'Finding Transportation...'
                          : 'View Transportation Options',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      _transportLoading
                          ? 'Preparing the best routes'
                          : 'Walk, Public Transport & More',
                      style: const TextStyle(color: grey, fontSize: 7.5),
                    ),
                  ],
                ),
              ),

              if (!_transportLoading)
                const Icon(Icons.chevron_right_rounded, color: navy, size: 19),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TRANSPORTATION OPTIONS
  // =========================================================

  Future<void> _openTransitOptions() async {
    if (_transportLoading) {
      return;
    }

    final ExplorePlace place = widget.place;

    // =======================================================
    // CHECK CURRENT LOCATION
    // =======================================================

    final double? originLatitude = widget.currentLatitude;

    final double? originLongitude = widget.currentLongitude;

    if (originLatitude == null || originLongitude == null) {
      _showMessage('Your current location is not available.');

      return;
    }

    // =======================================================
    // CHECK DESTINATION
    // =======================================================

    final double? destinationLatitude = place.latitude;

    final double? destinationLongitude = place.longitude;

    if (destinationLatitude == null || destinationLongitude == null) {
      _showMessage('Location information is not available for this place.');

      return;
    }

    setState(() {
      _transportLoading = true;
    });

    try {
      // =====================================================
      // FROM = USER CURRENT LOCATION
      // =====================================================

      final TransportLocationModel from = TransportLocationModel(
        name: 'Your Location',
        latitude: originLatitude,
        longitude: originLongitude,
      );

      // =====================================================
      // TO = CURRENT PLACE
      // =====================================================

      final TransportLocationModel to = TransportLocationModel(
        name: place.name,
        latitude: destinationLatitude,
        longitude: destinationLongitude,
      );

      // =====================================================
      // GET EXISTING TRANSPORT MODULE OPTIONS
      // =====================================================

      final List<TransportRecommendationModel> recommendations =
          await _transportMultiDestinationService.recommendationService
              .getRecommendations(
                originLatitude: from.latitude,
                originLongitude: from.longitude,
                destinationLatitude: to.latitude,
                destinationLongitude: to.longitude,
              );

      if (recommendations.isEmpty) {
        throw Exception('No transportation option was found.');
      }

      // =====================================================
      // DEFAULT RECOMMENDED OPTION
      // =====================================================

      final TransportRecommendationModel selected = recommendations.first;

      // =====================================================
      // BUILD MAP DATA
      // =====================================================

      final selectedMapData = await _transportMultiDestinationService
          .buildRecommendationMap(from: from, to: to, recommendation: selected);

      // =====================================================
      // PACKAGE AS SINGLE LEG
      // =====================================================

      final TransportMultiDestinationLeg leg = TransportMultiDestinationLeg(
        index: 0,
        from: from,
        to: to,
        recommendations: recommendations,
        selectedRecommendation: selected,
        selectedMapData: selectedMapData,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _transportLoading = false;
      });

      // =====================================================
      // OPEN EXISTING TRANSPORT UI
      // =====================================================

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) {
            return TransportMultiDestinationRouteDetailsPage(leg: leg);
          },
        ),
      );
    } catch (e) {
      debugPrint('Place Detail transportation error: $e');

      if (!mounted) {
        return;
      }

      setState(() {
        _transportLoading = false;
      });

      _showMessage('Unable to load transportation options. Please try again.');
    }
  }

  // =========================================================
  // NEARBY
  // =========================================================

  Widget _buildNearbySection() {
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Nearby Highlights',
          action: nearby.isEmpty ? null : '${nearby.length} nearby',
        ),

        const SizedBox(height: 9),

        if (nearby.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: const Column(
              children: [
                Icon(Icons.explore_outlined, color: blue, size: 27),

                SizedBox(height: 6),

                Text(
                  'No nearby places available.',
                  style: TextStyle(color: grey, fontSize: 9),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 178,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: nearby.length,
              separatorBuilder: (context, index) {
                return const SizedBox(width: 10);
              },
              itemBuilder: (context, index) {
                return _buildNearbyCard(nearby[index]);
              },
            ),
          ),
      ],
    );
  }

  // =========================================================
  // NEARBY CARD
  // =========================================================

  Widget _buildNearbyCard(ExplorePlace place) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) {
                return PlaceDetailPage(
                  place: place,
                  currentLatitude: widget.currentLatitude,
                  currentLongitude: widget.currentLongitude,
                );
              },
            ),
          );
        },
        child: Container(
          width: 142,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 92,
                  child: place.imageUrl.isNotEmpty
                      ? Image.network(
                          place.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _fallbackImage();
                          },
                        )
                      : _fallbackImage(),
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: navy,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        place.categoryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: grey, fontSize: 7),
                      ),

                      const Spacer(),

                      Row(
                        children: [
                          if (place.distanceKm != null) ...[
                            const Icon(
                              Icons.location_on_outlined,
                              color: blue,
                              size: 11,
                            ),

                            const SizedBox(width: 2),

                            Expanded(
                              child: Text(
                                '${place.distanceKm!.toStringAsFixed(1)} km',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: blue,
                                  fontSize: 7.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],

                          if (place.rating != null) ...[
                            const Icon(
                              Icons.star_rounded,
                              color: orange,
                              size: 11,
                            ),

                            const SizedBox(width: 2),

                            Text(
                              place.rating!.toStringAsFixed(1),
                              style: const TextStyle(
                                color: navy,
                                fontSize: 7.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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
  // AREA NAME
  // =========================================================

  String _areaName() {
    final Map<String, dynamic> raw = widget.place.raw;

    final String areaName = (raw['area_name'] ?? '').toString().trim();

    if (areaName.isNotEmpty) {
      return areaName;
    }

    final String locality = (raw['locality'] ?? '').toString().trim();

    if (locality.isNotEmpty) {
      return locality;
    }

    final String city = (raw['city'] ?? '').toString().trim();

    if (city.isNotEmpty) {
      return city;
    }

    return widget.place.categoryLabel;
  }

  // =========================================================
  // REVIEW TEXT
  // =========================================================

  String _reviewText() {
    final Map<String, dynamic> raw = widget.place.raw;

    final dynamic reviewRaw =
        raw['review_count'] ??
        raw['reviews_count'] ??
        raw['user_ratings_total'];

    if (reviewRaw == null) {
      return '';
    }

    final int? count = int.tryParse(reviewRaw.toString());

    if (count == null) {
      return '';
    }

    return '($count reviews)';
  }

  // =========================================================
  // OPENING HOURS
  // =========================================================

  String _todayHoursText() {
    if (opening.isEmpty) {
      return '';
    }

    final int today = DateTime.now().weekday % 7;

    for (final row in opening) {
      final dynamic rawDay = row['day_of_week'];

      int? day;

      if (rawDay is num) {
        day = rawDay.toInt();
      } else {
        day = int.tryParse(rawDay?.toString() ?? '');
      }

      if (day == null || day != today) {
        continue;
      }

      if (row['is_closed'] == true) {
        return 'Closed today';
      }

      final String open = (row['open_time'] ?? '').toString().trim();

      final String close = (row['close_time'] ?? '').toString().trim();

      if (open.isNotEmpty && close.isNotEmpty) {
        return '${_formatTime(open)} – ${_formatTime(close)}';
      }
    }

    return '';
  }

  bool _isClosedToday() {
    return _todayHoursText().toLowerCase().contains('closed');
  }

  // =========================================================
  // FORMAT TIME
  // =========================================================

  String _formatTime(String time) {
    try {
      final List<String> parts = time.split(':');

      if (parts.length < 2) {
        return time;
      }

      int hour = int.parse(parts[0]);

      final String minute = parts[1];

      final String period = hour >= 12 ? 'PM' : 'AM';

      if (hour == 0) {
        hour = 12;
      } else if (hour > 12) {
        hour -= 12;
      }

      return '$hour:$minute $period';
    } catch (_) {
      return time;
    }
  }

  // =========================================================
  // FEE
  // =========================================================

  String _feeText() {
    if (prices.isNotEmpty) {
      for (final row in prices) {
        for (final key in const [
          'price',
          'amount',
          'adult_price',
          'ticket_price',
        ]) {
          final dynamic value = row[key];

          if (value == null) {
            continue;
          }

          final double? parsed = double.tryParse(value.toString());

          if (parsed != null) {
            return 'RM ${parsed.toStringAsFixed(parsed % 1 == 0 ? 0 : 2)}';
          }
        }
      }
    }

    final double? fee = widget.place.entryFee;

    if (fee != null) {
      return 'RM ${fee.toStringAsFixed(fee % 1 == 0 ? 0 : 2)}';
    }

    return '';
  }

  // =========================================================
  // GOOGLE MAPS
  // =========================================================

  Future<void> _openGoogleMaps() async {
    final ExplorePlace place = widget.place;

    late final Uri uri;

    if (place.latitude != null && place.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/'
        '?api=1'
        '&destination=${place.latitude},${place.longitude}',
      );
    } else {
      uri = Uri.parse(
        'https://www.google.com/maps/search/'
        '?api=1'
        '&query=${Uri.encodeComponent(place.name)}',
      );
    }

    await _launch(uri);
  }

  // =========================================================
  // WAZE
  // =========================================================

  Future<void> _openWaze() async {
    final ExplorePlace place = widget.place;

    late final Uri uri;

    if (place.latitude != null && place.longitude != null) {
      uri = Uri.parse(
        'https://waze.com/ul'
        '?ll=${place.latitude},${place.longitude}'
        '&navigate=yes',
      );
    } else {
      uri = Uri.parse(
        'https://waze.com/ul'
        '?q=${Uri.encodeComponent(place.name)}'
        '&navigate=yes',
      );
    }

    await _launch(uri);
  }

  // =========================================================
  // URL LAUNCH
  // =========================================================

  Future<void> _launch(Uri uri) async {
    final bool success = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!success && mounted) {
      _showMessage('Unable to open navigation.');
    }
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  // =========================================================
  // FALLBACK IMAGE
  // =========================================================

  Widget _fallbackImage() {
    return Container(
      color: paleBlue,
      alignment: Alignment.center,
      child: const Icon(Icons.account_balance_rounded, color: blue, size: 42),
    );
  }
}

// ===========================================================
// VISITOR INFO DATA
// ===========================================================

class _VisitorInfoData {
  final IconData icon;

  final String label;

  final String value;

  final Color color;

  final Color background;

  const _VisitorInfoData({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.background,
  });
}