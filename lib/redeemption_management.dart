import 'package:flutter/material.dart';

import '../../database/database_link.dart';
import 'badge_gallery_screen.dart';
import 'manage_postcards_screen.dart';
import 'voucher_management.dart';

class RewardsAchievementsMenuScreen extends StatefulWidget {
const RewardsAchievementsMenuScreen({
super.key,
});

@override
State<RewardsAchievementsMenuScreen> createState() =>
_RewardsAchievementsMenuScreenState();
}

class _RewardsAchievementsMenuScreenState
extends State<RewardsAchievementsMenuScreen>
with SingleTickerProviderStateMixin {
late TabController _tabController;

// ============================================================
// THEME
// ============================================================

static const Color navy = Color(0xFF102257);
static const Color deepBlue = Color(0xFF064A86);
static const Color primaryBlue = Color(0xFF2E7CF6);
static const Color yellow = Color(0xFFFFB51B);

static const Color background = Color(0xFFF6F7FB);
static const Color textGrey = Color(0xFF7A8499);

@override
void initState() {
super.initState();

_tabController = TabController(
length: 4,
vsync: this,
);
}

@override
void dispose() {
_tabController.dispose();
super.dispose();
}

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: background,

// ==========================================================
// APP BAR
// ==========================================================

appBar: AppBar(
backgroundColor: Colors.white,
elevation: 0,
surfaceTintColor: Colors.white,
iconTheme: const IconThemeData(
color: navy,
),
titleSpacing: 20,
title: const Text(
'Rewards & Gamification',
style: TextStyle(
color: navy,
fontSize: 21,
fontWeight: FontWeight.w800,
),
),

// ========================================================
// TAB BAR
// ========================================================

bottom: PreferredSize(
preferredSize: const Size.fromHeight(58),
child: Container(
alignment: Alignment.centerLeft,
decoration: const BoxDecoration(
color: Colors.white,
border: Border(
top: BorderSide(
color: Color(0xFFF0F1F5),
),
),
),
child: TabBar(
controller: _tabController,
isScrollable: true,
tabAlignment: TabAlignment.start,
padding: const EdgeInsets.symmetric(
horizontal: 16,
),
labelPadding: const EdgeInsets.symmetric(
horizontal: 16,
),
indicatorSize: TabBarIndicatorSize.tab,
indicatorPadding: const EdgeInsets.symmetric(
horizontal: 5,
),
indicator: const UnderlineTabIndicator(
borderSide: BorderSide(
color: primaryBlue,
width: 3,
),
borderRadius: BorderRadius.vertical(
top: Radius.circular(3),
),
),
labelColor: navy,
unselectedLabelColor: textGrey,
labelStyle: const TextStyle(
fontSize: 13,
fontWeight: FontWeight.w700,
),
unselectedLabelStyle: const TextStyle(
fontSize: 13,
fontWeight: FontWeight.w500,
),
tabs: const [
Tab(
icon: Icon(
Icons.bolt_rounded,
size: 20,
),
text: 'XP Rules',
iconMargin: EdgeInsets.only(
bottom: 3,
),
),
Tab(
icon: Icon(
Icons.military_tech_rounded,
size: 20,
),
text: 'Badges',
iconMargin: EdgeInsets.only(
bottom: 3,
),
),
Tab(
icon: Icon(
Icons.photo_library_rounded,
size: 20,
),
text: 'Postcards',
iconMargin: EdgeInsets.only(
bottom: 3,
),
),
Tab(
icon: Icon(
Icons.confirmation_number_rounded,
size: 20,
),
text: 'Vouchers',
iconMargin: EdgeInsets.only(
bottom: 3,
),
),
],
),
),
),
),

// ==========================================================
// TABS
// ==========================================================

body: TabBarView(
controller: _tabController,
children: const [
_ManageXpRulesTab(),
BadgeGalleryScreen(),
ManageBadgesPostcardsScreen(),
ManageVouchersScreen(),
],
),
);
}
}

// =================================================================
// XP RULES TAB
// =================================================================

class _ManageXpRulesTab extends StatefulWidget {
const _ManageXpRulesTab();

@override
State<_ManageXpRulesTab> createState() =>
_ManageXpRulesTabState();
}

