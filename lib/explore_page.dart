import 'package:flutter/material.dart';

import 'database/database_link.dart';

// ============================================================
// FESTIVAL CULTURE
//
// This file contains:
// 1. Festival model
// 2. Cultural restaurant model
// 3. Festival restaurant recommendation model
// 4. Supabase service
// 5. Festival Spotlight Card
//
// Designed for Malaysia GO Culture Discovery.
// ============================================================

class FestivalCulture {
  const FestivalCulture({
    required this.id,
    required this.slug,
    required this.name,
    required this.culture,
    required this.startDate,
    required this.endDate,
    required this.spotlightStart,
    required this.spotlightEnd,
    required this.monthNumber,
    required this.festivalDateLabel,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.foodTheme,
    required this.foodKeywords,
    required this.emoji,
    required this.themeColor,
    required this.accentColor,
    required this.priority,
    required this.isActive,
    this.bannerImageUrl,
  });

  final String id;
  final String slug;
  final String name;
  final String culture;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime? spotlightStart;
  final DateTime? spotlightEnd;
  final int monthNumber;
  final String festivalDateLabel;
  final String title;
  final String subtitle;
  final String description;
  final String foodTheme;
  final List<String> foodKeywords;
  final String emoji;
  final Color themeColor;
  final Color accentColor;
  final String? bannerImageUrl;
  final int priority;
  final bool isActive;

