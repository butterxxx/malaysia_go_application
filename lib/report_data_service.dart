// admin/services/report_data_service.dart
//
// Pulls the data for each report type and returns it as (headers, rows) —
// the exact shape ReportExportService and the on-screen table both expect.

import '../../database/database_link.dart';

enum ReportType { user, tourismContent, community, rewards }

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
  final Map<String, String> summary; // small stat chips shown above the table

  ReportData({required this.headers, required this.rows, required this.summary});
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

  // ---------------- USER REPORT ----------------
  static Future<ReportData> _fetchUserReport() async {
    final rows = await DatabaseLink.client
        .from('profiles')
        .select(
      'full_name, email, role, xp, points, is_active, created_at',
    )
        .order('created_at', ascending: false);

    final data = List<Map<String, dynamic>>.from(rows as List);

    final activeCount = data.where((u) => u['is_active'] == true).length;
    final adminCount = data.where((u) => u['role'] == 'admin').length;
    final suspendedCount = data.where((u) => u['is_active'] == false).length;

    return ReportData(
      headers: const ['Name', 'Email', 'Role', 'XP', 'Points', 'Active', 'Joined'],
      rows: data
          .map((u) => [
        u['full_name'] ?? 'Unnamed',
        u['email'] ?? '',
        u['role'] ?? 'user',
        u['xp'] ?? 0,
        u['points'] ?? 0,
        (u['is_active'] ?? true) ? 'Yes' : 'No',
        _shortDate(u['created_at']),
      ])
          .toList(),
      summary: {
        'Total users': '${data.length}',
        'Active': '$activeCount',
        'Suspended': '$suspendedCount',
        'Admins': '$adminCount',
      },
    );
  }

  // ---------------- TOURISM CONTENT REPORT ----------------
  static Future<ReportData> _fetchTourismContentReport() async {
    final rows = await DatabaseLink.client
        .from('places')
        .select(
      'name, city, place_type, rating, popularity_score, is_active, is_featured, created_at',
    )
        .order('popularity_score', ascending: false);

    final data = List<Map<String, dynamic>>.from(rows as List);

    final activeCount = data.where((p) => p['is_active'] == true).length;
    final featuredCount = data.where((p) => p['is_featured'] == true).length;

    return ReportData(
      headers: const ['Name', 'City', 'Type', 'Rating', 'Popularity', 'Active', 'Featured', 'Added'],
      rows: data
          .map((p) => [
        p['name'] ?? '',
        p['city'] ?? '',
        p['place_type'] ?? '',
        p['rating'] ?? '-',
        p['popularity_score'] ?? 0,
        (p['is_active'] ?? true) ? 'Yes' : 'No',
        (p['is_featured'] ?? false) ? 'Yes' : 'No',
        _shortDate(p['created_at']),
      ])
          .toList(),
      summary: {
        'Total places': '${data.length}',
        'Active': '$activeCount',
        'Featured': '$featuredCount',
      },
    );
  }

  // ---------------- COMMUNITY REPORT ----------------
  static Future<ReportData> _fetchCommunityReport() async {
    final rows = await DatabaseLink.client
        .from('posts')
        .select(
      'content, visibility, status, location_name, created_at, '
          'profiles!post_user_id_fkey(full_name)',
    )
        .order('created_at', ascending: false);

    final data = List<Map<String, dynamic>>.from(rows as List);

    final publicCount = data.where((p) => p['visibility'] == 'public').length;

    return ReportData(
      headers: const ['Author', 'Content', 'Visibility', 'Location', 'Posted'],
      rows: data.map((p) {
        final profile = p['profiles'] as Map<String, dynamic>?;
        final content = (p['content'] as String? ?? '');
        return [
          profile?['full_name'] ?? 'Unknown',
          content.length > 60 ? '${content.substring(0, 60)}...' : content,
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

  // ---------------- REWARDS REPORT ----------------
  static Future<ReportData> _fetchRewardsReport() async {
    final rows = await DatabaseLink.client
        .from('reward_redemptions')
        .select(
      'status, redeemed_at, profiles!reward_redemptions_user_id_fkey(full_name), '
          'vouchers(title, business_name, points_required)',
    )
        .order('redeemed_at', ascending: false);

    final data = List<Map<String, dynamic>>.from(rows as List);

    final pending = data.where((r) => r['status'] == 'pending').length;
    final completed = data.where((r) => r['status'] == 'completed').length;

    return ReportData(
      headers: const ['User', 'Voucher', 'Business', 'Points', 'Status', 'Redeemed'],
      rows: data.map((r) {
        final profile = r['profiles'] as Map<String, dynamic>?;
        final voucher = r['vouchers'] as Map<String, dynamic>?;
        return [
          profile?['full_name'] ?? 'Unknown',
          voucher?['title'] ?? '-',
          voucher?['business_name'] ?? '-',
          voucher?['points_required'] ?? 0,
          r['status'] ?? 'pending',
          _shortDate(r['redeemed_at']),
        ];
      }).toList(),
      summary: {
        'Total redemptions': '${data.length}',
        'Pending': '$pending',
        'Completed': '$completed',
      },
    );
  }

  static String _shortDate(String? iso) {
    if (iso == null) return '-';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '-';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}