class _ManageXpRulesTabState extends State<_ManageXpRulesTab> {
// ============================================================
// THEME
// ============================================================

static const Color navy = Color(0xFF102257);
static const Color deepBlue = Color(0xFF064A86);
static const Color primaryBlue = Color(0xFF2E7CF6);
static const Color yellow = Color(0xFFFFB51B);

static const Color background = Color(0xFFF6F7FB);
static const Color textGrey = Color(0xFF7A8499);
static const Color borderGrey = Color(0xFFE7EAF0);

// ============================================================
// DATA
// ============================================================

bool _loading = true;

List<Map<String, dynamic>> _rules = [];
List<Map<String, dynamic>> _categories = [];

@override
void initState() {
super.initState();
_fetchData();
}

// ============================================================
// FETCH DATA
// ============================================================

Future<void> _fetchData() async {
if (mounted) {
setState(() {
_loading = true;
});
}

try {
final results = await Future.wait([
// ======================================================
// XP RULES
// ======================================================

DatabaseLink.client
    .from('xp_rules')
    .select('''
              id,
              activity_name,
              xp_value,
              points_value,
              interest_category_id,
              created_at
            ''')
    .order(
'activity_name',
ascending: true,
),

// ======================================================
// ACTIVE CATEGORIES
// ======================================================

DatabaseLink.client
    .from('interest_categories')
    .select('''
              id,
              name,
              code,
              icon_name,
              is_active
            ''')
    .eq(
'is_active',
true,
)
    .order(
'name',
ascending: true,
),
]);

final List<Map<String, dynamic>> rules =
(results[0] as List)
    .map(
(item) => Map<String, dynamic>.from(item),
)
    .toList();

final List<Map<String, dynamic>> categories =
(results[1] as List)
    .map(
(item) => Map<String, dynamic>.from(item),
)
    .toList();

if (!mounted) return;

setState(() {
_rules = rules;
_categories = categories;
_loading = false;
});
} catch (e, stackTrace) {
debugPrint(
'XP RULES ERROR: $e',
);

debugPrintStack(
stackTrace: stackTrace,
);

if (!mounted) return;

setState(() {
_loading = false;
});

_showMessage(
'Failed to load XP rules.',
isError: true,
);
}
}

// ============================================================
// CATEGORY NAME
// ============================================================

String _getCategoryName(dynamic categoryId) {
if (categoryId == null) {
return 'No category';
}

final int? id = int.tryParse(
categoryId.toString(),
);

if (id == null) {
return 'No category';
}

for (final category in _categories) {
final int? currentId = int.tryParse(
category['id'].toString(),
);

if (currentId == id) {
return category['name']?.toString() ??
'Unknown category';
}
}

return 'Unknown category';
}

// ============================================================
// CATEGORY ICON
// ============================================================

IconData _getCategoryIcon(dynamic categoryId) {
if (categoryId == null) {
return Icons.category_rounded;
}

final int? id = int.tryParse(
categoryId.toString(),
);

if (id == null) {
return Icons.category_rounded;
}

for (final category in _categories) {
final int? currentId = int.tryParse(
category['id'].toString(),
);

if (currentId == id) {
final String iconName =
category['icon_name']?.toString() ?? '';

return _iconFromName(iconName);
}
}

return Icons.category_rounded;
}

// ============================================================
// ICON MAPPING
// ============================================================

IconData _iconFromName(String name) {
switch (name.toLowerCase()) {
case 'restaurant':
case 'food':
return Icons.restaurant_rounded;

case 'cafe':
return Icons.local_cafe_rounded;

case 'museum':
return Icons.museum_rounded;

case 'art_gallery':
return Icons.palette_rounded;

case 'religious_site':
return Icons.account_balance_rounded;

case 'beach':
return Icons.beach_access_rounded;

case 'park':
return Icons.park_rounded;

case 'viewpoint':
return Icons.visibility_rounded;

case 'botanical_garden':
case 'garden':
return Icons.local_florist_rounded;

case 'hiking':
case 'hill_mountain':
return Icons.hiking_rounded;

case 'theme_park':
return Icons.attractions_rounded;

case 'water_sports':
return Icons.surfing_rounded;

case 'shopping_mall':
case 'shopping':
return Icons.shopping_bag_rounded;

case 'local_market':
case 'hawker_centre':
case 'hawker_street_food':
return Icons.storefront_rounded;

case 'night_market':
return Icons.nightlife_rounded;

case 'street_art':
return Icons.brush_rounded;

case 'historical_site':
case 'heritage':
case 'heritage_street':
return Icons.account_balance_rounded;

case 'monument':
return Icons.emoji_events_rounded;

case 'fort':
return Icons.castle_rounded;

case 'waterfront':
return Icons.water_rounded;

case 'ice_cream':
case 'dessert':
return Icons.icecream_rounded;

case 'drinks_tea':
return Icons.local_drink_rounded;

case 'indoor_activity':
return Icons.sports_esports_rounded;

case 'local_specialty':
return Icons.star_rounded;

case 'performing_arts':
return Icons.theater_comedy_rounded;

case 'food_court':
return Icons.ramen_dining_rounded;

case 'souvenir':
return Icons.card_giftcard_rounded;

case 'family_attraction':
return Icons.family_restroom_rounded;

case 'boutique':
return Icons.store_rounded;

case 'wildlife':
return Icons.pets_rounded;

case 'bakery':
return Icons.bakery_dining_rounded;

case 'breakfast_brunch':
return Icons.free_breakfast_rounded;

case 'kopitiam':
return Icons.coffee_rounded;

case 'seafood':
return Icons.set_meal_rounded;

case 'clan_house':
return Icons.home_work_rounded;

case 'traditional_architecture':
return Icons.home_rounded;

case 'creative_space':
case 'lifestyle_creative':
return Icons.lightbulb_rounded;

case 'culture':
return Icons.auto_awesome_rounded;

case 'adventure':
return Icons.explore_rounded;

default:
return Icons.category_rounded;
}
}

// ============================================================
// ADD / EDIT RULE
// ============================================================
  Future<void> _showRuleForm([
    Map<String, dynamic>? rule,
  ]) async {
    if (_categories.isEmpty) {
      _showMessage(
        'No active interest categories are available.',
        isError: true,
      );
      return;
    }

    // ============================================================
    // EDIT MODE
    // ============================================================

    if (rule != null) {
      final Map<String, dynamic>? result =
      await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return _XpRuleDialog(
            categories: _categories,
            rule: rule,
          );
        },
      );

