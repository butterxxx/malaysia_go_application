// admin/services/report_data_service.dart
//
// Pulls the data for each report type and returns it as (headers, rows).
//
// Used by:
//   - ReportDetailScreen
//   - ReportExportService

import '../../database/database_link.dart';

enum ReportType {
user,
tourismContent,
community,
rewards,
}

extension ReportTypeLabel on ReportType {
String get title {
switch (this) {
case ReportType.user:
return 'User Report';

case ReportType.tourismContent:
return 'Tourism Content Report';

case ReportType.community:
return 'Community Report';

case ReportType.rewards:
return 'Rewards Report';
}
}
}

class ReportData {
final List<String> headers;
final List<List<dynamic>> rows;
final Map<String, String> summary;

ReportData({
required this.headers,
required this.rows,
required this.summary,
});
}

class ReportDataService {
static Future<ReportData> fetch(ReportType type) {
switch (type) {
case ReportType.user:
return _fetchUserReport();

case ReportType.tourismContent:
return _fetchTourismContentReport();

case ReportType.community:
return _fetchCommunityReport();

case ReportType.rewards:
return _fetchRewardsReport();
}
}

// ============================================================
// USER REPORT
// ============================================================

static Future<ReportData> _fetchUserReport() async {
final rows = await DatabaseLink.client
    .from('profiles')
    .select(
'full_name, email, role, xp, points, is_active, created_at',
)
    .order('created_at', ascending: false);

final data = List<Map<String, dynamic>>.from(rows as List);

final activeCount =
data.where((u) => u['is_active'] == true).length;

final adminCount =
data.where((u) => u['role'] == 'admin').length;

final suspendedCount =
data.where((u) => u['is_active'] == false).length;

return ReportData(
headers: const [
'Name',
'Email',
'Role',
'XP',
'Points',
'Active',
'Joined',
],
rows: data
    .map(
(u) => [
u['full_name'] ?? 'Unnamed',
u['email'] ?? '',
u['role'] ?? 'user',
u['xp'] ?? 0,
u['points'] ?? 0,
(u['is_active'] ?? true) ? 'Yes' : 'No',
_shortDate(u['created_at']),
],
)
    .toList(),
summary: {
'Total users': '${data.length}',
'Active': '$activeCount',
'Suspended': '$suspendedCount',
'Admins': '$adminCount',
},
);
}

// ============================================================
// TOURISM CONTENT REPORT
// ============================================================

static Future<ReportData> _fetchTourismContentReport() async {
final rows = await DatabaseLink.client
    .from('places')
    .select(
'name, city, place_type, rating, popularity_score, '
'is_active, is_featured, created_at',
)
    .order('popularity_score', ascending: false);

final data = List<Map<String, dynamic>>.from(rows as List);

final activeCount =
data.where((p) => p['is_active'] == true).length;

final featuredCount =
data.where((p) => p['is_featured'] == true).length;

return ReportData(
headers: const [
'Name',
'City',
'Type',
'Rating',
'Popularity',
'Active',
'Featured',
'Added',
],
rows: data
    .map(
(p) => [
p['name'] ?? '',
p['city'] ?? '',
p['place_type'] ?? '',
p['rating'] ?? '-',
p['popularity_score'] ?? 0,
(p['is_active'] ?? true) ? 'Yes' : 'No',
(p['is_featured'] ?? false) ? 'Yes' : 'No',
_shortDate(p['created_at']),
],
)
    .toList(),
summary: {
'Total places': '${data.length}',
'Active': '$activeCount',
'Featured': '$featuredCount',
},
);
}

// ============================================================
// COMMUNITY REPORT
// ============================================================

static Future<ReportData> _fetchCommunityReport() async {
final rows = await DatabaseLink.client
    .from('posts')
    .select(
'content, visibility, status, location_name, created_at, '
'profiles!post_user_id_fkey(full_name)',
)
    .order('created_at', ascending: false);

final data = List<Map<String, dynamic>>.from(rows as List);

final publicCount =
data.where((p) => p['visibility'] == 'public').length;

return ReportData(
headers: const [
'Author',
'Content',
'Visibility',
'Location',
'Posted',
],
rows: data.map((p) {
final profile =
p['profiles'] as Map<String, dynamic>?;

final content =
p['content'] as String? ?? '';

return [
profile?['full_name'] ?? 'Unknown',
content.length > 60
? '${content.substring(0, 60)}...'
    : content,
p['visibility'] ?? '-',
p['location_name'] ?? '-',
_shortDate(p['created_at']),
];
}).toList(),
summary: {
'Total posts': '${data.length}',
'Public': '$publicCount',
},
);
}

// ============================================================
// REWARDS REPORT
// ============================================================

static Future<ReportData> _fetchRewardsReport() async {
try {
// ----------------------------------------------------------
// 1. Load reward redemptions.
//
// We intentionally do NOT use:
//
// profiles!reward_redemptions_user_id_fkey(...)
//
// because reward_redemptions.user_id references auth.users,
// not profiles directly.
// ----------------------------------------------------------

final redemptionResponse = await DatabaseLink.client
    .from('reward_redemptions')
    .select(
'id, user_id, voucher_id, postcard_id, status, redeemed_at',
)
    .order('redeemed_at', ascending: false);

final data = List<Map<String, dynamic>>.from(
redemptionResponse as List,
);

print(
'REWARDS REPORT: ${data.length} redemption(s) loaded',
);

// ----------------------------------------------------------
// 2. Collect user IDs.
// ----------------------------------------------------------

final userIds = data
    .map((r) => r['user_id'])
    .where((id) => id != null)
    .map((id) => id.toString())
    .toSet()
    .toList();

// ----------------------------------------------------------
// 3. Collect voucher IDs.
// ----------------------------------------------------------

final voucherIds = data
    .map((r) => r['voucher_id'])
    .where((id) => id != null)
    .map((id) => id.toString())
    .toSet()
    .toList();

// ----------------------------------------------------------
// 4. Load profiles separately.
// ----------------------------------------------------------

final Map<String, Map<String, dynamic>> profilesById = {};

if (userIds.isNotEmpty) {
final profileResponse = await DatabaseLink.client
    .from('profiles')
    .select('id, full_name')
    .inFilter('id', userIds);

final profiles =
List<Map<String, dynamic>>.from(
profileResponse as List,
);

for (final profile in profiles) {
profilesById[profile['id'].toString()] = profile;
}
}

// ----------------------------------------------------------
// 5. Load vouchers separately.
// ----------------------------------------------------------

final Map<String, Map<String, dynamic>> vouchersById = {};

if (voucherIds.isNotEmpty) {
final voucherResponse = await DatabaseLink.client
    .from('vouchers')
    .select(
'id, title, business_name, points_required',
)
    .inFilter('id', voucherIds);

final vouchers =
List<Map<String, dynamic>>.from(
voucherResponse as List,
);

for (final voucher in vouchers) {
vouchersById[voucher['id'].toString()] = voucher;
}
}

// ----------------------------------------------------------
// 6. Calculate statistics.
// ----------------------------------------------------------

final pending = data
    .where(
(r) =>
r['status']?.toString().toLowerCase() ==
'pending',
)
    .length;

final completed = data
    .where(
(r) =>
r['status']?.toString().toLowerCase() ==
'completed',
)
    .length;

final cancelled = data
    .where(
(r) =>
r['status']?.toString().toLowerCase() ==
'cancelled',
)
    .length;

// ----------------------------------------------------------
// 7. Build table rows.
// ----------------------------------------------------------

final reportRows = data.map((r) {
final userId = r['user_id']?.toString();

final voucherId = r['voucher_id']?.toString();

final profile =
userId != null
? profilesById[userId]
    : null;

final voucher =
voucherId != null
? vouchersById[voucherId]
    : null;

return [
profile?['full_name'] ?? 'Unknown',
voucher?['title'] ?? '-',
voucher?['business_name'] ?? '-',
voucher?['points_required'] ?? 0,
r['status'] ?? 'pending',
_shortDate(r['redeemed_at']),
];
}).toList();

// ----------------------------------------------------------
// 8. Return report.
// ----------------------------------------------------------

return ReportData(
headers: const [
'User',
'Voucher',
'Business',
'Points',
'Status',
'Redeemed',
],
rows: reportRows,
summary: {
'Total redemptions': '${data.length}',
'Pending': '$pending',
'Completed': '$completed',
'Cancelled': '$cancelled',
},
);
} catch (e) {
print('REWARDS REPORT ERROR: $e');

rethrow;
}
}

// ============================================================
// DATE HELPER
// ============================================================

static String _shortDate(String? iso) {
if (iso == null) {
return '-';
}

final dt = DateTime.tryParse(iso);

if (dt == null) {
return '-';
}

return '${dt.year}-'
'${dt.month.toString().padLeft(2, '0')}-'
'${dt.day.toString().padLeft(2, '0')}';
}
}

