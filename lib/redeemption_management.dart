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
// MALAYSIA GO ADMIN THEME
// ============================================================

static const Color navy = Color(0xFF102257);
static const Color deepBlue = Color(0xFF064A86);
static const Color primaryBlue = Color(0xFF2E7CF6);
static const Color yellow = Color(0xFFFFB51B);

static const Color background = Color(0xFFF6F7FB);
static const Color textGrey = Color(0xFF7A8499);
static const Color borderGrey = Color(0xFFE7EAF0);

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

// ========================================================
// APP BAR
// ========================================================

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

// ======================================================
// TAB BAR
// ======================================================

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

indicatorPadding: const EdgeInsets.only(
left: 5,
right: 5,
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

// ========================================================
// TAB CONTENT
// ========================================================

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

// ============================================================
// XP RULES TAB
// ============================================================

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

bool _loading = true;

List<Map<String, dynamic>> _rules = [];

@override
void initState() {
super.initState();

_fetchRules();
}

// ============================================================
// FETCH XP RULES
// ============================================================

Future<void> _fetchRules() async {
if (mounted) {
setState(() {
_loading = true;
});
}

try {
final response = await DatabaseLink.client
    .from('xp_rules')
    .select('*')
    .order(
'activity_name',
ascending: true,
);

final rules = (response as List)
    .map(
(item) => Map<String, dynamic>.from(item),
)
    .toList();

if (!mounted) return;

setState(() {
_rules = rules;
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
// ADD / EDIT XP RULE
// ============================================================

Future<void> _showRuleForm([
Map<String, dynamic>? rule,
]) async {
final bool isEdit = rule != null;

final TextEditingController nameController =
TextEditingController(
text: rule?['activity_name']?.toString() ?? '',
);

final TextEditingController xpController =
TextEditingController(
text: rule?['xp_value']?.toString() ?? '50',
);

final GlobalKey<FormState> formKey =
GlobalKey<FormState>();

final result = await showDialog<bool>(
context: context,
builder: (dialogContext) {
return AlertDialog(
backgroundColor: Colors.white,
surfaceTintColor: Colors.white,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(20),
),

titlePadding: const EdgeInsets.fromLTRB(
24,
22,
24,
8,
),

title: Row(
children: [
Container(
width: 42,
height: 42,

decoration: BoxDecoration(
color: const Color(0xFFFFF4D6),
borderRadius: BorderRadius.circular(12),
),

child: const Icon(
Icons.bolt_rounded,
color: yellow,
size: 23,
),
),

const SizedBox(width: 12),

Expanded(
child: Text(
isEdit
? 'Edit XP Rule'
    : 'Add XP Rule',
style: const TextStyle(
color: navy,
fontSize: 18,
fontWeight: FontWeight.w800,
),
),
),
],
),

content: SizedBox(
width: 430,

child: Form(
key: formKey,

child: Column(
mainAxisSize: MainAxisSize.min,

children: [
// ==================================================
// ACTIVITY NAME
// ==================================================

TextFormField(
controller: nameController,

textInputAction:
TextInputAction.next,

decoration: _inputDecoration(
label: 'Activity Name',
hint:
'e.g. Complete an exercise',
icon: Icons.task_alt_rounded,
),

validator: (value) {
final text =
value?.trim() ?? '';

if (text.isEmpty) {
return 'Activity name is required.';
}

if (text.length < 3) {
return 'Activity name must be at least 3 characters.';
}

if (text.length > 100) {
return 'Activity name must not exceed 100 characters.';
}

return null;
},
),

const SizedBox(height: 16),

// ==================================================
// XP VALUE
// ==================================================

TextFormField(
controller: xpController,

keyboardType:
TextInputType.number,

textInputAction:
TextInputAction.done,

decoration: _inputDecoration(
label: 'XP Reward',
hint: 'e.g. 50',
icon: Icons.bolt_rounded,
suffixText: 'XP',
),

validator: (value) {
final text =
value?.trim() ?? '';

if (text.isEmpty) {
return 'XP reward is required.';
}

final xp =
int.tryParse(text);

if (xp == null) {
return 'XP must be a whole number.';
}

if (xp < 0) {
return 'XP must be 0 or greater.';
}

if (xp > 100000) {
return 'XP must not exceed 100,000.';
}

return null;
},

onFieldSubmitted: (_) {
_saveRule(
dialogContext,
formKey,
nameController,
xpController,
isEdit,
rule,
);
},
),
],
),
),
),

actionsPadding: const EdgeInsets.fromLTRB(
20,
4,
20,
18,
),

actions: [
TextButton(
onPressed: () {
Navigator.pop(
dialogContext,
false,
);
},

style: TextButton.styleFrom(
foregroundColor: textGrey,
padding: const EdgeInsets.symmetric(
horizontal: 18,
vertical: 12,
),
),

child: const Text(
'Cancel',
style: TextStyle(
fontWeight: FontWeight.w600,
),
),
),

FilledButton.icon(
onPressed: () {
_saveRule(
dialogContext,
formKey,
nameController,
xpController,
isEdit,
rule,
);
},

style: FilledButton.styleFrom(
backgroundColor: primaryBlue,
foregroundColor: Colors.white,

padding: const EdgeInsets.symmetric(
horizontal: 18,
vertical: 12,
),

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(10),
),
),

icon: Icon(
isEdit
? Icons.save_rounded
    : Icons.add_rounded,
size: 18,
),

label: Text(
isEdit
? 'Save Changes'
    : 'Add Rule',
style: const TextStyle(
fontWeight: FontWeight.w700,
),
),
),
],
);
},
);

nameController.dispose();
xpController.dispose();

if (result == true) {
await _fetchRules();

if (!mounted) return;

_showMessage(
isEdit
? 'XP rule updated successfully.'
    : 'XP rule added successfully.',
);
}
}

// ============================================================
// SAVE XP RULE
// ============================================================

Future<void> _saveRule(
BuildContext dialogContext,
GlobalKey<FormState> formKey,
TextEditingController nameController,
TextEditingController xpController,
bool isEdit,
Map<String, dynamic>? rule,
) async {
if (!formKey.currentState!.validate()) {
return;
}

final String activityName =
nameController.text.trim();

final int xp =
int.parse(
xpController.text.trim(),
);

final payload = {
'activity_name': activityName,
'xp_value': xp,
};

try {
if (isEdit) {
await DatabaseLink.client
    .from('xp_rules')
    .update(payload)
    .eq(
'id',
rule!['id'],
);
} else {
await DatabaseLink.client
    .from('xp_rules')
    .insert(payload);
}

if (!mounted) return;

Navigator.pop(
dialogContext,
true,
);
} catch (e, stackTrace) {
debugPrint(
'SAVE XP RULE ERROR: $e',
);

debugPrintStack(
stackTrace: stackTrace,
);

if (!mounted) return;

_showMessage(
'Failed to save XP rule.',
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
// SNACKBAR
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
// BUILD
// ============================================================

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: background,

floatingActionButton: FloatingActionButton.extended(
onPressed: () => _showRuleForm(),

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

body: _loading
? const Center(
child: CircularProgressIndicator(
color: primaryBlue,
),
)
    : RefreshIndicator(
color: primaryBlue,

onRefresh: _fetchRules,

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

itemBuilder: (
context,
index,
) {
return _buildRuleCard(
_rules[index],
);
},
),
),
);
}

// ============================================================
// XP RULE CARD
// ============================================================

Widget _buildRuleCard(
Map<String, dynamic> rule,
) {
final String name =
rule['activity_name']?.toString() ?? '';

final String xp =
rule['xp_value']?.toString() ?? '0';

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
color: Colors.black.withOpacity(
0.025,
),
blurRadius: 10,
offset: const Offset(
0,
3,
),
),
],
),

child: ListTile(
contentPadding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 8,
),

// ======================================================
// ICON
// ======================================================

leading: Container(
width: 46,
height: 46,

decoration: BoxDecoration(
color: const Color(0xFFFFF4D6),
borderRadius: BorderRadius.circular(13),
),

child: const Icon(
Icons.bolt_rounded,
color: yellow,
size: 24,
),
),

// ======================================================
// ACTIVITY NAME
// ======================================================

title: Text(
name,

maxLines: 2,
overflow: TextOverflow.ellipsis,

style: const TextStyle(
color: navy,
fontWeight: FontWeight.w700,
fontSize: 15,
),
),

// ======================================================
// DESCRIPTION
// ======================================================

subtitle: const Padding(
padding: EdgeInsets.only(
top: 5,
),

child: Text(
'Activity reward',
style: TextStyle(
fontSize: 12,
color: textGrey,
),
),
),

// ======================================================
// XP + EDIT
// ======================================================

trailing: Row(
mainAxisSize: MainAxisSize.min,

children: [
Container(
padding: const EdgeInsets.symmetric(
horizontal: 10,
vertical: 6,
),

decoration: BoxDecoration(
color: const Color(0xFFEAF2FF),
borderRadius: BorderRadius.circular(9),
),

child: Text(
'+$xp XP',

style: const TextStyle(
color: primaryBlue,
fontSize: 12,
fontWeight: FontWeight.w800,
),
),
),

const SizedBox(
width: 6,
),

IconButton(
tooltip: 'Edit XP Rule',

onPressed: () => _showRuleForm(
rule,
),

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

Center(
child: Text(
'Create rules to define how users earn XP.',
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