      if (!mounted || result == null) {
        return;
      }

      await _saveRule(
        result: result,
        isEdit: true,
        existingRule: rule,
      );

      return;
    }

    // ============================================================
    // ADD MODE
    // ============================================================
    //
    // Get categories that already have an Attraction Check-in rule
    // directly from the database.
    // ============================================================

    try {
      final List<dynamic> existingRows =
      await DatabaseLink.client
          .from('xp_rules')
          .select('interest_category_id');

      final Set<int> usedCategoryIds = existingRows
          .map((row) {
        return int.tryParse(
          row['interest_category_id']?.toString() ?? '',
        );
      })
          .whereType<int>()
          .toSet();

      debugPrint(
        'Used Attraction Check-in categories: $usedCategoryIds',
      );

      // ============================================================
      // REMOVE USED CATEGORIES
      // ============================================================

      final List<Map<String, dynamic>> availableCategories =
      _categories.where((category) {
        final int? categoryId = int.tryParse(
          category['id']?.toString() ?? '',
        );

        if (categoryId == null) {
          return false;
        }

        return !usedCategoryIds.contains(categoryId);
      }).toList();

      debugPrint(
        'Available categories: '
            '${availableCategories.map((e) => e['name']).toList()}',
      );

      // ============================================================
      // ALL CATEGORIES USED
      // ============================================================

      if (availableCategories.isEmpty) {
        _showMessage(
          'All active categories already have an Attraction Check-in XP rule.',
          isError: true,
        );
        return;
      }

      // ============================================================
      // OPEN ADD DIALOG
      // ============================================================

      final Map<String, dynamic>? result =
      await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return _XpRuleDialog(
            categories: availableCategories,
          );
        },
      );

      if (!mounted || result == null) {
        return;
      }

      // ============================================================
      // FINAL CATEGORY VALIDATION
      // ============================================================

      final int categoryId =
      result['interest_category_id'] as int;

      final bool alreadyUsed =
      usedCategoryIds.contains(categoryId);

      if (alreadyUsed) {
        _showMessage(
          'This category already has an Attraction Check-in XP rule.',
          isError: true,
        );
        return;
      }

      // ============================================================
      // SAVE
      // ============================================================

      await _saveRule(
        result: result,
        isEdit: false,
      );
    } catch (e, stackTrace) {
      debugPrint(
        'CHECK CATEGORY VALIDATION ERROR: $e',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );

      if (!mounted) return;

      _showMessage(
        'Failed to check existing XP rules.',
        isError: true,
      );
    }
  }
