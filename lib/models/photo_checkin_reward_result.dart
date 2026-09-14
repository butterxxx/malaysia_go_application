class PhotoCheckInRewardResult {
  final String checkInId;
  final bool alreadyCheckedIn;
  final int xpAwarded;
  final int pointsAwarded;
  final String rewardCode;
  final String rewardCategoryName;
  final String? photoUrl;

  const PhotoCheckInRewardResult({
    required this.checkInId,
    required this.alreadyCheckedIn,
    required this.xpAwarded,
    required this.pointsAwarded,
    required this.rewardCode,
    required this.rewardCategoryName,
    this.photoUrl,
  });

  factory PhotoCheckInRewardResult.fromRpc(dynamic raw) {
    dynamic value = raw;

    if (value is List && value.isNotEmpty) {
      value = value.first;
    }

    final Map<String, dynamic> map = value is Map
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};

    int readInt(String key) {
      final dynamic v = map[key];
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    bool readBool(String key) {
      final dynamic v = map[key];
      if (v is bool) return v;
      final String s = v?.toString().toLowerCase() ?? '';
      return s == 'true' || s == '1';
    }

    return PhotoCheckInRewardResult(
      checkInId: (map['checkin_id'] ?? map['id'] ?? '').toString(),
      alreadyCheckedIn: readBool('already_checked_in'),
      xpAwarded: readInt('xp_awarded'),
      pointsAwarded: readInt('points_awarded'),
      rewardCode: (map['reward_code'] ?? '').toString(),
      rewardCategoryName:
          (map['reward_category_name'] ?? '').toString(),
      photoUrl: (map['photo_url'] ?? '').toString().trim().isEmpty
          ? null
          : map['photo_url'].toString(),
    );
  }
}
