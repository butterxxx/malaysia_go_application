import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/place_explore_service.dart';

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
  State<PlaceDetailPage> createState() =>
      _PlaceDetailPageState();
}

class _PlaceDetailPageState
    extends State<PlaceDetailPage> {
  static const navy = Color(0xFF07195B);
  static const blue = Color(0xFF1478F2);
  static const green = Color(0xFF32B85E);
  static const orange = Color(0xFFFFA000);
  static const purple = Color(0xFF9C5CFF);
  static const grey = Color(0xFF74809D);

  final service = PlaceExploreService();

  String get _geoapifyKey =>
      (dotenv.env['GEOAPIFY_API_KEY'] ?? '').trim();

  String get _mapTileUrl {
    if (_geoapifyKey.isNotEmpty) {
      return 'https://maps.geoapify.com/v1/tile/osm-bright/{z}/{x}/{y}.png?apiKey=$_geoapifyKey';
    }

    return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  }

  String get _mapUserAgent =>
      'com.malaysiago.malaysia_go_application';

  bool loading = true;
  List<Map<String, dynamic>> opening = [];
  List<Map<String, dynamic>> prices = [];
  List<ExplorePlace> nearby = [];

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final hours =
    await service.loadOpeningHours(
      widget.place.id,
    );

    final priceRows =
    await service.loadPrices(
      widget.place.id,
    );

    final nearbyPlaces =
    await service.loadNearbyPlaces(
      place: widget.place,
      currentLatitude:
      widget.currentLatitude,
      currentLongitude:
      widget.currentLongitude,
    );

    if (!mounted) return;

    setState(() {
      opening = hours;
      prices = priceRows;
      nearby = nearbyPlaces;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final raw = place.raw;

    return Scaffold(
      backgroundColor:
      const Color(0xFFFBFCFF),
      body: SafeArea(
        child: ListView(
          padding:
          const EdgeInsets.fromLTRB(
            18,
            12,
            18,
            30,
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () =>
                    Navigator.maybePop(
                      context,
                    ),
                style:
                IconButton.styleFrom(
                  backgroundColor:
                  Colors.white,
                  foregroundColor: navy,
                  side: const BorderSide(
                    color:
                    Color(0xFFE7EBF3),
                  ),
                ),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _hero(),
            const SizedBox(height: 16),
            if (place.description
                .trim()
                .isNotEmpty)
              Text(
                place.description,
                style: const TextStyle(
                  color: navy,
                  fontSize: 13.5,
                  height: 1.55,
                ),
              ),
            if (place.description
                .trim()
                .isNotEmpty)
              const SizedBox(height: 18),
            _infoStrip(raw),
            const SizedBox(height: 16),
            _locationCard(),
            const SizedBox(height: 18),
            const Text(
              'Navigate to...',
              style: TextStyle(
                color: navy,
                fontSize: 17,
                fontWeight:
                FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment:
              CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _navCard(
                    icon: Icons.map_rounded,
                    title:
                    'Open Google Maps',
                    subtitle:
                    'Directions',
                    onTap:
                    _openGoogleMaps,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _navCard(
                    icon:
                    Icons.navigation_rounded,
                    title: 'Open Waze',
                    subtitle:
                    'Live traffic route',
                    onTap: _openWaze,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _transportationCard(),
            const SizedBox(height: 16),
            if (loading)
              const Center(
                child:
                CircularProgressIndicator(),
              )
            else ...[
              Row(
                children: [
                  const Text(
                    'Nearby Highlights',
                    style: TextStyle(
                      color: navy,
                      fontSize: 17,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${nearby.length} nearby',
                    style:
                    const TextStyle(
                      color: blue,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 132,
                child: nearby.isEmpty
                    ? const Center(
                  child: Text(
                    'No nearby places available.',
                    style: TextStyle(
                      color: grey,
                      fontSize: 11,
                    ),
                  ),
                )
                    : ListView.separated(
                  scrollDirection:
                  Axis.horizontal,
                  itemCount:
                  nearby.length,
                  separatorBuilder:
                      (_, __) =>
                  const SizedBox(
                    width: 10,
                  ),
                  itemBuilder:
                      (_, index) {
                    final item =
                    nearby[index];
                    return _nearbyCard(
                      item,
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    final place = widget.place;

    return Stack(
      children: [
        Column(
          children: [
            ClipRRect(
              borderRadius:
              BorderRadius.circular(28),
              child: SizedBox(
                width: double.infinity,
                height: 310,
                child:
                place.imageUrl.isNotEmpty
                    ? Image.network(
                  place.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (_, __, ___) =>
                      _fallback(),
                )
                    : _fallback(),
              ),
            ),
            const SizedBox(height: 72),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 0,
          child: Container(
            padding:
            const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
              BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(.10),
                  blurRadius: 18,
                  offset:
                  const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        place.name,
                        style:
                        const TextStyle(
                          color: navy,
                          fontSize: 25,
                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ),
                    if (place.rating != null)
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.end,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons
                                    .star_rounded,
                                color: orange,
                                size: 26,
                              ),
                              const SizedBox(
                                width: 4,
                              ),
                              Text(
                                place.rating!
                                    .toStringAsFixed(
                                  1,
                                ),
                                style:
                                const TextStyle(
                                  color: navy,
                                  fontSize: 21,
                                  fontWeight:
                                  FontWeight
                                      .w900,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  (place.raw['area_name'] ??
                      place.raw[
                      'locality'] ??
                      place.raw['city'] ??
                      place.categoryLabel)
                      .toString(),
                  style: const TextStyle(
                    color: navy,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(
                      place.categoryLabel,
                      blue,
                      const Color(
                        0xFFEAF2FF,
                      ),
                    ),
                    if (place.distanceKm != null)
                      _pill(
                        '${place.distanceKm!.toStringAsFixed(1)} km from you',
                        purple,
                        const Color(
                          0xFFF2EAFF,
                        ),
                      ),
                    if (_todayHoursText()
                        .isNotEmpty)
                      _pill(
                        _todayHoursText(),
                        green,
                        const Color(
                          0xFFEAF8EC,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoStrip(
      Map<String, dynamic> raw,
      ) {
    final fee = _feeText();
    final visitMinutes =
    raw['average_visit_minutes'];
    final website =
    (raw['website'] ?? '').toString();

    final items = <Widget>[];

    if (_todayHoursText().isNotEmpty) {
      items.add(
        _infoItem(
          Icons.schedule_rounded,
          'Hours',
          _todayHoursText(),
          orange,
        ),
      );
    }

    if (fee.isNotEmpty) {
      items.add(
        _infoItem(
          Icons.confirmation_num_rounded,
          'Entrance Fee',
          fee,
          green,
        ),
      );
    }

    if (visitMinutes != null) {
      items.add(
        _infoItem(
          Icons.timer_rounded,
          'Visit Time',
          '$visitMinutes min',
          purple,
        ),
      );
    }

    if (website.isNotEmpty) {
      items.add(
        _infoItem(
          Icons.language_rounded,
          'Website',
          'Available',
          blue,
        ),
      );
    }

    if (items.isEmpty) {
      return Container(
        padding:
        const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(20),
          border: Border.all(
            color:
            const Color(0xFFE7EBF3),
          ),
        ),
        child: const Text(
          'Additional visitor information is not available for this place yet.',
          style: TextStyle(
            color: grey,
            fontSize: 11.5,
          ),
        ),
      );
    }

    return Container(
      padding:
      const EdgeInsets.symmetric(
        vertical: 16,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color:
          const Color(0xFFE7EBF3),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0;
          i < items.length;
          i++) ...[
            Expanded(child: items[i]),
            if (i != items.length - 1)
              Container(
                width: 1,
                height: 52,
                color:
                const Color(
                  0xFFE7EBF3,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _infoItem(
      IconData icon,
      String label,
      String value,
      Color color,
      ) {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
      ),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: color,
            size: 24,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 10.5,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    color: grey,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationCard() {
    final lat = widget.place.latitude;
    final lng = widget.place.longitude;

    return Container(
      height: 128,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border: Border.all(
          color:
          const Color(0xFFE7EBF3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding:
              const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons
                            .location_on_rounded,
                        color: blue,
                        size: 22,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Location',
                        style: TextStyle(
                          color: navy,
                          fontSize: 12,
                          fontWeight:
                          FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.place.address
                        .isNotEmpty
                        ? widget.place.address
                        : 'Address not available',
                    maxLines: 3,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color: grey,
                      fontSize: 10.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (lat != null && lng != null)
            SizedBox(
              width: 170,
              child: ClipRRect(
                borderRadius:
                const BorderRadius
                    .horizontal(
                  right:
                  Radius.circular(19),
                ),
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter:
                    LatLng(lat, lng),
                    initialZoom: 15,
                    interactionOptions:
                    const InteractionOptions(
                      flags:
                      InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      _mapTileUrl,
                      userAgentPackageName:
                      _mapUserAgent,
                      maxZoom: 20,
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point:
                          LatLng(lat, lng),
                          width: 38,
                          height: 38,
                          child: const Icon(
                            Icons
                                .location_on_rounded,
                            color: purple,
                            size: 36,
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

  Widget _navCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 78,
      child: InkWell(
        onTap: onTap,
        borderRadius:
        BorderRadius.circular(18),
        child: Container(
          padding:
          const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color:
              const Color(0xFFE6EBF3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: blue,
                size: 30,
              ),
              const SizedBox(width: 10),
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
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 11.5,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style:
                      const TextStyle(
                        color: grey,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons
                    .chevron_right_rounded,
                color: navy,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _transportationCard() {
    return SizedBox(
      height: 74,
      child: InkWell(
        onTap: _openTransitOptions,
        borderRadius:
        BorderRadius.circular(18),
        child: Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color:
              const Color(0xFFE6EBF3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color:
                  const Color(0xFFEAF2FF),
                  borderRadius:
                  BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.directions_bus_rounded,
                  color: blue,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'View Transportation Options',
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style: TextStyle(
                        color: navy,
                        fontSize: 11.5,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Trains, Buses & More',
                      style: TextStyle(
                        color: grey,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: navy,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nearbyCard(
      ExplorePlace place,
      ) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PlaceDetailPage(
              place: place,
              currentLatitude:
              widget.currentLatitude,
              currentLongitude:
              widget.currentLongitude,
            ),
          ),
        );
      },
      child: SizedBox(
        width: 210,
        child: Container(
          padding:
          const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius:
            BorderRadius.circular(18),
            border: Border.all(
              color:
              const Color(0xFFE6EBF3),
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius:
                BorderRadius.circular(14),
                child: SizedBox(
                  width: 82,
                  height: 108,
                  child:
                  place.imageUrl.isNotEmpty
                      ? Image.network(
                    place.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (_, __, ___) =>
                        _fallback(),
                  )
                      : _fallback(),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    Text(
                      place.name,
                      maxLines: 2,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        color: navy,
                        fontSize: 11.5,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      place.categoryLabel,
                      style:
                      const TextStyle(
                        color: grey,
                        fontSize: 9.5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (place.distanceKm != null)
                      Row(
                        children: [
                          const Icon(
                            Icons
                                .location_on_rounded,
                            color: blue,
                            size: 14,
                          ),
                          const SizedBox(
                            width: 3,
                          ),
                          Text(
                            '${place.distanceKm!.toStringAsFixed(1)} km',
                            style:
                            const TextStyle(
                              color: blue,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(
      String text,
      Color foreground,
      Color background,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _todayHoursText() {
    if (opening.isEmpty) return '';

    final today = DateTime.now().weekday % 7;

    for (final row in opening) {
      final rawDay = row['day_of_week'];

      int? day;
      if (rawDay is num) {
        day = rawDay.toInt();
      } else {
        day = int.tryParse(
          rawDay?.toString() ?? '',
        );
      }

      if (day == null || day != today) {
        continue;
      }

      if (row['is_closed'] == true) {
        return 'Closed today';
      }

      final open =
      (row['open_time'] ?? '')
          .toString()
          .trim();
      final close =
      (row['close_time'] ?? '')
          .toString()
          .trim();

      if (open.isNotEmpty &&
          close.isNotEmpty) {
        return '$open – $close';
      }
    }

    return '';
  }

  String _feeText() {
    if (prices.isNotEmpty) {
      for (final row in prices) {
        for (final key in const [
          'price',
          'amount',
          'adult_price',
          'ticket_price',
        ]) {
          final value = row[key];
          if (value != null) {
            final parsed =
            double.tryParse(
              value.toString(),
            );
            if (parsed != null) {
              return 'RM ${parsed.toStringAsFixed(parsed % 1 == 0 ? 0 : 2)}';
            }
          }
        }
      }
    }

    final fee = widget.place.entryFee;
    if (fee != null) {
      return 'RM ${fee.toStringAsFixed(fee % 1 == 0 ? 0 : 2)}';
    }

    return '';
  }

  Future<void> _openGoogleMaps() async {
    final place = widget.place;

    final Uri uri;

    if (place.latitude != null &&
        place.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=${place.latitude},${place.longitude}',
      );
    } else {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(place.name)}',
      );
    }

    await _launch(uri);
  }

  Future<void> _openWaze() async {
    final place = widget.place;

    final Uri uri;

    if (place.latitude != null &&
        place.longitude != null) {
      uri = Uri.parse(
        'https://waze.com/ul?ll=${place.latitude},${place.longitude}&navigate=yes',
      );
    } else {
      uri = Uri.parse(
        'https://waze.com/ul?q=${Uri.encodeComponent(place.name)}&navigate=yes',
      );
    }

    await _launch(uri);
  }

  Future<void> _openTransitOptions() async {
    final place = widget.place;

    final String destination =
    place.latitude != null &&
        place.longitude != null
        ? '${place.latitude},${place.longitude}'
        : place.name;

    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
          '&destination=${Uri.encodeComponent(destination)}'
          '&travelmode=transit',
    );

    await _launch(uri);
  }

  Future<void> _launch(Uri uri) async {
    final success = await launchUrl(
      uri,
      mode:
      LaunchMode.externalApplication,
    );

    if (!success && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content:
          Text('Unable to open navigation.'),
        ),
      );
    }
  }

  Widget _fallback() {
    return Container(
      color: const Color(0xFFEAF2FF),
      child: const Icon(
        Icons.landscape_rounded,
        color: blue,
        size: 48,
      ),
    );
  }
}