// ============================================================
// SAVE RULE
// ============================================================

Future<void> _saveRule({
required Map<String, dynamic> result,
required bool isEdit,
Map<String, dynamic>? existingRule,
}) async {
final String activityName =
result['activity_name'].toString();

final int xp =
result['xp_value'] as int;

final int points =
result['points_value'] as int;

final int categoryId =
result['interest_category_id'] as int;

final Map<String, dynamic> payload = {
'activity_name': activityName,
'xp_value': xp,
'points_value': points,
'interest_category_id': categoryId,
};

try {
if (isEdit) {
await DatabaseLink.client
    .from('xp_rules')
    .update(payload)
    .eq(
'id',
existingRule!['id'],
);
} else {
await DatabaseLink.client
    .from('xp_rules')
    .insert(payload);
}

if (!mounted) return;

await _fetchData();

if (!mounted) return;

_showMessage(
isEdit
? 'XP rule updated successfully.'
    : 'XP rule added successfully.',
);
} catch (e, stackTrace) {
debugPrint(
'SAVE XP RULE ERROR: $e',
);

debugPrintStack(
stackTrace: stackTrace,
);

if (!mounted) return;

String message =
'Failed to save XP rule.';

final String errorText =
e.toString().toLowerCase();

if (errorText.contains(
'xp_rules_category_activity_unique',
) ||
errorText.contains(
'duplicate key',
)) {
message =
'This activity already has an XP rule for this category.';
}

_showMessage(
message,
isError: true,
);
}
}

// ============================================================
// INPUT DECORATION
// ============================================================

InputDecoration _inputDecoration({
required String label,
required String hint,
required IconData icon,
String? suffixText,
}) {
return InputDecoration(
labelText: label,
hintText: hint,
prefixIcon: Icon(
icon,
size: 20,
color: deepBlue,
),
suffixText: suffixText,
filled: true,
fillColor: background,
labelStyle: const TextStyle(
color: textGrey,
fontSize: 13,
),
hintStyle: const TextStyle(
color: Color(0xFFA0A7B5),
fontSize: 13,
),
suffixStyle: const TextStyle(
color: primaryBlue,
fontWeight: FontWeight.w700,
),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: BorderSide.none,
),
enabledBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: BorderSide.none,
),
focusedBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: const BorderSide(
color: primaryBlue,
width: 1.5,
),
),
errorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: const BorderSide(
color: Colors.redAccent,
),
),
focusedErrorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: const BorderSide(
color: Colors.redAccent,
width: 1.5,
),
),
contentPadding: const EdgeInsets.symmetric(
horizontal: 14,
vertical: 15,
),
);
}

// ============================================================
// MESSAGE
// ============================================================

void _showMessage(
String message, {
bool isError = false,
}) {
if (!mounted) return;

ScaffoldMessenger.of(context)
..hideCurrentSnackBar()
..showSnackBar(
SnackBar(
content: Text(
message,
style: const TextStyle(
fontWeight: FontWeight.w600,
),
),
backgroundColor:
isError ? Colors.red : deepBlue,
behavior: SnackBarBehavior.floating,
margin: const EdgeInsets.all(16),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(12),
),
),
);
}

// ============================================================
// BUILD XP RULES TAB
// ============================================================

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: background,

// ========================================================
// ADD RULE BUTTON
// ========================================================

floatingActionButton:
FloatingActionButton.extended(
onPressed: _categories.isEmpty
? null
    : () => _showRuleForm(),
backgroundColor: primaryBlue,
foregroundColor: Colors.white,
elevation: 3,
icon: const Icon(
Icons.add_rounded,
),
label: const Text(
'Add XP Rule',
style: TextStyle(
fontWeight: FontWeight.w700,
),
),
),

