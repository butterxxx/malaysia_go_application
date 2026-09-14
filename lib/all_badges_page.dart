import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class AllBadgesPage extends StatefulWidget {
const AllBadgesPage({
super.key,
});

@override
State<AllBadgesPage> createState() => _AllBadgesPageState();
}

class _AllBadgesPageState extends State<AllBadgesPage> {
final SupabaseClient _supabase = DatabaseLink.client;

bool _loading = true;
String? _error;

int _userXp = 0;

List<Map<String, dynamic>> _badges = [];

String _selectedFilter = 'All';

static const String _badgeBucket = 'Badges';

static const String _storageBaseUrl =
'https://dqzjtmlnpzlamctqwdew.supabase.co';

@override
void initState() {
super.initState();
_loadBadges();
}

// ==============================================================
// LOAD BADGES
// ==============================================================

Future<void> _loadBadges() async {
if (!mounted) return;

setState(() {
_loading = true;
_error = null;
});

try {
final user = _supabase.auth.currentUser;

if (user == null) {
throw Exception('User is not logged in.');
}

// ------------------------------------------------------------
// Get user's current XP
// ------------------------------------------------------------

final profileResponse = await _supabase
    .from('profiles')
    .select('xp')
    .eq('id', user.id)
    .maybeSingle();

final int userXp =
(profileResponse?['xp'] as num?)?.toInt() ?? 0;

// ------------------------------------------------------------
// Get ALL badges
//
// Do NOT use badge_type.
// The badge category is determined from the image filename.
// ------------------------------------------------------------

  final badgeResponse = await _supabase
      .from('badges')
      .select('''
      id,
      name,
      description,
      icon_name,
      created_at,
      image_url,
      xp_required,
      badge_type
    ''')
    .order(
'xp_required',
ascending: true,
)
    .order(
'name',
ascending: true,
);

final List<Map<String, dynamic>> badgeRows =
(badgeResponse as List)
    .whereType<Map>()
    .map(
(item) => Map<String, dynamic>.from(item),
)
    .toList();

// ------------------------------------------------------------
// Calculate unlock status and category
// ------------------------------------------------------------

final List<Map<String, dynamic>> processedBadges = [];

for (final badge in badgeRows) {
final int xpRequired =
(badge['xp_required'] as num?)?.toInt() ?? 0;

final bool unlocked =
userXp >= xpRequired;

final String category =
_getBadgeCategory(badge);

processedBadges.add({
...badge,
'badge_category': category,
'is_unlocked': unlocked,
});
}

if (!mounted) return;

setState(() {
_userXp = userXp;
_badges = processedBadges;
_loading = false;
});
} catch (e) {
debugPrint('ALL BADGES ERROR: $e');

if (!mounted) return;

setState(() {
_error = e.toString();
_loading = false;
});
}
}

// ==============================================================
// BADGE CATEGORY
//
// ONLY:
//   first_check_in.png -> Check-ins
//   first_trip.png     -> Check-ins
//
// EVERYTHING ELSE -> Game
// ==============================================================
// ==============================================================
// BADGE CATEGORY
//
// CHECK-INS:
//   first_check_in.png
//   first_trip.png
//   badge_penang_*.png
//   badge_kl_*.png
//   badge_melaka_*.png
//   badge_ipoh_*.png
//
// EVERYTHING ELSE:
//   Game
// ==============================================================
  String _getBadgeCategory(
      Map<String, dynamic> badge,
      ) {
    final String badgeType =
        badge['badge_type']?.toString().trim().toLowerCase() ?? '';

    // ============================================================
    // DATABASE VALUE
    // ============================================================

    if (badgeType == 'check_in' ||
        badgeType == 'check-in' ||
        badgeType == 'checkin') {
      return 'Check-ins';
    }

    if (badgeType == 'game') {
      return 'Game';
    }

    // ============================================================
    // FALLBACK
    //
    // ONLY these two badges belong to Check-ins:
    //   first_check_in.png
    //   first_trip.png
    //
    // EVERYTHING ELSE belongs to Game.
    // ============================================================

    final String imageUrl =
        badge['image_url']?.toString().trim().toLowerCase() ?? '';

    final String name =
        badge['name']?.toString().trim().toLowerCase() ?? '';

    if (imageUrl.contains('first_check_in') ||
        imageUrl.contains('first_trip') ||
        name == 'first check-in' ||
        name == 'first check in' ||
        name == 'first trip') {
      return 'Check-ins';
    }

    return 'Game';
  }
// ==============================================================
// IMAGE URL
// ==============================================================

String _badgeImageUrl(
Map<String, dynamic> badge,
) {
final dynamic databaseUrl =
badge['image_url'];

final String imageUrl =
databaseUrl?.toString().trim() ?? '';

// ------------------------------------------------------------
// If database already contains full URL,
// use it directly.
// ------------------------------------------------------------

if (imageUrl.isNotEmpty) {
if (imageUrl.startsWith('http://') ||
imageUrl.startsWith('https://')) {
return imageUrl;
}

return _buildStorageUrl(imageUrl);
}

// ------------------------------------------------------------
// Fallback to icon_name
// ------------------------------------------------------------

final String iconName =
badge['icon_name']?.toString().trim() ?? '';

if (iconName.isNotEmpty) {
String fileName = iconName;

if (!fileName.contains('.')) {
fileName = '$fileName.png';
}

return _buildStorageUrl(fileName);
}

return '';
}

String _buildStorageUrl(
String fileName,
) {
String cleaned = fileName.trim();

// Remove leading slash
cleaned = cleaned.replaceFirst(
RegExp(r'^/+'),
'',
);

// If the value already contains Badges/,
// remove it before adding the bucket.
if (cleaned.startsWith('Badges/')) {
cleaned = cleaned.substring('Badges/'.length);
}

final String encodedPath = cleaned
    .split('/')
    .map(Uri.encodeComponent)
    .join('/');

return '$_storageBaseUrl/storage/v1/object/public/'
'$_badgeBucket/$encodedPath';
}

// ==============================================================
// FILTER
// ==============================================================

List<Map<String, dynamic>> get _filteredBadges {
if (_selectedFilter == 'All') {
return _badges;
}

return _badges.where((badge) {
return badge['badge_category'] ==
_selectedFilter;
}).toList();
}

// ==============================================================
// BADGE ICON
// ==============================================================

IconData _getBadgeIcon(
String iconName,
) {
switch (iconName.toLowerCase()) {
case 'location':
case 'location_on':
case 'place':
return Icons.location_on_rounded;

case 'star':
return Icons.star_rounded;

case 'trophy':
case 'emoji_events':
return Icons.emoji_events_rounded;

case 'travel':
case 'travel_explore':
return Icons.travel_explore_rounded;

case 'explore':
return Icons.explore_rounded;

case 'medal':
case 'military_tech':
default:
return Icons.military_tech_rounded;
}
}

// ==============================================================
// BADGE CARD
// ==============================================================

Widget _buildBadgeCard(
Map<String, dynamic> badge,
) {
final String name =
badge['name']?.toString() ?? 'Badge';

final String description =
badge['description']?.toString() ?? '';

final int xpRequired =
(badge['xp_required'] as num?)?.toInt() ?? 0;

final bool unlocked =
badge['is_unlocked'] == true;

final String category =
badge['badge_category']?.toString() ?? 'Game';

final String imageUrl =
_badgeImageUrl(badge);

return Container(
decoration: BoxDecoration(
color: Colors.white,
borderRadius: BorderRadius.circular(18),
border: Border.all(
color: const Color(0xFFE5EAF2),
),
boxShadow: [
BoxShadow(
color: Colors.black.withOpacity(0.04),
blurRadius: 10,
offset: const Offset(0, 4),
),
],
),
child: Padding(
padding: const EdgeInsets.all(14),
child: Column(
children: [
// ------------------------------------------------------
// BADGE IMAGE
// ------------------------------------------------------

Expanded(
child: Stack(
alignment: Alignment.center,
children: [
Container(
width: 105,
height: 105,
padding: const EdgeInsets.all(10),
decoration: const BoxDecoration(
color: Color(0xFFF3F8FF),
shape: BoxShape.circle,
),
child: imageUrl.isNotEmpty
? Image.network(
imageUrl,
fit: BoxFit.contain,
errorBuilder:
(
context,
error,
stackTrace,
) {
return Icon(
_getBadgeIcon(
badge['icon_name']
    ?.toString() ??
'medal',
),
size: 48,
color:
const Color(0xFFFFB51B),
);
},
)
    : Icon(
_getBadgeIcon(
badge['icon_name']
    ?.toString() ??
'medal',
),
size: 48,
color:
const Color(0xFFFFB51B),
),
),

// ------------------------------------------------
// LOCKED OVERLAY
// ------------------------------------------------

if (!unlocked)
Container(
width: 105,
height: 105,
decoration: BoxDecoration(
color: Colors.white
    .withOpacity(0.72),
shape: BoxShape.circle,
),
child: const Icon(
Icons.lock_outline,
size: 30,
color: Color(0xFF7A8499),
),
),
],
),
),

const SizedBox(height: 10),

// ------------------------------------------------------
// BADGE NAME
// ------------------------------------------------------

Text(
name,
maxLines: 2,
overflow: TextOverflow.ellipsis,
textAlign: TextAlign.center,
style: const TextStyle(
fontSize: 14,
fontWeight: FontWeight.w700,
color: Color(0xFF102257),
),
),

const SizedBox(height: 5),

// ------------------------------------------------------
// DESCRIPTION
// ------------------------------------------------------

if (description.isNotEmpty)
Text(
description,
maxLines: 2,
overflow: TextOverflow.ellipsis,
textAlign: TextAlign.center,
style: const TextStyle(
fontSize: 11,
color: Color(0xFF7A8499),
),
),

const SizedBox(height: 8),

// ------------------------------------------------------
// CATEGORY + XP / STATUS
// ------------------------------------------------------

Row(
mainAxisAlignment:
MainAxisAlignment.center,
children: [
Container(
padding:
const EdgeInsets.symmetric(
horizontal: 8,
vertical: 4,
),
decoration: BoxDecoration(
color: category == 'Game'
? const Color(0xFFFFF5D9)
    : const Color(0xFFEAF8F1),
borderRadius:
BorderRadius.circular(20),
),
child: Text(
category,
style: TextStyle(
fontSize: 9,
fontWeight:
FontWeight.w700,
color: category == 'Game'
? const Color(0xFFD08A00)
    : const Color(0xFF168A5B),
),
),
),

const SizedBox(width: 5),

Container(
padding:
const EdgeInsets.symmetric(
horizontal: 8,
vertical: 4,
),
decoration: BoxDecoration(
color: unlocked
? const Color(0xFFEAF8F1)
    : const Color(0xFFF1F3F6),
borderRadius:
BorderRadius.circular(20),
),
child: Text(
unlocked
? 'Unlocked'
    : '$xpRequired XP',
style: TextStyle(
fontSize: 9,
fontWeight:
FontWeight.w700,
color: unlocked
? const Color(0xFF168A5B)
    : const Color(0xFF7A8499),
),
),
),
],
),
],
),
),
);
}

// ==============================================================
// FILTER CHIP
// ==============================================================

Widget _buildFilterChip(
String label,
) {
final bool selected =
_selectedFilter == label;

return GestureDetector(
onTap: () {
setState(() {
_selectedFilter = label;
});
},
child: Container(
padding: const EdgeInsets.symmetric(
horizontal: 18,
vertical: 10,
),
decoration: BoxDecoration(
color: selected
? const Color(0xFF2E7CF6)
    : Colors.white,
borderRadius:
BorderRadius.circular(24),
border: Border.all(
color: selected
? const Color(0xFF2E7CF6)
    : const Color(0xFFDDE3EC),
),
),
child: Text(
label,
style: TextStyle(
fontSize: 13,
fontWeight: FontWeight.w700,
color: selected
? Colors.white
    : const Color(0xFF102257),
),
),
),
);
}

// ==============================================================
// PAGE
// ==============================================================

@override
Widget build(
BuildContext context,
) {
return Scaffold(
backgroundColor:
const Color(0xFFF7F9FC),

appBar: AppBar(
backgroundColor: Colors.white,
elevation: 0,
centerTitle: false,
title: const Text(
'All Badges',
style: TextStyle(
color: Color(0xFF102257),
fontWeight: FontWeight.w800,
),
),
iconTheme: const IconThemeData(
color: Color(0xFF102257),
),
),

body: _buildBody(),
);
}

// ==============================================================
// BODY
// ==============================================================

Widget _buildBody() {
if (_loading) {
return const Center(
child: CircularProgressIndicator(
color: Color(0xFF2E7CF6),
),
);
}

if (_error != null) {
return Center(
child: Padding(
padding: const EdgeInsets.all(24),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
const Icon(
Icons.error_outline,
size: 48,
color: Colors.redAccent,
),

const SizedBox(height: 12),

const Text(
'Unable to load badges',
style: TextStyle(
fontSize: 18,
fontWeight: FontWeight.w700,
color: Color(0xFF102257),
),
),

const SizedBox(height: 8),

Text(
_error!,
textAlign: TextAlign.center,
style: const TextStyle(
color: Color(0xFF7A8499),
),
),

const SizedBox(height: 18),

ElevatedButton(
onPressed: _loadBadges,
child: const Text('Try Again'),
),
],
),
),
);
}