  factory FestivalCulture.fromMap(Map<String, dynamic> map) {
    return FestivalCulture(
      id: map['id']?.toString() ?? '',
      slug: map['slug']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      culture: map['culture']?.toString() ?? '',
      startDate: _FestivalCultureUtils.parseDate(map['start_date']),
      endDate: _FestivalCultureUtils.parseDate(map['end_date']),
      spotlightStart:
      _FestivalCultureUtils.parseNullableDate(map['spotlight_start']),
      spotlightEnd:
      _FestivalCultureUtils.parseNullableDate(map['spotlight_end']),
      monthNumber: (map['month_number'] as num?)?.toInt() ?? DateTime.now().month,
      festivalDateLabel: map['festival_date_label']?.toString() ?? '',
      title: map['title']?.toString() ?? map['name']?.toString() ?? '',
      subtitle: map['subtitle']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      foodTheme: map['food_theme']?.toString() ?? '',
      foodKeywords:
      _FestivalCultureUtils.parseStringList(map['food_keywords']),
      emoji: map['emoji']?.toString() ?? '✨',
      themeColor: _FestivalCultureUtils.parseColor(
        map['theme_color']?.toString(),
        fallback: const Color(0xFF1155F5),
      ),
      accentColor: _FestivalCultureUtils.parseColor(
        map['accent_color']?.toString(),
        fallback: const Color(0xFFFFB300),
      ),
      bannerImageUrl: map['banner_image_url']?.toString(),
      priority: (map['priority'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}

class CulturalRestaurant {
  const CulturalRestaurant({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.isActive,
    this.culture,
    this.cuisine,
    this.address,
    this.imageUrl,
    this.rating,
    this.reviewCount = 0,
    this.priceRange,
    this.halalStatus,
  });

  final String id;
  final String name;
  final String? culture;
  final String? cuisine;
  final String? address;
  final String? imageUrl;
  final double latitude;
  final double longitude;
  final double? rating;
  final int reviewCount;
  final String? priceRange;
  final String? halalStatus;
  final bool isActive;

  // ============================================================
  // LOCAL GAME MAP BUILDING ICON
  //
  // These are app assets stored in:
  // assets/images/ky/
  //
  // No database column is required. The restaurant name returned
  // from Supabase is mapped to its local game-style building icon.
  // ============================================================

  String? get mapIconAsset {
    switch (name.trim().toLowerCase()) {
    // --------------------------------------------------------
    // MID-AUTUMN FESTIVAL
    // --------------------------------------------------------
      case 'ng kee cake shop':
        return 'assets/images/ky/ng_kee_cake_shop_icon.png';

      case 'hock lok siew biscuit trading':
        return 'assets/images/ky/hock_lok_siew_biscuit_shop_icon.png';

      case 'ghee hiang':
        return 'assets/images/ky/ghee_hiang_shop_icon.png';

    // --------------------------------------------------------
    // MALAYSIA DAY
    // --------------------------------------------------------
      case 'tek sen restaurant':
        return 'assets/images/ky/tek_sen_restaurant_icon.png';

      case 'toh soon cafe':
        return 'assets/images/ky/toh_soon_cafe_icon.png';

      case 'air itam sister curry mee':
        return 'assets/images/ky/air_itam_sister_curry_mee_icon.png';

      case 'kedai makan lidiana - nasi campur':
        return 'assets/images/ky/kedai_makan_lidiana_nasi_campur_icon.png';

      case 'syazana nasi melayu':
        return 'assets/images/ky/syazana_nasi_melayu_icon.png';

      case 'jom bungkus':
        return 'assets/images/ky/jom_bungkus_icon.png';

      case 'sri ananda bahwan':
        return 'assets/images/ky/sri_ananda_bahwan_icon.png';

      case 'woodlands vegetarian restaurant':
        return 'assets/images/ky/woodlands_vegetarian_restaurant_icon.png';

      case 'passions of kerala restaurant':
        return 'assets/images/ky/passions_of_kerala_restaurant_icon.png';
    }

    return null;
  }

  factory CulturalRestaurant.fromMap(Map<String, dynamic> map) {
    return CulturalRestaurant(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      culture: map['culture']?.toString(),
      cuisine: map['cuisine']?.toString(),
      address: map['address']?.toString(),
      imageUrl: map['image_url']?.toString(),
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      rating: (map['rating'] as num?)?.toDouble(),
      reviewCount: (map['review_count'] as num?)?.toInt() ?? 0,
      priceRange: map['price_range']?.toString(),
      halalStatus: map['halal_status']?.toString(),
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}

class FestivalRestaurantRecommendation {
  const FestivalRestaurantRecommendation({
    required this.id,
    required this.festivalId,
    required this.restaurantId,
    required this.restaurant,
    required this.featuredDishes,
    required this.isFeatured,
    required this.displayOrder,
    this.culturalNote,
  });

  final String id;
  final String festivalId;
  final String restaurantId;
  final CulturalRestaurant restaurant;
  final List<String> featuredDishes;
  final String? culturalNote;
  final bool isFeatured;
  final int displayOrder;

  factory FestivalRestaurantRecommendation.fromMap(
      Map<String, dynamic> map,
      ) {
    final dynamic rawRestaurant = map['cultural_restaurants'];

    final Map<String, dynamic> restaurantMap =
    rawRestaurant is Map
        ? Map<String, dynamic>.from(rawRestaurant)
        : <String, dynamic>{};

    return FestivalRestaurantRecommendation(
      id: map['id']?.toString() ?? '',
      festivalId: map['festival_id']?.toString() ?? '',
      restaurantId: map['restaurant_id']?.toString() ?? '',
      restaurant: CulturalRestaurant.fromMap(restaurantMap),
      featuredDishes:
      _FestivalCultureUtils.parseStringList(map['featured_dishes']),
      culturalNote: map['cultural_note']?.toString(),
      isFeatured: map['is_featured'] as bool? ?? false,
      displayOrder: (map['display_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class FestivalCultureService {
  const FestivalCultureService._();

  static Future<FestivalCulture?> loadCurrentFestival({
    DateTime? date,
  }) async {
    final DateTime target = date ?? DateTime.now();
    final String today = _FestivalCultureUtils.toDateString(target);

    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('cultural_festivals')
          .select()
          .eq('is_active', true)
          .lte('spotlight_start', today)
          .gte('spotlight_end', today)
          .order('priority', ascending: false)
          .order('start_date', ascending: true)
          .limit(1);

      if (response.isEmpty) {
        return loadFestivalForMonth(target.month);
      }

      return FestivalCulture.fromMap(
        Map<String, dynamic>.from(response.first as Map),
      );
    } catch (e) {
      debugPrint('FESTIVAL LOAD CURRENT ERROR: $e');
      rethrow;
    }
  }

  static Future<FestivalCulture?> loadFestivalForMonth(
      int month,
      ) async {
    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('cultural_festivals')
          .select()
          .eq('is_active', true)
          .eq('month_number', month)
          .order('priority', ascending: false)
          .limit(1);

      if (response.isEmpty) {
        return null;
      }

      return FestivalCulture.fromMap(
        Map<String, dynamic>.from(response.first as Map),
      );
    } catch (e) {
      debugPrint('FESTIVAL LOAD MONTH ERROR: $e');
      rethrow;
    }
  }

  static Future<List<FestivalCulture>> loadFestivalsForMonth(
      int month,
      ) async {
    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('cultural_festivals')
          .select()
          .eq('is_active', true)
          .eq('month_number', month)
          .order('priority', ascending: false)
          .order('start_date', ascending: true);

      return response
          .map(
            (item) => FestivalCulture.fromMap(
          Map<String, dynamic>.from(item as Map),
        ),
      )
          .toList();
    } catch (e) {
      debugPrint('FESTIVAL LOAD MONTH LIST ERROR: $e');
      rethrow;
    }
  }


  // ------------------------------------------------------------
  // LOAD ALL FESTIVALS AVAILABLE FOR A DATE'S MONTH
  //
  // The Food Trail page uses this for the top festival dropdown.
  // Example: September can return Mid-Autumn + Malaysia Day.
  // ------------------------------------------------------------

  static Future<List<FestivalCulture>> loadAvailableFestivalsForDate({
    DateTime? date,
    int? month,
  }) async {
    final int targetMonth =
        month ?? date?.month ?? DateTime.now().month;

    final List<FestivalCulture> festivals =
    await loadFestivalsForMonth(targetMonth);

    // Remove accidental duplicates while preserving Supabase order.
    final Set<String> seen = <String>{};
    return festivals.where((festival) {
      final String key = festival.id.isNotEmpty
          ? festival.id
          : festival.slug;

      if (seen.contains(key)) {
        return false;
      }

      seen.add(key);
      return true;
    }).toList();
  }

  static Future<List<FestivalRestaurantRecommendation>>
  loadFestivalRestaurants(
      String festivalId,
      ) async {
    if (festivalId.trim().isEmpty) {
      return [];
    }

    try {
      final List<dynamic> response =
      await DatabaseLink.client
          .from('festival_restaurant_recommendations')
          .select(
        '''
id,
festival_id,
restaurant_id,
featured_dishes,
cultural_note,
is_featured,
display_order,
cultural_restaurants (
  id,
  name,
  culture,
  cuisine,
  address,
  latitude,
  longitude,
  image_url,
  rating,
  review_count,
  price_range,
  halal_status,
  is_active
)
''',
      )
          .eq('festival_id', festivalId)
          .order('is_featured', ascending: false)
          .order('display_order', ascending: true);

      return response
          .map(
            (item) => FestivalRestaurantRecommendation.fromMap(
          Map<String, dynamic>.from(item as Map),
        ),
      )
          .where((item) => item.restaurant.isActive)
          .toList();
    } catch (e) {
      debugPrint('FESTIVAL RESTAURANTS LOAD ERROR: $e');
      rethrow;
    }
  }
}

class FestivalSpotlightCard extends StatelessWidget {
  const FestivalSpotlightCard({
    super.key,
    required this.festival,
    required this.onExplore,
    this.loading = false,
  });

  final FestivalCulture festival;
  final VoidCallback onExplore;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool compact = width < 370;

    final Color primary = festival.themeColor;
    final Color accent = festival.accentColor;

    return Container(
      constraints: const BoxConstraints(
        minHeight: 126,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.98),
            Color.lerp(
              Colors.white,
              primary,
              0.08,
            ) ??
                Colors.white,
          ],
        ),
        border: Border.all(
          color: primary.withOpacity(0.30),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -38,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 34,
              bottom: -38,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.11),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 13 : 15,
                13,
                compact ? 12 : 14,
                13,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: compact ? 46 : 50,
                        height: compact ? 46 : 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: primary.withOpacity(0.22),
                          ),
                        ),
                        child: Text(
                          festival.emoji,
                          style: TextStyle(
                            fontSize: compact ? 24 : 27,
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'CULTURE OF THE MONTH',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 8.5,
                                      letterSpacing: 0.45,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (festival.festivalDateLabel.trim().isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      festival.festivalDateLabel,
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 8.4,
                                        fontWeight: FontWeight.w600,
                                        color: primary.withOpacity(0.78),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              festival.subtitle.trim().isNotEmpty
                                  ? festival.subtitle
                                  : festival.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF07156A),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              festival.foodTheme,
                              maxLines: compact ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 9.7,
                                height: 1.30,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF42527A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          festival.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            color: Color(0xFF5F6D8B),
                            fontSize: 9.3,
                            height: 1.30,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: loading ? null : onExplore,
                          borderRadius: BorderRadius.circular(14),
                          child: Ink(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  primary,
                                  Color.lerp(
                                    primary,
                                    Colors.black,
                                    0.16,
                                  ) ??
                                      primary,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withOpacity(0.24),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (loading) ...[
                                  const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Text(
                                  loading ? 'Loading' : 'Explore',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (!loading) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ],
                              ],
                            ),
                          ),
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
    );
  }
}

class FestivalSpotlightLoadingCard extends StatelessWidget {
  const FestivalSpotlightLoadingCard({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 126,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFD9E6FF),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: const Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Color(0xFF1155F5),
              ),
            ),
            SizedBox(width: 10),
            Text(
              'Loading this month\'s culture...',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF42527A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FestivalSpotlightEmptyCard extends StatelessWidget {
  const FestivalSpotlightEmptyCard({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 94,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFDDE6F6),
        ),
      ),
      child: const Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: Color(0xFFF1F6FF),
            child: Icon(
              Icons.celebration_rounded,
              color: Color(0xFF1155F5),
              size: 22,
            ),
          ),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Culture discovery continues',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF07156A),
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'More seasonal cultural picks are coming soon.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.4,
                    color: Color(0xFF6E7A96),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FestivalCultureUtils {
  const _FestivalCultureUtils._();

  static DateTime parseDate(dynamic value) {
    if (value == null) {
      return DateTime.now();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.tryParse(value.toString()) ?? DateTime.now();
  }

  static DateTime? parseNullableDate(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.tryParse(value.toString());
  }

  static List<String> parseStringList(dynamic value) {
    if (value == null) {
      return const [];
    }

    if (value is List) {
      return value
          .map((item) => item.toString())
          .where((item) => item.trim().isNotEmpty)
          .toList();
    }

    final String text = value.toString().trim();

    if (text.isEmpty) {
      return const [];
    }

    return text
        .replaceAll('{', '')
        .replaceAll('}', '')
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  static Color parseColor(
      String? value, {
        required Color fallback,
      }) {
    if (value == null || value.trim().isEmpty) {
      return fallback;
    }

    String hex = value.trim();

    if (hex.startsWith('#')) {
      hex = hex.substring(1);
    }

    if (hex.length == 6) {
      hex = 'FF$hex';
    }

    if (hex.length != 8) {
      return fallback;
    }

    final int? colorValue = int.tryParse(
      hex,
      radix: 16,
    );

    if (colorValue == null) {
      return fallback;
    }

    return Color(colorValue);
  }

  static String toDateString(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');

    return '${value.year}-$month-$day';
  }
}