// ========================================================
// CONTENT
// ========================================================

body: _loading
? const Center(
child: CircularProgressIndicator(
color: primaryBlue,
),
)
    : RefreshIndicator(
color: primaryBlue,
onRefresh: _fetchData,
child: _rules.isEmpty
? _buildEmptyState()
    : ListView.builder(
physics:
const AlwaysScrollableScrollPhysics(),
padding: const EdgeInsets.fromLTRB(
20,
20,
20,
100,
),
itemCount: _rules.length,
itemBuilder:
(context, index) {
return _buildRuleCard(
_rules[index],
);
},
),
),
);
}

// ============================================================
// RULE CARD
// ============================================================

Widget _buildRuleCard(
Map<String, dynamic> rule,
) {
final String name =
rule['activity_name']?.toString() ?? '';

final String xp =
rule['xp_value']?.toString() ?? '0';

final String points =
rule['points_value']?.toString() ?? '0';

final String categoryName =
_getCategoryName(
rule['interest_category_id'],
);

final IconData categoryIcon =
_getCategoryIcon(
rule['interest_category_id'],
);

return Container(
margin: const EdgeInsets.only(
bottom: 12,
),
decoration: BoxDecoration(
color: Colors.white,
borderRadius: BorderRadius.circular(16),
border: Border.all(
color: borderGrey,
),
boxShadow: [
BoxShadow(
color: Colors.black.withOpacity(0.025),
blurRadius: 10,
offset: const Offset(0, 3),
),
],
),

// ========================================================
// CARD
// ========================================================

child: Padding(
padding: const EdgeInsets.symmetric(
horizontal: 14,
vertical: 14,
),
child: Row(
crossAxisAlignment:
CrossAxisAlignment.center,
children: [
// ==================================================
// CATEGORY ICON
// ==================================================

Container(
width: 46,
height: 46,
decoration: BoxDecoration(
color: const Color(0xFFEAF2FF),
borderRadius:
BorderRadius.circular(13),
),
child: Icon(
categoryIcon,
color: primaryBlue,
size: 24,
),
),

const SizedBox(
width: 12,
),

// ==================================================
// ACTIVITY + CATEGORY
// ==================================================

Expanded(
child: Column(
mainAxisSize:
MainAxisSize.min,
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(
name,
maxLines: 2,
overflow:
TextOverflow.ellipsis,
style: const TextStyle(
color: navy,
fontSize: 15,
fontWeight:
FontWeight.w700,
),
),

const SizedBox(
height: 6,
),

Container(
constraints:
const BoxConstraints(
maxWidth: 180,
),
padding:
const EdgeInsets.symmetric(
horizontal: 8,
vertical: 4,
),
decoration: BoxDecoration(
color:
const Color(0xFFF0F5FF),
borderRadius:
BorderRadius.circular(7),
),
child: Text(
categoryName,
maxLines: 1,
overflow:
TextOverflow.ellipsis,
style: const TextStyle(
color: deepBlue,
fontSize: 11,
fontWeight:
FontWeight.w700,
),
),
),
],
),
),

const SizedBox(
width: 8,
),

// ==================================================
// REWARDS
// ==================================================

Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment:
CrossAxisAlignment.end,
children: [
// XP
Container(
padding:
const EdgeInsets.symmetric(
horizontal: 8,
vertical: 5,
),
decoration: BoxDecoration(
color:
const Color(0xFFEAF2FF),
borderRadius:
BorderRadius.circular(8),
),
child: Text(
'+$xp XP',
style: const TextStyle(
color: primaryBlue,
fontSize: 10,
fontWeight:
FontWeight.w800,
),
),
),

const SizedBox(
height: 4,
),

// POINTS
Container(
padding:
const EdgeInsets.symmetric(
horizontal: 8,
vertical: 5,
),
decoration: BoxDecoration(
color:
const Color(0xFFFFF4D6),
borderRadius:
BorderRadius.circular(8),
),
child: Text(
'+$points P',
style: const TextStyle(
color: Color(0xFFB87800),
fontSize: 10,
fontWeight:
FontWeight.w800,
),
),
),
],
),

// ==================================================
// EDIT BUTTON
// ==================================================

IconButton(
tooltip: 'Edit XP Rule',
visualDensity:
VisualDensity.compact,
padding: EdgeInsets.zero,
constraints:
const BoxConstraints(
minWidth: 34,
minHeight: 34,
),
onPressed: () {
_showRuleForm(rule);
},
icon: const Icon(
Icons.edit_outlined,
color: navy,
size: 20,
),
),
],
),
),
);
}