final List<Map<String, dynamic>>
filteredBadges = _filteredBadges;

final int unlockedCount =
_badges.where(
(badge) =>
badge['is_unlocked'] == true,
).length;

final int checkInCount =
_badges.where(
(badge) =>
badge['badge_category'] ==
'Check-ins',
).length;

final int gameCount =
_badges.where(
(badge) =>
badge['badge_category'] ==
'Game',
).length;

return RefreshIndicator(
onRefresh: _loadBadges,
child: CustomScrollView(
physics:
const AlwaysScrollableScrollPhysics(),
slivers: [
// ========================================================
// HEADER
// ========================================================

SliverToBoxAdapter(
child: Padding(
padding: const EdgeInsets.fromLTRB(
20,
20,
20,
10,
),
child: Container(
padding:
const EdgeInsets.all(18),
decoration: BoxDecoration(
gradient:
const LinearGradient(
colors: [
Color(0xFF064A86),
Color(0xFF2E7CF6),
],
),
borderRadius:
BorderRadius.circular(20),
),
child: Row(
children: [
Container(
width: 52,
height: 52,
decoration:
BoxDecoration(
color: Colors.white
    .withOpacity(0.18),
shape: BoxShape.circle,
),
child: const Icon(
Icons.emoji_events,
color: Colors.white,
size: 28,
),
),

const SizedBox(width: 14),

Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
const Text(
'Badge Collection',
style: TextStyle(
color: Colors.white,
fontSize: 20,
fontWeight:
FontWeight.w800,
),
),

const SizedBox(height: 4),

Text(
'$_userXp XP • '
'$unlockedCount / '
'${_badges.length} unlocked',
style: TextStyle(
color: Colors.white
    .withOpacity(0.88),
fontSize: 13,
),
),

const SizedBox(height: 3),

Text(
'$gameCount Game • '
'$checkInCount Check-ins',
style: TextStyle(
color: Colors.white
    .withOpacity(0.75),
fontSize: 11,
),
),
],
),
),
],
),
),
),
),