// ============================================================
// EMPTY STATE
// ============================================================

Widget _buildEmptyState() {
return ListView(
physics:
const AlwaysScrollableScrollPhysics(),
children: const [
SizedBox(
height: 150,
),
Icon(
Icons.bolt_rounded,
size: 60,
color: Color(0xFFFFD978),
),
SizedBox(
height: 15,
),
Center(
child: Text(
'No XP rules yet',
style: TextStyle(
fontSize: 20,
fontWeight: FontWeight.w800,
color: navy,
),
),
),
SizedBox(
height: 7,
),
Padding(
padding: EdgeInsets.symmetric(
horizontal: 30,
),
child: Text(
'Create rules to define how users earn XP and Points.',
textAlign: TextAlign.center,
style: TextStyle(
fontSize: 13,
color: textGrey,
),
),
),
],
);
}
}

// =================================================================
// XP RULE DIALOG
//
// This is intentionally a separate StatefulWidget.
//
// It owns:
// - TextEditingControllers
// - FormKey
// - selected category
// - saving state
//
// This avoids the previous StatefulBuilder/controller lifecycle
// combination that could cause:
// "dependents.isEmpty is not true"
// =================================================================

class _XpRuleDialog extends StatefulWidget {
final List<Map<String, dynamic>> categories;
final Map<String, dynamic>? rule;

const _XpRuleDialog({
required this.categories,
this.rule,
});

@override
State<_XpRuleDialog> createState() =>
_XpRuleDialogState();
}