// ========================================================
// FILTER
// ========================================================

SliverToBoxAdapter(
child: Padding(
padding:
const EdgeInsets.fromLTRB(
20,
12,
20,
16,
),
child: SingleChildScrollView(
scrollDirection:
Axis.horizontal,
child: Row(
children: [
_buildFilterChip('All'),

const SizedBox(width: 8),

_buildFilterChip(
'Check-ins',
),

const SizedBox(width: 8),

_buildFilterChip('Game'),
],
),
),
),
),

// ========================================================
// BADGE GRID
// ========================================================

if (filteredBadges.isEmpty)
const SliverFillRemaining(
hasScrollBody: false,
child: Center(
child: Padding(
padding:
EdgeInsets.all(30),
child: Text(
'No badges found in this category.',
textAlign:
TextAlign.center,
style: TextStyle(
color:
Color(0xFF7A8499),
fontSize: 14,
),
),
),
),
)
else
SliverPadding(
padding:
const EdgeInsets.fromLTRB(
20,
0,
20,
30,
),
sliver: SliverGrid(
delegate:
SliverChildBuilderDelegate(
(context, index) {
return _buildBadgeCard(
filteredBadges[index],
);
},
childCount:
filteredBadges.length,
),
gridDelegate:
const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 2,
crossAxisSpacing: 12,
mainAxisSpacing: 12,
childAspectRatio: 0.72,
),
),
),
],
),
);
}
}