class _XpRuleDialogState extends State<_XpRuleDialog> {
static const Color navy = Color(0xFF102257);
static const Color deepBlue = Color(0xFF064A86);
static const Color primaryBlue = Color(0xFF2E7CF6);
static const Color yellow = Color(0xFFFFB51B);
static const Color background = Color(0xFFF6F7FB);
static const Color textGrey = Color(0xFF7A8499);

late final TextEditingController
_nameController;

late final TextEditingController
_xpController;

late final TextEditingController
_pointsController;

final GlobalKey<FormState> _formKey =
GlobalKey<FormState>();

int? _selectedCategoryId;

bool _saving = false;

bool get _isEdit => widget.rule != null;

@override
void initState() {
super.initState();

final Map<String, dynamic>? rule =
widget.rule;

_nameController =
TextEditingController(
text:
rule?['activity_name']?.toString() ??
'',
);

_xpController =
TextEditingController(
text:
rule?['xp_value']?.toString() ??
'50',
);

_pointsController =
    TextEditingController(
      text:
      rule?['points_value']?.toString() ??
          '',
    );

if (rule?['interest_category_id'] != null) {
_selectedCategoryId =
int.tryParse(
rule!['interest_category_id']
    .toString(),
);
}
}

@override
void dispose() {
_nameController.dispose();
_xpController.dispose();
_pointsController.dispose();

super.dispose();
}

// ============================================================
// INPUT DECORATION
// ============================================================

InputDecoration _inputDecoration({
required String label,
required String hint,
required IconData icon,
String? suffixText,
}) {
return InputDecoration(
labelText: label,
hintText: hint,
prefixIcon: Icon(
icon,
size: 20,
color: deepBlue,
),
suffixText: suffixText,
filled: true,
fillColor: background,
labelStyle: const TextStyle(
color: textGrey,
fontSize: 13,
),
hintStyle: const TextStyle(
color: Color(0xFFA0A7B5),
fontSize: 13,
),
suffixStyle: const TextStyle(
color: primaryBlue,
fontWeight: FontWeight.w700,
),
border: OutlineInputBorder(
borderRadius:
BorderRadius.circular(12),
borderSide: BorderSide.none,
),
enabledBorder:
OutlineInputBorder(
borderRadius:
BorderRadius.circular(12),
borderSide: BorderSide.none,
),
focusedBorder:
OutlineInputBorder(
borderRadius:
BorderRadius.circular(12),
borderSide: const BorderSide(
color: primaryBlue,
width: 1.5,
),
),
errorBorder:
OutlineInputBorder(
borderRadius:
BorderRadius.circular(12),
borderSide: const BorderSide(
color: Colors.redAccent,
),
),
focusedErrorBorder:
OutlineInputBorder(
borderRadius:
BorderRadius.circular(12),
borderSide: const BorderSide(
color: Colors.redAccent,
width: 1.5,
),
),
contentPadding:
const EdgeInsets.symmetric(
horizontal: 14,
vertical: 15,
),
);
}

// ============================================================
// VALIDATE + RETURN
// ============================================================

void _submit() {
if (_saving) {
return;
}

if (!_formKey.currentState!.validate()) {
return;
}

if (_selectedCategoryId == null) {
_showError(
'Please select an interest category.',
);
return;
}

final String activityName =
_nameController.text.trim();

final int? xp = int.tryParse(
_xpController.text.trim(),
);

final int? points = int.tryParse(
_pointsController.text.trim(),
);

if (xp == null || points == null) {
return;
}

setState(() {
_saving = true;
});

// Return the values to the parent.
//
// The actual Supabase operation is performed
// by the parent after this dialog closes.
Navigator.of(context).pop(
<String, dynamic>{
'activity_name': activityName,
'xp_value': xp,
'points_value': points,
'interest_category_id':
_selectedCategoryId!,
},
);
}

// ============================================================
// ERROR
// ============================================================

void _showError(String message) {
if (!mounted) return;

ScaffoldMessenger.of(context)
..hideCurrentSnackBar()
..showSnackBar(
SnackBar(
content: Text(
message,
style: const TextStyle(
fontWeight: FontWeight.w600,
),
),
backgroundColor: Colors.red,
behavior:
SnackBarBehavior.floating,
margin: const EdgeInsets.all(16),
shape:
RoundedRectangleBorder(
borderRadius:
BorderRadius.circular(12),
),
),
);
}

// ============================================================
// BUILD
// ============================================================

@override
Widget build(BuildContext context) {
final double screenWidth =
MediaQuery.of(context).size.width;

final double dialogWidth =
screenWidth < 500
? screenWidth - 48
    : 430;

return AlertDialog(
backgroundColor: Colors.white,
surfaceTintColor: Colors.white,
shape: RoundedRectangleBorder(
borderRadius:
BorderRadius.circular(20),
),
titlePadding:
const EdgeInsets.fromLTRB(
24,
22,
24,
8,
),

// ========================================================
// TITLE
// ========================================================

title: Row(
children: [
Container(
width: 42,
height: 42,
decoration: BoxDecoration(
color:
const Color(0xFFFFF4D6),
borderRadius:
BorderRadius.circular(12),
),
child: const Icon(
Icons.bolt_rounded,
color: yellow,
size: 23,
),
),

const SizedBox(
width: 12,
),

Expanded(
child: Text(
_isEdit
? 'Edit XP Rule'
    : 'Add XP Rule',
style: const TextStyle(
color: navy,
fontSize: 18,
fontWeight:
FontWeight.w800,
),
),
),
],
),

// ========================================================
// FORM
// ========================================================

content: SizedBox(
width: dialogWidth,
child: SingleChildScrollView(
child: Form(
key: _formKey,
child: Column(
mainAxisSize:
MainAxisSize.min,
children: [
// ==================================================
// CATEGORY
// ==================================================

DropdownButtonFormField<int>(
value:
_selectedCategoryId,
isExpanded: true,
isDense: true,
decoration:
const InputDecoration(
labelText:
'Interest Category',
border:
OutlineInputBorder(),
contentPadding:
EdgeInsets.symmetric(
horizontal: 12,
vertical: 14,
),
),

items:
widget.categories
    .map(
(category) {
final int categoryId =
int.parse(
category['id']
    .toString(),
);

final String
categoryName =
category['name']
    ?.toString() ??
'Unknown';

return DropdownMenuItem<
int>(
value:
categoryId,
child: Row(
children: [
const Icon(
Icons
    .category_rounded,
size: 18,
color:
deepBlue,
),

const SizedBox(
width: 8,
),

Expanded(
child:
Text(
categoryName,
maxLines: 1,
overflow:
TextOverflow
    .ellipsis,
softWrap:
false,
style:
const TextStyle(
fontSize: 13,
),
),
),
],
),
);
},
).toList(),

onChanged:
_saving
? null
    : (value) {
setState(() {
_selectedCategoryId =
value;
});
},

validator: (value) {
if (value == null) {
return
'Please select a category';
}

return null;
},
),

const SizedBox(
height: 16,
),

// ==================================================
// ACTIVITY NAME
// ==================================================

TextFormField(
controller:
_nameController,
enabled: !_saving,
textInputAction:
TextInputAction.next,
decoration:
_inputDecoration(
label:
'Activity Name',
hint:
'e.g. Attraction Check-in',
icon:
Icons.task_alt_rounded,
),
validator: (value) {
final String text =
value?.trim() ?? '';

if (text.isEmpty) {
return
'Activity name is required.';
}

if (text.length < 3) {
return
'Activity name must be at least 3 characters.';
}

if (text.length > 100) {
return
'Activity name must not exceed 100 characters.';
}

return null;
},
),

const SizedBox(
height: 16,
),

// ==================================================
// XP REWARD
// ==================================================

TextFormField(
controller:
_xpController,
enabled: !_saving,
keyboardType:
TextInputType.number,
textInputAction:
TextInputAction.next,
decoration:
_inputDecoration(
label:
'XP Reward',
hint: 'e.g. 50',
icon:
Icons.bolt_rounded,
suffixText: 'XP',
),
validator: (value) {
final String text =
value?.trim() ?? '';

if (text.isEmpty) {
return
'XP reward is required.';
}

final int? xp =
int.tryParse(text);

if (xp == null) {
return
'XP must be a whole number.';
}

if (xp <= 0) {
return
'XP must be 0 or greater.';
}

if (xp > 100000) {
return
'XP must not exceed 100,000.';
}

return null;
},
),

const SizedBox(
height: 16,
),

// ==================================================
// POINTS REWARD
// ==================================================

TextFormField(
controller:
_pointsController,
enabled: !_saving,
keyboardType:
TextInputType.number,
textInputAction:
TextInputAction.done,
decoration:
_inputDecoration(
label:
'Points Reward',
hint: 'e.g. 20',
icon:
Icons.stars_rounded,
suffixText:
'Points',
),
validator: (value) {
final String text =
value?.trim() ?? '';

if (text.isEmpty) {
return
'Points reward is required.';
}

final int? points =
int.tryParse(text);

if (points == null) {
return
'Points must be a whole number.';
}

if (points <= 0) {
return
'Points must be 0 or greater.';
}

if (points > 100000) {
return
'Points must not exceed 100,000.';
}

return null;
},
onFieldSubmitted:
(_) => _submit(),
),
],
),
),
),
),

// ========================================================
// ACTIONS
// ========================================================

actionsPadding:
const EdgeInsets.fromLTRB(
20,
4,
20,
18,
),

actions: [
TextButton(
onPressed: _saving
? null
    : () {
Navigator.of(context)
    .pop();
},
style:
TextButton.styleFrom(
foregroundColor:
textGrey,
padding:
const EdgeInsets
    .symmetric(
horizontal: 18,
vertical: 12,
),
),
child: const Text(
'Cancel',
style: TextStyle(
fontWeight:
FontWeight.w600,
),
),
),

FilledButton.icon(
onPressed:
_saving ? null : _submit,
style:
FilledButton.styleFrom(
backgroundColor:
primaryBlue,
foregroundColor:
Colors.white,
padding:
const EdgeInsets
    .symmetric(
horizontal: 18,
vertical: 12,
),
shape:
RoundedRectangleBorder(
borderRadius:
BorderRadius.circular(
10,
),
),
),
icon: _saving
? const SizedBox(
width: 18,
height: 18,
child:
CircularProgressIndicator(
strokeWidth: 2,
color: Colors.white,
),
)
    : Icon(
_isEdit
? Icons.save_rounded
    : Icons.add_rounded,
size: 18,
),
label: Text(
_saving
? 'Saving...'
    : _isEdit
? 'Save Changes'
    : 'Add Rule',
style: const TextStyle(
fontWeight:
FontWeight.w700,
),
),
),
],
);
}
}
