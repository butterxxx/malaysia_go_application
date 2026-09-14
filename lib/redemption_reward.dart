import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_state.dart';
import 'app_theme.dart';
import 'database/database_link.dart';
import 'storage_helper.dart';

// =============================================================
// REWARD REDEMPTION PAGE
// =============================================================

class RewardRedemptionPage extends StatefulWidget {
  const RewardRedemptionPage({
    super.key,
  });

  @override
  State<RewardRedemptionPage> createState() =>
      _RewardRedemptionPageState();
}

class _RewardRedemptionPageState
    extends State<RewardRedemptionPage>
    with SingleTickerProviderStateMixin {
  // ===========================================================
  // STATE
  // ===========================================================

  final AppState state = AppState.instance;

  static const Color rewardBlue =
      AppColors.blueInfo;

  static const Color rewardBlueSoft =
      AppColors.blueInfoSoft;

  String selectedTab = 'All Rewards';

  bool _isLoading = true;
  bool _isRedeeming = false;
  bool _soundEnabled = false;
  bool _soundPermissionAsked = false;
  List<Map<String, dynamic>> _vouchers = [];

  List<Map<String, dynamic>> _redemptionHistory = [];

  final TextEditingController _voucherCodeController =
  TextEditingController();

  final AudioPlayer _audioPlayer =
  AudioPlayer();

  late AnimationController _shakeController;

  // ===========================================================
  // INIT
  // ===========================================================
  @override
  void initState() {
    super.initState();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: 450,
      ),
    );

    _loadData();

    // Ask the user whether sound effects should be enabled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _askSoundPermission();
      }
    });
  }
  // ===========================================================
  // DISPOSE
  // ===========================================================

  @override
  void dispose() {
    _voucherCodeController.dispose();

    _shakeController.dispose();

    _audioPlayer.dispose();

    super.dispose();
  }

  Future<void> _askSoundPermission() async {
    if (_soundPermissionAsked) return;

    final prefs = await SharedPreferences.getInstance();

    if (prefs.getBool('sound_permission_asked') == true) {
      setState(() {
        _soundPermissionAsked = true;
        _soundEnabled = prefs.getBool('sound_enabled') ?? false;
      });
      return;
    }

    if (!mounted) return;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.volume_up_rounded),
              SizedBox(width: 8),
              Text('Enable Sound?'),
            ],
          ),
          content: const Text(
            'This app may play sound effects when a reward '
                'redemption succeeds or fails.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not Now'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enable Sound'),
            ),
          ],
        );
      },
    );

    await prefs.setBool('sound_permission_asked', true);
    await prefs.setBool('sound_enabled', result ?? false);

    if (!mounted) return;

    setState(() {
      _soundPermissionAsked = true;
      _soundEnabled = result ?? false;
    });
  }
  // ===========================================================
  // SUCCESS SOUND
  // ===========================================================
  Future<void> _playSuccessSound() async {
    if (!_soundEnabled) {
      return;
    }

    try {
      await _audioPlayer.stop();

      await _audioPlayer.play(
        AssetSource('sound/success.mp3'),
      );

      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint(
        'Success sound failed: $e',
      );
    }
  }
  // ===========================================================
  // ERROR SOUND
  // ===========================================================
  Future<void> _playErrorSound() async {
    if (!_soundEnabled) {
      return;
    }

    try {
      await _audioPlayer.stop();

      await _audioPlayer.play(
        AssetSource('sound/fail.mp3'),
      );

      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint(
        'Error sound failed: $e',
      );
    }
  }
  // ===========================================================
  // LOAD DATA
  // ===========================================================

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser =
          DatabaseLink
              .client
              .auth
              .currentUser;

      if (currentUser == null) {
        throw Exception(
          'No authenticated user.',
        );
      }

      // -------------------------------------------------------
      // LOAD LIVE XP
      // -------------------------------------------------------
// -------------------------------------------------------
// LOAD LIVE POINTS
// -------------------------------------------------------

      final profileRes =
      await DatabaseLink.client
          .from('profiles')
          .select('points')
          .eq(
        'id',
        currentUser.id,
      )
          .maybeSingle();

      if (profileRes != null &&
          profileRes['points'] != null) {
        final int livePoints =
        (profileRes['points'] as num)
            .toInt();

        state.setUserPoints(
          livePoints,
        );
      }

      // -------------------------------------------------------
      // LOAD ACTIVE VOUCHERS
      // -------------------------------------------------------

      final vouchersResponse =
      await DatabaseLink.client
          .from('vouchers')
          .select('*')
          .eq(
        'is_active',
        true,
      )
          .order(
        'created_at',
        ascending: false,
      );

      final allActiveVouchers =
      List<
          Map<String, dynamic>
      >.from(
        vouchersResponse,
      );

      // Code-only vouchers are intentionally hidden
      // from the normal reward list.
      //
      // They can still be redeemed through
      // the voucher-code field.
      final customerVisibleVouchers =
      allActiveVouchers
          .where(
            (voucher) =>
        voucher[
        'is_code_only'] !=
            true,
      )
          .toList();

      // -------------------------------------------------------
      // LOAD REDEMPTION HISTORY
      // -------------------------------------------------------

      final historyResponse =
      await DatabaseLink.client
          .from(
        'reward_redemptions',
      )
          .select(
        '*, vouchers(*)',
      )
          .eq(
        'user_id',
        currentUser.id,
      )
          .order(
        'redeemed_at',
        ascending: false,
      );

      final List<
          Map<String, dynamic>
      >
      mappedHistory =
      [];

      for (final raw
      in List<
          Map<String, dynamic>
      >.from(
        historyResponse,
      )) {
        final dynamic voucher =
        raw['vouchers'];

        if (voucher is! Map) {
          continue;
        }

        final Map<String, dynamic>
        voucherMap =
        Map<String, dynamic>.from(
          voucher,
        );

        final int discount =
        voucherMap[
        'discount_percent']
        is num
            ? (voucherMap[
        'discount_percent']
        as num)
            .toInt()
            : 10;

        // IMPORTANT:
        // Always use points_required when available.
        final int pointsRequired =
        voucherMap[
        'points_required']
        is num
            ? (voucherMap[
        'points_required']
        as num)
            .toInt()
            : discount * 150;

        mappedHistory.add({
          'id':
          voucherMap['id'],
          'voucher_id':
          raw['voucher_id'],
          'title':
          voucherMap['title'] ??
              'Voucher',
          'provider':
          voucherMap[
          'business_name'] ??
              'Local Partner',
          'business_name':
          voucherMap[
          'business_name'],
          'description':
          voucherMap[
          'description'],
          'category':
          voucherMap[
          'category'],
          'discount_percent':
          discount,
          'points':
          pointsRequired,
          'points_required':
          pointsRequired,
          'code':
          voucherMap['code'],
          'image_url':
          voucherMap[
          'image_url'],
          'expiry_date':
          voucherMap[
          'expiry_date'],
          'redeemed_at':
          raw['redeemed_at'],
          'status':
          raw['status'],
        });
      }

      if (!mounted) return;

      setState(() {
        _vouchers =
            customerVisibleVouchers;
        _redemptionHistory =
            mappedHistory;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Failed to load rewards: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to load rewards.',
          ),
          backgroundColor:
          AppColors.trailGreen,
        ),
      );
    }
  }

  // ===========================================================
  // DUPLICATE REDEMPTION CHECK
  // ===========================================================

  Future<bool> _hasAlreadyRedeemed(
      String userId,
      dynamic voucherId,
      ) async {
    try {
      final existingRedemption =
      await DatabaseLink.client
          .from(
        'reward_redemptions',
      )
          .select('id')
          .eq(
        'user_id',
        userId,
      )
          .eq(
        'voucher_id',
        voucherId,
      )
          .maybeSingle();

      return existingRedemption !=
          null;
    } catch (e) {
      debugPrint(
        'Failed to check previous redemption: $e',
      );

      return false;
    }
  }

  // ===========================================================
  // RESTORE LOCAL XP
  // ===========================================================

  void _restoreLocalPoints(
      int previousPoints,
      ) {
    state.setUserPoints(
      previousPoints,
    );

    debugPrint(
      'Local points restored to $previousPoints.',
    );
  }

  // ===========================================================
  // NORMAL VOUCHER REDEMPTION
  // ===========================================================

  Future<void> _redeemVoucher(
      Map<String, dynamic> item,
      ) async {
    if (_isRedeeming) return;

    final int pointsNeeded =
    item['points_required'] is num
        ? (item['points_required']
    as num)
        .toInt()
        : item['points'] is num
        ? (item['points'] as num)
        .toInt()
        : 0;

    // ---------------------------------------------------------
    // CHECK POINTS
    // ---------------------------------------------------------

    if (state.userPoints <
        pointsNeeded) {
      await _playErrorSound();

      if (!mounted) return;

      _showMessage(
        'You do not have enough XP to redeem this voucher.',
        isError: true,
      );

      return;
    }

    // ---------------------------------------------------------
    // CURRENT USER
    // ---------------------------------------------------------

    final currentUser =
        DatabaseLink
            .client
            .auth
            .currentUser;

    if (currentUser == null) {
      await _playErrorSound();

      _showMessage(
        'Please log in again.',
        isError: true,
      );

      return;
    }

    // ---------------------------------------------------------
    // DUPLICATE CHECK
    // ---------------------------------------------------------

    final alreadyRedeemed =
    await _hasAlreadyRedeemed(
      currentUser.id,
      item['id'],
    );

    if (alreadyRedeemed) {
      await _playErrorSound();

      if (!mounted) return;

      _showMessage(
        'You have already redeemed this voucher.',
        isError: true,
      );

      await _loadData();

      return;
    }

    final int previousPoints =
        state.userPoints;

    setState(() {
      _isRedeeming = true;
    });

    try {
      // -------------------------------------------------------
      // DEDUCT LOCAL XP
      // -------------------------------------------------------

      state.redeemVoucher(
        pointsNeeded,
      );

      // -------------------------------------------------------
      // INSERT REDEMPTION
      // -------------------------------------------------------

      await DatabaseLink.client
          .from(
        'reward_redemptions',
      )
          .insert({
        'user_id':
        currentUser.id,
        'voucher_id':
        item['id'],
        'status':
        'active',
        'redeemed_at':
        DateTime.now()
            .toIso8601String(),
      });

      // -------------------------------------------------------
      // UPDATE PROFILE XP
      // -------------------------------------------------------

      // -------------------------------------------------------
// UPDATE PROFILE POINTS
// -------------------------------------------------------

      await DatabaseLink.client
          .from('profiles')
          .update({
        'points':
        state.userPoints,
      }).eq(
        'id',
        currentUser.id,
      );

      // -------------------------------------------------------
      // SUCCESS
      // -------------------------------------------------------

      if (!mounted) return;

      setState(() {
        _isRedeeming = false;
      });

      await _showGiftAnimation(
        item,
      );

      await _loadData();
    } catch (e) {
      debugPrint(
        'Voucher redemption failed: $e',
      );

      // -------------------------------------------------------
      // ROLLBACK LOCAL XP
      // -------------------------------------------------------

      _restoreLocalPoints(
        previousPoints,
      );

      await _playErrorSound();

      if (!mounted) return;

      setState(() {
        _isRedeeming = false;
      });

      _showMessage(
        'Voucher redemption failed. Your XP has been restored.',
        isError: true,
      );

      await _loadData();
    }
  }

  // ===========================================================
  // CODE REDEMPTION
  // ===========================================================

  Future<void> _redeemVoucherByCode() async {
    final String code =
    _voucherCodeController.text
        .trim();

    if (code.isEmpty) {
      await _playErrorSound();

      _showMessage(
        'Please enter a voucher code.',
        isError: true,
      );

      return;
    }

    if (_isRedeeming) return;

    final currentUser =
        DatabaseLink
            .client
            .auth
            .currentUser;

    if (currentUser == null) {
      await _playErrorSound();

      _showMessage(
        'Please log in again.',
        isError: true,
      );

      return;
    }

    setState(() {
      _isRedeeming = true;
    });

    try {
      // -------------------------------------------------------
      // FIND ACTIVE VOUCHER
      //
      // IMPORTANT:
      // Do NOT filter is_code_only here.
      // Code-only vouchers must remain redeemable.
      // -------------------------------------------------------

      final voucher =
      await DatabaseLink.client
          .from('vouchers')
          .select('*')
          .eq(
        'code',
        code,
      )
          .eq(
        'is_active',
        true,
      )
          .maybeSingle();

      if (voucher == null) {
        throw Exception(
          'Invalid or inactive voucher code.',
        );
      }

      // -------------------------------------------------------
      // POINTS REQUIRED
      // -------------------------------------------------------

      final int discount =
      voucher[
      'discount_percent']
      is num
          ? (voucher[
      'discount_percent']
      as num)
          .toInt()
          : 10;

      final int pointsNeeded =
      voucher[
      'points_required']
      is num
          ? (voucher[
      'points_required']
      as num)
          .toInt()
          : discount * 150;

      // -------------------------------------------------------
      // CHECK XP
      // -------------------------------------------------------

      if (state.userPoints <
          pointsNeeded) {
        throw Exception(
          'You do not have enough XP.',
        );
      }

      // -------------------------------------------------------
      // DUPLICATE CHECK
      // -------------------------------------------------------

      final alreadyRedeemed =
      await _hasAlreadyRedeemed(
        currentUser.id,
        voucher['id'],
      );

      if (alreadyRedeemed) {
        throw Exception(
          'You have already redeemed this voucher.',
        );
      }

      final int previousPoints =
          state.userPoints;

      try {
        // -----------------------------------------------------
        // DEDUCT LOCAL XP
        // -----------------------------------------------------

        state.redeemVoucher(
          pointsNeeded,
        );

        // -----------------------------------------------------
        // INSERT REDEMPTION
        // -----------------------------------------------------

        await DatabaseLink.client
            .from(
          'reward_redemptions',
        )
            .insert({
          'user_id':
          currentUser.id,
          'voucher_id':
          voucher['id'],
          'status':
          'active',
          'redeemed_at':
          DateTime.now()
              .toIso8601String(),
        });

        // -----------------------------------------------------
        // UPDATE XP
        // -----------------------------------------------------

        await DatabaseLink.client
            .from('profiles')
            .update({
          'xp':
          state.userPoints,
        }).eq(
          'id',
          currentUser.id,
        );
      } catch (e) {
        _restoreLocalPoints(
          previousPoints,
        );

        rethrow;
      }

      // -------------------------------------------------------
      // SUCCESS
      // -------------------------------------------------------

      _voucherCodeController.clear();

      if (!mounted) return;

      setState(() {
        _isRedeeming = false;
      });

      await _showGiftAnimation(
        Map<String, dynamic>.from(
          voucher,
        )..addAll({
          'points':
          pointsNeeded,
          'points_required':
          pointsNeeded,
          'provider':
          voucher[
          'business_name'],
        }),
      );

      await _loadData();
    } catch (e) {
      debugPrint(
        'Code redemption failed: $e',
      );

      await _playErrorSound();

      if (!mounted) return;

      setState(() {
        _isRedeeming = false;
      });

      final String message =
      e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      _showMessage(
        message,
        isError: true,
      );
    }
  }

  // ===========================================================
  // GIFT ANIMATION
  // ===========================================================

  Future<void> _showGiftAnimation(
      Map<String, dynamic> item,
      ) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withOpacity(
        0.72,
      ),
      builder: (_) {
        return _GiftRedemptionAnimation(
          item: item,
          onSuccess:
          _playSuccessSound,
        );
      },
    );
  }

  // ===========================================================
  // MESSAGE
  // ===========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
        backgroundColor: isError
            ? Colors.red.shade600
            : AppColors.trailGreen,
        behavior:
        SnackBarBehavior.floating,
      ),
    );
  }

  // ===========================================================
  // DISPLAY ITEMS
  // ===========================================================

  List<Map<String, dynamic>>
  _getDisplayedItems() {
    // ---------------------------------------------------------
    // HISTORY
    //
    // IMPORTANT:
    // Return immediately.
    // History must NOT be filtered by category.
    // ---------------------------------------------------------

    if (selectedTab ==
        'History') {
      return List<
          Map<String, dynamic>>
          .from(
        _redemptionHistory,
      );
    }

    List<Map<String, dynamic>>
    items =
    List<
        Map<String, dynamic>>
        .from(
      _vouchers,
    );

    // ---------------------------------------------------------
    // REMOVE ALREADY REDEEMED VOUCHERS
    // ---------------------------------------------------------

    final Set<String>
    redeemedVoucherIds =
    _redemptionHistory
        .map(
          (history) =>
          history[
          'voucher_id']
              ?.toString(),
    )
        .where(
          (id) =>
      id != null &&
          id.isNotEmpty,
    )
        .cast<String>()
        .toSet();

    items =
        items.where(
              (voucher) {
            final String? voucherId =
            voucher['id']
                ?.toString();

            if (voucherId == null ||
                voucherId.isEmpty) {
              return true;
            }

            return !redeemedVoucherIds
                .contains(
              voucherId,
            );
          },
        ).toList();

    // ---------------------------------------------------------
    // CATEGORY FILTER
    // ---------------------------------------------------------

    switch (selectedTab) {
      case 'All Rewards':
        break;

      case 'Vouchers':
        break;

      case 'Food':
        items =
            items.where(
                  (item) {
                final String category =
                    item['category']
                        ?.toString()
                        .trim()
                        .toLowerCase() ??
                        '';

                return category ==
                    'food & dining' ||
                    category == 'cafes';
              },
            ).toList();
        break;

      case 'Attractions':
        items =
            items.where(
                  (item) {
                final String category =
                    item['category']
                        ?.toString()
                        .trim()
                        .toLowerCase() ??
                        '';

                return category ==
                    'attractions';
              },
            ).toList();
        break;

      case 'Shopping':
        items =
            items.where(
                  (item) {
                final String category =
                    item['category']
                        ?.toString()
                        .trim()
                        .toLowerCase() ??
                        '';

                return category ==
                    'shopping';
              },
            ).toList();
        break;

      default:
        items =
            items.where(
                  (item) {
                final String category =
                    item['category']
                        ?.toString()
                        .trim()
                        .toLowerCase() ??
                        '';

                return category ==
                    selectedTab
                        .trim()
                        .toLowerCase();
              },
            ).toList();
    }

    return items;
  }

  // ===========================================================
  // CATEGORY ICON
  // ===========================================================

  IconData _getCategoryIcon(
      String category,
      ) {
    switch (category) {
      case 'Food':
        return Icons
            .restaurant_rounded;

      case 'Attractions':
        return Icons
            .attractions_rounded;

      case 'Shopping':
        return Icons
            .shopping_bag_rounded;

      case 'History':
        return Icons
            .history_rounded;

      case 'Vouchers':
        return Icons
            .confirmation_number_rounded;

      default:
        return Icons
            .grid_view_rounded;
    }
  }

  // ===========================================================
  // IMAGE URL
  // ===========================================================

  String _getImageUrl(
      Map<String, dynamic> item,
      ) {
    final dynamic raw =
    item['image_url'];

    if (raw == null) {
      return '';
    }

    final String imagePath =
    raw.toString().trim();

    if (imagePath.isEmpty) {
      return '';
    }

    try {
      return StorageHelper
          .getVoucherUrl(
        imagePath,
      );
    } catch (e) {
      debugPrint(
        'Voucher image URL failed: $e',
      );

      return imagePath;
    }
  }

  // ===========================================================
  // HISTORY TAP
  // ===========================================================

  void _showHistoryVoucher(
      Map<String, dynamic> item,
      ) {
    _showClaimModal(
      item,
      isHistoryItem: true,
    );
  }

  // ===========================================================
  // CLAIM MODAL
  // ===========================================================

  void _showClaimModal(
      Map<String, dynamic> item, {
        required bool isHistoryItem,
      }) {
    final String code =
    item['code']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? item['code'].toString()
        : 'Voucher code unavailable';

    final String category =
        item['category']
            ?.toString() ??
            'Voucher';

    final String points =
        item['points']
            ?.toString() ??
            item['points_required']
                ?.toString() ??
            '0';

    final String title =
        item['title']
            ?.toString() ??
            'Voucher';

    final String provider =
        item['provider']
            ?.toString() ??
            item['business_name']
                ?.toString() ??
            'Local Partner';

    showDialog(
      context: context,
      builder: (
          dialogContext,
          ) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          const EdgeInsets
              .symmetric(
            horizontal: 24,
          ),
          child: Container(
            padding:
            const EdgeInsets.all(
              20,
            ),
            decoration:
            BoxDecoration(
              color:
              AppColors.card,
              borderRadius:
              BorderRadius.circular(
                24,
              ),
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                // ------------------------------------------------
                // ICON
                // ------------------------------------------------

                Container(
                  width: 64,
                  height: 64,
                  decoration:
                  BoxDecoration(
                    color:
                    AppColors
                        .trailGreenSoft,
                    shape:
                    BoxShape.circle,
                  ),
                  child:
                  const Icon(
                    Icons
                        .check_rounded,
                    color:
                    AppColors
                        .trailGreen,
                    size: 38,
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                Text(
                  isHistoryItem
                      ? 'Voucher Redeemed'
                      : 'Voucher Claimed!',
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    fontSize: 21,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    AppColors
                        .textDark,
                  ),
                ),

                const SizedBox(
                  height: 5,
                ),

                Text(
                  provider,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    fontSize: 12,
                    color:
                    AppColors
                        .textGray,
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                // ------------------------------------------------
                // QR CODE
                // ------------------------------------------------

                Container(
                  padding:
                  const EdgeInsets
                      .all(
                    12,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    Colors.white,
                    borderRadius:
                    BorderRadius
                        .circular(
                      16,
                    ),
                    border:
                    Border.all(
                      color:
                      AppColors
                          .cardBorder,
                    ),
                  ),
                  child:
                  code !=
                      'Voucher code unavailable'
                      ? QrImageView(
                    data: code,
                    version:
                    QrVersions
                        .auto,
                    size: 150,
                    backgroundColor:
                    Colors
                        .white,
                    eyeStyle:
                    const QrEyeStyle(
                      eyeShape:
                      QrEyeShape
                          .square,
                      color:
                      AppColors
                          .blueInfo,
                    ),
                    dataModuleStyle:
                    const QrDataModuleStyle(
                      dataModuleShape:
                      QrDataModuleShape
                          .square,
                      color:
                      AppColors
                          .blueInfo,
                    ),
                  )
                      : const SizedBox(
                    width: 150,
                    height: 150,
                    child:
                    Center(
                      child:
                      Icon(
                        Icons
                            .qr_code_rounded,
                        size:
                        100,
                        color:
                        AppColors
                            .textFaint,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 15,
                ),

                Text(
                  title,
                  maxLines: 2,
                  overflow:
                  TextOverflow.ellipsis,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    fontSize: 14,
                    fontWeight:
                    FontWeight.w700,
                    color:
                    AppColors
                        .textDark,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                // ------------------------------------------------
                // DETAILS
                // ------------------------------------------------

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration:
                      BoxDecoration(
                        color: AppColors
                            .xpOrangeSoft,
                        borderRadius:
                        BorderRadius
                            .circular(
                          9,
                        ),
                      ),
                      child:
                      Text(
                        '$points pts',
                        style:
                        const TextStyle(
                          color:
                          AppColors
                              .xpOrange,
                          fontSize: 11,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 6,
                    ),
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration:
                      BoxDecoration(
                        color: AppColors
                            .blueInfoSoft,
                        borderRadius:
                        BorderRadius
                            .circular(
                          9,
                        ),
                      ),
                      child:
                      Text(
                        isHistoryItem
                            ? 'Redeemed'
                            : category,
                        style:
                        const TextStyle(
                          color:
                          AppColors
                              .blueInfo,
                          fontSize: 10,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 14,
                ),

                const Text(
                  'Present QR to cashier or use code:',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    color:
                    AppColors
                        .textGray,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                SelectableText(
                  code,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    AppColors
                        .blueInfo,
                    fontSize: 16,
                    fontWeight:
                    FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(
                  height: 18,
                ),

                SizedBox(
                  width:
                  double.infinity,
                  child:
                  ElevatedButton(
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      AppColors
                          .blueInfo,
                      foregroundColor:
                      Colors.white,
                      elevation: 0,
                      minimumSize:
                      const Size(
                        double.infinity,
                        46,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          12,
                        ),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(
                        dialogContext,
                      ).pop();
                    },
                    child:
                    const Text(
                      'Done',
                      style:
                      TextStyle(
                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ===========================================================
  // CODE ENTRY DIALOG
  // ===========================================================

  void _showCodeDialog() {
    _voucherCodeController.clear();

    showDialog(
      context: context,
      builder: (
          dialogContext,
          ) {
        return AlertDialog(
          backgroundColor:
          AppColors.card,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              20,
            ),
          ),
          title:
          const Text(
            'Enter Voucher Code',
            style:
            TextStyle(
              fontWeight:
              FontWeight.w800,
              color:
              AppColors.textDark,
            ),
          ),
          content:
          TextField(
            controller:
            _voucherCodeController,
            textCapitalization:
            TextCapitalization
                .characters,
            decoration:
            InputDecoration(
              hintText:
              'e.g. MG-FOOD-100',
              filled: true,
              fillColor:
              AppColors
                  .background,
              border:
              OutlineInputBorder(
                borderRadius:
                BorderRadius
                    .circular(
                  12,
                ),
                borderSide:
                BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop();
              },
              child:
              const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              style:
              ElevatedButton
                  .styleFrom(
                backgroundColor:
                AppColors
                    .blueInfo,
                foregroundColor:
                Colors.white,
                elevation: 0,
              ),
              onPressed:
              _isRedeeming
                  ? null
                  : () async {
                Navigator.of(
                  dialogContext,
                ).pop();

                await _redeemVoucherByCode();
              },
              child:
              const Text(
                'Redeem',
              ),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================
  // BUILD
  // ===========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final displayedItems =
    _getDisplayedItems();

    final List<String>
    categories = [
      'All Rewards',
      'Vouchers',
      'Food',
      'Attractions',
      'Shopping',
    ];

    return Scaffold(
      backgroundColor:
      AppColors.background,
      appBar: AppBar(
        backgroundColor:
        AppColors.background,
        elevation: 0,
        centerTitle: false,
        title:
        const Text(
          'Rewards',
          style:
          TextStyle(
            color:
            AppColors.textDark,
            fontSize: 21,
            fontWeight:
            FontWeight.w800,
          ),
        ),
        actions: [
          // -----------------------------------------------------
          // XP
          // -----------------------------------------------------

          Container(
            margin:
            const EdgeInsets.only(
              right: 6,
              top: 10,
              bottom: 10,
            ),
            padding:
            const EdgeInsets
                .symmetric(
              horizontal: 10,
            ),
            decoration:
            BoxDecoration(
              color:
              AppColors.xpOrangeSoft,
              borderRadius:
              BorderRadius.circular(
                18,
              ),
            ),
            child:
            Row(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                const Icon(
                  Icons
                      .stars_rounded,
                  size: 17,
                  color:
                  AppColors.xpOrange,
                ),
                const SizedBox(
                  width: 4,
                ),
                Text(
                  '${state.userPoints}',
                  style:
                  const TextStyle(
                    color:
                    AppColors
                        .xpOrange,
                    fontSize: 12,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          // -----------------------------------------------------
          // CODE BUTTON
          // -----------------------------------------------------

          IconButton(
            tooltip:
            'Redeem code',
            icon:
            const Icon(
              Icons
                  .confirmation_number_outlined,
              color:
              AppColors.textDark,
            ),
            onPressed:
            _showCodeDialog,
          ),

          // -----------------------------------------------------
          // HISTORY
          // -----------------------------------------------------

          IconButton(
            tooltip:
            'Redemption history',
            icon:
            Icon(
              Icons
                  .history_rounded,
              color:
              selectedTab ==
                  'History'
                  ? AppColors
                  .blueInfo
                  : AppColors
                  .textDark,
            ),
            onPressed: () {
              setState(() {
                selectedTab =
                selectedTab ==
                    'History'
                    ? 'All Rewards'
                    : 'History';
              });
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child:
        CircularProgressIndicator(
          color:
          AppColors
              .blueInfo,
        ),
      )
          : RefreshIndicator(
        color:
        AppColors.blueInfo,
        onRefresh:
        _loadData,
        child:
        CustomScrollView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ------------------------------------------------
            // HEADER
            // ------------------------------------------------

            SliverToBoxAdapter(
              child:
              Padding(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  16,
                  4,
                  16,
                  12,
                ),
                child:
                Container(
                  padding:
                  const EdgeInsets
                      .all(
                    16,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    AppColors
                        .blueInfo,
                    borderRadius:
                    BorderRadius
                        .circular(
                      20,
                    ),
                  ),
                  child:
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration:
                        BoxDecoration(
                          color: Colors
                              .white
                              .withOpacity(
                            0.18,
                          ),
                          shape:
                          BoxShape
                              .circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .card_giftcard_rounded,
                          color: Colors
                              .white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(
                        width: 13,
                      ),
                      Expanded(
                        child:
                        Column(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                          children: [
                            const Text(
                              'Redeem your XP',
                              style:
                              TextStyle(
                                color:
                                Colors.white,
                                fontSize:
                                17,
                                fontWeight:
                                FontWeight.w800,
                              ),
                            ),
                            const SizedBox(
                              height: 3,
                            ),
                            Text(
                              'Use your travel XP to unlock exclusive rewards.',
                              style:
                              TextStyle(
                                color: Colors
                                    .white
                                    .withOpacity(
                                  0.88,
                                ),
                                fontSize:
                                11,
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

            // ------------------------------------------------
            // CATEGORY CHIPS
            // ------------------------------------------------

            if (selectedTab !=
                'History')
              SliverToBoxAdapter(
                child:
                SizedBox(
                  height: 50,
                  child:
                  ListView
                      .separated(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal:
                      16,
                    ),
                    scrollDirection:
                    Axis.horizontal,
                    itemCount:
                    categories
                        .length,
                    separatorBuilder:
                        (
                        _,
                        __,
                        ) =>
                    const SizedBox(
                      width: 7,
                    ),
                    itemBuilder:
                        (
                        context,
                        index,
                        ) {
                      final category =
                      categories[
                      index];

                      return _CategoryChip(
                        label:
                        category,
                        icon:
                        _getCategoryIcon(
                          category,
                        ),
                        selected:
                        selectedTab ==
                            category,
                        onTap:
                            () {
                          setState(
                                () {
                              selectedTab =
                                  category;
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ),

            // ------------------------------------------------
            // HISTORY HEADER
            // ------------------------------------------------

            if (selectedTab ==
                'History')
              SliverToBoxAdapter(
                child:
                Padding(
                  padding:
                  const EdgeInsets
                      .fromLTRB(
                    16,
                    10,
                    16,
                    8,
                  ),
                  child:
                  Row(
                    children: [
                      const Icon(
                        Icons
                            .history_rounded,
                        size: 20,
                        color:
                        AppColors
                            .blueInfo,
                      ),
                      const SizedBox(
                        width: 7,
                      ),
                      const Text(
                        'Redemption History',
                        style:
                        TextStyle(
                          color:
                          AppColors
                              .textDark,
                          fontSize:
                          15,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_redemptionHistory.length} redeemed',
                        style:
                        const TextStyle(
                          color:
                          AppColors
                              .textGray,
                          fontSize:
                          10,
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ------------------------------------------------
            // EMPTY STATE
            // ------------------------------------------------

            if (displayedItems.isEmpty)
              SliverFillRemaining(
                hasScrollBody:
                false,
                child:
                Center(
                  child:
                  Padding(
                    padding:
                    const EdgeInsets
                        .all(
                      30,
                    ),
                    child:
                    Column(
                      mainAxisSize:
                      MainAxisSize
                          .min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration:
                          BoxDecoration(
                            color:
                            AppColors
                                .blueInfoSoft,
                            shape:
                            BoxShape
                                .circle,
                          ),
                          child:
                          Icon(
                            selectedTab ==
                                'History'
                                ? Icons
                                .history_rounded
                                : Icons
                                .card_giftcard_rounded,
                            color:
                            AppColors
                                .blueInfo,
                            size: 36,
                          ),
                        ),
                        const SizedBox(
                          height: 15,
                        ),
                        Text(
                          selectedTab ==
                              'History'
                              ? 'No redeemed vouchers yet'
                              : 'No rewards available',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          const TextStyle(
                            color:
                            AppColors
                                .textDark,
                            fontSize:
                            16,
                            fontWeight:
                            FontWeight
                                .w800,
                          ),
                        ),
                        const SizedBox(
                          height: 5,
                        ),
                        Text(
                          selectedTab ==
                              'History'
                              ? 'Redeemed vouchers will appear here.'
                              : 'Check back later for new rewards.',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          const TextStyle(
                            color:
                            AppColors
                                .textGray,
                            fontSize:
                            11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ------------------------------------------------
            // REWARD LIST
            // ------------------------------------------------

            if (displayedItems
                .isNotEmpty)
              SliverPadding(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  16,
                  8,
                  16,
                  24,
                ),
                sliver:
                SliverList(
                  delegate:
                  SliverChildBuilderDelegate(
                        (
                        context,
                        index,
                        ) {
                      final item =
                      displayedItems[
                      index];

                      final bool
                      isHistory =
                          selectedTab ==
                              'History';

                      final String
                      category =
                          item['category']
                              ?.toString() ??
                              'Voucher';

                      return Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          bottom: 10,
                        ),
                        child:
                        _RewardCard(
                          item:
                          item,
                          imgUrl:
                          _getImageUrl(
                            item,
                          ),
                          category:
                          category,
                          isHistory:
                          isHistory,
                          isRedeeming:
                          _isRedeeming,
                          onRedeem:
                              () =>
                              _redeemVoucher(
                                item,
                              ),
                          onHistoryTap:
                          isHistory
                              ? () =>
                              _showHistoryVoucher(
                                item,
                              )
                              : null,
                        ),
                      );
                    },
                    childCount:
                    displayedItems
                        .length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =============================================================
// GIFT REDEMPTION ANIMATION
// =============================================================

class _GiftRedemptionAnimation
    extends StatefulWidget {
  final Map<String, dynamic> item;

  final Future<void>
  Function() onSuccess;

  const _GiftRedemptionAnimation({
    required this.item,
    required this.onSuccess,
  });

  @override
  State<
      _GiftRedemptionAnimation>
  createState() =>
      _GiftRedemptionAnimationState();
}

class _GiftRedemptionAnimationState
    extends State<
        _GiftRedemptionAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController
  _controller;

  bool _hasOpened = false;
  bool _hasClosed = false;

  // ===========================================================
  // INIT
  // ===========================================================

  @override
  void initState() {
    super.initState();

    _controller =
        AnimationController(
          vsync: this,
          duration:
          const Duration(
            milliseconds: 2300,
          ),
        );

    _controller.addListener(
          () {
        if (!mounted) return;

        // IMPORTANT:
        // Voucher reveal begins at 0.38.
        // Success sound therefore plays here.
        if (_controller.value >=
            0.38 &&
            !_hasOpened) {
          _hasOpened = true;

          HapticFeedback
              .heavyImpact();

          widget.onSuccess();
        }
      },
    );

    _controller.addStatusListener(
          (
          status,
          ) {
        if (status ==
            AnimationStatus
                .completed &&
            !_hasClosed) {
          _hasClosed = true;

          Future.delayed(
            const Duration(
              milliseconds: 350,
            ),
                () {
              if (mounted &&
                  Navigator.of(
                    context,
                  ).canPop()) {
                Navigator.of(
                  context,
                ).pop();
              }
            },
          );
        }
      },
    );

    _controller.forward();
  }

  // ===========================================================
  // DISPOSE
  // ===========================================================

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  // ===========================================================
  // PARTICLES
  // ===========================================================

  List<Widget> _buildParticles() {
    final double progress =
    ((_controller.value -
        0.32) /
        0.55)
        .clamp(
      0.0,
      1.0,
    );

    if (progress <= 0) {
      return [];
    }

    final List<Widget>
    particles = [];

    for (int i = 0;
    i < 22;
    i++) {
      final double angle =
          (i / 22) *
              math.pi *
              2;

      final double distance =
          25 +
              progress *
                  150;

      final double x =
          math.cos(angle) *
              distance;

      final double y =
          math.sin(angle) *
              distance;

      final double opacity =
      (1 - progress)
          .clamp(
        0.0,
        1.0,
      );

      final double rotation =
          progress *
              math.pi *
              3;

      particles.add(
        Positioned(
          left: 165 + x,
          top: 215 + y,
          child:
          Opacity(
            opacity: opacity,
            child:
            Transform.rotate(
              angle:
              rotation,
              child:
              Icon(
                i % 2 == 0
                    ? Icons
                    .star_rounded
                    : Icons
                    .auto_awesome,
                color: i % 3 == 0
                    ? AppColors
                    .xpOrange
                    : AppColors
                    .blueInfo,
                size: i % 3 == 0
                    ? 16
                    : 12,
              ),
            ),
          ),
        ),
      );
    }

    return particles;
  }

  // ===========================================================
  // BUILD
  // ===========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color:
      Colors.transparent,
      child: Center(
        child:
        AnimatedBuilder(
          animation:
          _controller,
          builder: (
              context,
              child,
              ) {
            final double value =
                _controller.value;

            // -------------------------------------------------
            // GIFT SHAKE
            // -------------------------------------------------

            double shake = 0;

            if (value >= 0.08 &&
                value <= 0.32) {
              final double progress =
              ((value - 0.08) /
                  0.24)
                  .clamp(
                0.0,
                1.0,
              );

              shake =
                  math.sin(
                    progress *
                        math.pi *
                        8,
                  ) *
                      9 *
                      (1 - progress);
            }

            // -------------------------------------------------
            // GIFT LID
            // -------------------------------------------------

            double lidY = 0;

            if (value >= 0.28) {
              final double progress =
              ((value - 0.28) /
                  0.22)
                  .clamp(
                0.0,
                1.0,
              );

              lidY =
                  -100 *
                      Curves
                          .easeOutBack
                          .transform(
                        progress,
                      );
            }

            // -------------------------------------------------
            // VOUCHER
            // -------------------------------------------------

            double voucherY =
            65;

            double voucherScale =
            0.15;

            double voucherOpacity =
            0;

            if (value >= 0.38) {
              final double progress =
              ((value - 0.38) /
                  0.30)
                  .clamp(
                0.0,
                1.0,
              );

              final double curved =
              Curves
                  .easeOutBack
                  .transform(
                progress,
              );

              voucherY =
                  70 -
                      curved *
                          170;

              voucherScale =
                  0.15 +
                      curved *
                          0.85;

              voucherOpacity =
                  progress.clamp(
                    0.0,
                    1.0,
                  );
            }

            // -------------------------------------------------
            // SUCCESS CHECK
            // -------------------------------------------------

            double checkScale =
            0;

            if (value >= 0.70) {
              final double progress =
              ((value - 0.70) /
                  0.18)
                  .clamp(
                0.0,
                1.0,
              );

              checkScale =
                  Curves
                      .elasticOut
                      .transform(
                    progress,
                  );
            }

            // -------------------------------------------------
            // SUCCESS TEXT
            // -------------------------------------------------

            double textOpacity =
            0;

            if (value >= 0.78) {
              textOpacity =
                  ((value - 0.78) /
                      0.15)
                      .clamp(
                    0.0,
                    1.0,
                  );
            }

            return SizedBox(
              width: 330,
              height: 480,
              child:
              Stack(
                clipBehavior:
                Clip.none,
                alignment:
                Alignment.center,
                children: [
                  // -------------------------------------------
                  // PARTICLES
                  // -------------------------------------------

                  ..._buildParticles(),

                  // -------------------------------------------
                  // VOUCHER
                  // -------------------------------------------

                  Positioned(
                    top:
                    75 +
                        voucherY,
                    child:
                    Opacity(
                      opacity:
                      voucherOpacity,
                      child:
                      Transform.scale(
                        scale:
                        voucherScale,
                        child:
                        Container(
                          width: 230,
                          height: 105,
                          padding:
                          const EdgeInsets
                              .all(
                            14,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            AppColors
                                .card,
                            borderRadius:
                            BorderRadius
                                .circular(
                              18,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors
                                    .black
                                    .withOpacity(
                                  0.30,
                                ),
                                blurRadius:
                                30,
                                spreadRadius:
                                5,
                              ),
                            ],
                          ),
                          child:
                          Row(
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration:
                                BoxDecoration(
                                  color:
                                  AppColors
                                      .blueInfoSoft,
                                  borderRadius:
                                  BorderRadius
                                      .circular(
                                    12,
                                  ),
                                ),
                                child:
                                const Icon(
                                  Icons
                                      .local_offer_rounded,
                                  color:
                                  AppColors
                                      .blueInfo,
                                  size: 34,
                                ),
                              ),
                              const SizedBox(
                                width: 12,
                              ),
                              Expanded(
                                child:
                                Column(
                                  mainAxisAlignment:
                                  MainAxisAlignment
                                      .center,
                                  crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                                  children: [
                                    Text(
                                      widget.item[
                                      'title']
                                          ?.toString() ??
                                          'Voucher',
                                      maxLines:
                                      2,
                                      overflow:
                                      TextOverflow
                                          .ellipsis,
                                      style:
                                      const TextStyle(
                                        fontSize:
                                        13,
                                        fontWeight:
                                        FontWeight
                                            .w800,
                                        color:
                                        AppColors
                                            .textDark,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    Text(
                                      '${widget.item['points'] ?? widget.item['points_required'] ?? 0} pts',
                                      style:
                                      const TextStyle(
                                        color:
                                        AppColors
                                            .xpOrange,
                                        fontSize:
                                        11,
                                        fontWeight:
                                        FontWeight
                                            .w700,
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
                  ),

                  // -------------------------------------------
                  // GIFT BOX
                  // -------------------------------------------

                  Positioned(
                    bottom: 85,
                    child:
                    Transform.translate(
                      offset:
                      Offset(
                        shake,
                        0,
                      ),
                      child:
                      SizedBox(
                        width: 190,
                        height: 190,
                        child:
                        Stack(
                          alignment:
                          Alignment
                              .bottomCenter,
                          children: [
                            // ---------------------------------
                            // BOX
                            // ---------------------------------

                            Positioned(
                              bottom: 0,
                              child:
                              Container(
                                width: 155,
                                height: 105,
                                decoration:
                                BoxDecoration(
                                  color:
                                  AppColors
                                      .blueInfo,
                                  borderRadius:
                                  const BorderRadius
                                      .vertical(
                                    bottom:
                                    Radius
                                        .circular(
                                      14,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors
                                          .black
                                          .withOpacity(
                                        0.30,
                                      ),
                                      blurRadius:
                                      20,
                                      offset:
                                      const Offset(
                                        0,
                                        10,
                                      ),
                                    ),
                                  ],
                                ),
                                child:
                                Stack(
                                  children: [
                                    Positioned(
                                      left: 63,
                                      top: 0,
                                      bottom: 0,
                                      child:
                                      Container(
                                        width: 28,
                                        color:
                                        AppColors
                                            .xpOrange,
                                      ),
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      top: 40,
                                      child:
                                      Container(
                                        height: 25,
                                        color:
                                        AppColors
                                            .xpOrange,
                                      ),
                                    ),
                                    const Center(
                                      child:
                                      Icon(
                                        Icons
                                            .card_giftcard_rounded,
                                        color:
                                        Colors.white,
                                        size: 48,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // ---------------------------------
                            // LID
                            // ---------------------------------

                            Positioned(
                              bottom: 98,
                              child:
                              Transform
                                  .translate(
                                offset:
                                Offset(
                                  0,
                                  lidY,
                                ),
                                child:
                                Container(
                                  width: 175,
                                  height: 40,
                                  decoration:
                                  BoxDecoration(
                                    color:
                                    AppColors
                                        .primaryDark,
                                    borderRadius:
                                    BorderRadius
                                        .circular(
                                      8,
                                    ),
                                  ),
                                  child:
                                  Stack(
                                    children: [
                                      Positioned(
                                        left: 73,
                                        top: 0,
                                        bottom: 0,
                                        child:
                                        Container(
                                          width: 28,
                                          color:
                                          AppColors
                                              .xpOrange,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // ---------------------------------
                            // BOW
                            // ---------------------------------

                            Positioned(
                              bottom:
                              130 +
                                  lidY,
                              child:
                              Row(
                                children: [
                                  Transform
                                      .rotate(
                                    angle:
                                    -0.45,
                                    child:
                                    Container(
                                      width: 42,
                                      height: 30,
                                      decoration:
                                      BoxDecoration(
                                        color:
                                        AppColors
                                            .xpOrange,
                                        borderRadius:
                                        BorderRadius
                                            .circular(
                                          20,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration:
                                    const BoxDecoration(
                                      color:
                                      AppColors
                                          .xpOrange,
                                      shape:
                                      BoxShape
                                          .circle,
                                    ),
                                  ),
                                  Transform
                                      .rotate(
                                    angle:
                                    0.45,
                                    child:
                                    Container(
                                      width: 42,
                                      height: 30,
                                      decoration:
                                      BoxDecoration(
                                        color:
                                        AppColors
                                            .xpOrange,
                                        borderRadius:
                                        BorderRadius
                                            .circular(
                                          20,
                                        ),
                                      ),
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

                  // -------------------------------------------
                  // SUCCESS CHECK
                  // -------------------------------------------

                  Positioned(
                    bottom: 28,
                    child:
                    Transform.scale(
                      scale:
                      checkScale,
                      child:
                      Container(
                        width: 64,
                        height: 64,
                        decoration:
                        const BoxDecoration(
                          color:
                          AppColors
                              .trailGreen,
                          shape:
                          BoxShape.circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .check_rounded,
                          color:
                          Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                  ),

                  // -------------------------------------------
                  // SUCCESS TEXT
                  // -------------------------------------------

                  Positioned(
                    bottom: 0,
                    left: 20,
                    right: 20,
                    child:
                    Opacity(
                      opacity:
                      textOpacity,
                      child:
                      const Text(
                        'Voucher Claimed!',
                        textAlign:
                        TextAlign
                            .center,
                        style:
                        TextStyle(
                          color:
                          Colors.white,
                          fontSize: 20,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// =============================================================
// CATEGORY CHIP
// =============================================================

class _CategoryChip
    extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return AnimatedContainer(
      duration:
      const Duration(
        milliseconds: 220,
      ),
      curve:
      Curves.easeOut,
      child:
      Material(
        color:
        Colors.transparent,
        child:
        InkWell(
          onTap: onTap,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          child:
          Container(
            padding:
            const EdgeInsets
                .symmetric(
              horizontal: 14,
              vertical: 9,
            ),
            decoration:
            BoxDecoration(
              color: selected
                  ? AppColors
                  .blueInfo
                  : AppColors.card,
              borderRadius:
              BorderRadius.circular(
                20,
              ),
              border:
              Border.all(
                color: selected
                    ? AppColors
                    .blueInfo
                    : AppColors
                    .cardBorder,
              ),
              boxShadow:
              selected
                  ? [
                BoxShadow(
                  color: AppColors
                      .blueInfo
                      .withOpacity(
                    0.18,
                  ),
                  blurRadius:
                  8,
                  offset:
                  const Offset(
                    0,
                    3,
                  ),
                ),
              ]
                  : null,
            ),
            child:
            Row(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? Colors.white
                      : AppColors
                      .textGray,
                ),
                const SizedBox(
                  width: 6,
                ),
                Text(
                  label,
                  style:
                  TextStyle(
                    color: selected
                        ? Colors.white
                        : AppColors
                        .textDark,
                    fontSize: 11,
                    fontWeight: selected
                        ? FontWeight
                        .w800
                        : FontWeight
                        .w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// REWARD CARD
// =============================================================

class _RewardCard
    extends StatelessWidget {
  final Map<String, dynamic> item;
  final String imgUrl;
  final String category;
  final bool isHistory;
  final bool isRedeeming;
  final VoidCallback onRedeem;
  final VoidCallback? onHistoryTap;

  const _RewardCard({
    required this.item,
    required this.imgUrl,
    required this.category,
    required this.isHistory,
    required this.isRedeeming,
    required this.onRedeem,
    this.onHistoryTap,
  });

  // ===========================================================
  // CATEGORY ICON
  // ===========================================================

  IconData _categoryIcon() {
    switch (category
        .trim()
        .toLowerCase()) {
      case 'food':
      case 'food & dining':
      case 'cafes':
        return Icons
            .restaurant_rounded;

      case 'attractions':
        return Icons
            .attractions_rounded;

      case 'shopping':
        return Icons
            .shopping_bag_rounded;

      case 'hotels & accommodation':
        return Icons.hotel_rounded;

      case 'transport':
        return Icons
            .directions_bus_rounded;

      case 'services':
        return Icons
            .miscellaneous_services_rounded;

      default:
        return Icons
            .local_offer_rounded;
    }
  }

  // ===========================================================
  // DATE
  // ===========================================================

  String _formatDate() {
    final dynamic raw =
    item['redeemed_at'];

    if (raw == null) {
      return 'Recently redeemed';
    }

    try {
      final DateTime date =
      DateTime.parse(
        raw.toString(),
      );

      final DateTime local =
      date.toLocal();

      return '${local.day.toString().padLeft(2, '0')}/'
          '${local.month.toString().padLeft(2, '0')}/'
          '${local.year}';
    } catch (_) {
      return 'Recently redeemed';
    }
  }

  // ===========================================================
  // BUILD
  // ===========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final int points =
    item['points_required'] is num
        ? (item['points_required']
    as num)
        .toInt()
        : item['points'] is num
        ? (item['points'] as num)
        .toInt()
        : 0;

    return Material(
      color:
      Colors.transparent,
      child:
      InkWell(
        onTap: isHistory
            ? onHistoryTap
            : null,
        borderRadius:
        BorderRadius.circular(
          16,
        ),
        child:
        Container(
          padding:
          const EdgeInsets.all(
            12,
          ),
          decoration:
          BoxDecoration(
            color:
            AppColors.card,
            borderRadius:
            BorderRadius.circular(
              16,
            ),
            border:
            Border.all(
              color:
              AppColors.cardBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black
                    .withOpacity(
                  0.05,
                ),
                blurRadius: 12,
                offset:
                const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child:
          Row(
            crossAxisAlignment:
            CrossAxisAlignment
                .center,
            children: [
              // ------------------------------------------------
              // IMAGE
              // ------------------------------------------------

              SizedBox(
                width: 58,
                height: 58,
                child:
                Container(
                  decoration:
                  BoxDecoration(
                    color: AppColors
                        .blueInfoSoft,
                    borderRadius:
                    BorderRadius
                        .circular(
                      12,
                    ),
                  ),
                  child:
                  ClipRRect(
                    borderRadius:
                    BorderRadius
                        .circular(
                      12,
                    ),
                    child: imgUrl
                        .isNotEmpty
                        ? Image.network(
                      imgUrl,
                      fit: BoxFit
                          .cover,
                      errorBuilder:
                          (
                          _,
                          error,
                          __,
                          ) {
                        return Icon(
                          _categoryIcon(),
                          color:
                          AppColors
                              .blueInfo,
                          size: 26,
                        );
                      },
                    )
                        : Icon(
                      _categoryIcon(),
                      color:
                      AppColors
                          .blueInfo,
                      size: 26,
                    ),
                  ),
                ),
              ),

              const SizedBox(
                width: 10,
              ),

              // ------------------------------------------------
              // DETAILS
              // ------------------------------------------------

              Expanded(
                child:
                Column(
                  mainAxisSize:
                  MainAxisSize
                      .min,
                  crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
                  children: [
                    Text(
                      item['title']
                          ?.toString() ??
                          'Voucher',
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        fontWeight:
                        FontWeight
                            .w700,
                        fontSize: 13,
                        color:
                        AppColors
                            .textDark,
                      ),
                    ),

                    Text(
                      'at ${item['provider']?.toString() ?? item['business_name']?.toString() ?? 'Local Partner'}',
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        AppColors
                            .textGray,
                        fontSize: 11,
                      ),
                    ),

                    // ------------------------------------------
                    // HISTORY DATE
                    // ------------------------------------------

                    if (isHistory)
                      Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          top: 3,
                        ),
                        child:
                        Row(
                          children: [
                            const Icon(
                              Icons
                                  .calendar_today_rounded,
                              size: 10,
                              color:
                              AppColors
                                  .textFaint,
                            ),
                            const SizedBox(
                              width: 4,
                            ),
                            Text(
                              _formatDate(),
                              style:
                              const TextStyle(
                                color:
                                AppColors
                                    .textGray,
                                fontSize:
                                9,
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(
                      height: 5,
                    ),

                    // ------------------------------------------
                    // POINTS + CATEGORY
                    // ------------------------------------------

                    Row(
                      children: [
                        Flexible(
                          child:
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal:
                              7,
                              vertical:
                              3,
                            ),
                            decoration:
                            BoxDecoration(
                              color: AppColors
                                  .xpOrangeSoft,
                              borderRadius:
                              BorderRadius
                                  .circular(
                                8,
                              ),
                            ),
                            child:
                            Text(
                              '$points pts',
                              maxLines:
                              1,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                              style:
                              const TextStyle(
                                color:
                                AppColors
                                    .xpOrange,
                                fontWeight:
                                FontWeight
                                    .w700,
                                fontSize:
                                10,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(
                          width: 5,
                        ),

                        Flexible(
                          child:
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal:
                              7,
                              vertical:
                              3,
                            ),
                            decoration:
                            BoxDecoration(
                              color: AppColors
                                  .blueInfoSoft,
                              borderRadius:
                              BorderRadius
                                  .circular(
                                8,
                              ),
                            ),
                            child:
                            Text(
                              // IMPORTANT:
                              // History shows Redeemed,
                              // not the original category.
                              isHistory
                                  ? 'Redeemed'
                                  : category,
                              maxLines:
                              1,
                              overflow:
                              TextOverflow
                                  .ellipsis,
                              style:
                              const TextStyle(
                                color:
                                AppColors
                                    .blueInfo,
                                fontWeight:
                                FontWeight
                                    .w600,
                                fontSize:
                                9,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width: 6,
              ),

              // ------------------------------------------------
              // RIGHT SIDE
              // ------------------------------------------------

              if (!isHistory)
                SizedBox(
                  width: 72,
                  child:
                  ElevatedButton(
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      AppColors
                          .blueInfo,
                      foregroundColor:
                      Colors.white,
                      disabledBackgroundColor:
                      AppColors
                          .blueInfo
                          .withOpacity(
                        0.5,
                      ),
                      disabledForegroundColor:
                      Colors.white70,
                      elevation: 0,
                      minimumSize:
                      const Size(
                        72,
                        40,
                      ),
                      padding:
                      EdgeInsets.zero,
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                      ),
                    ),
                    onPressed:
                    isRedeeming
                        ? null
                        : onRedeem,
                    child: isRedeeming
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child:
                      CircularProgressIndicator(
                        strokeWidth:
                        2,
                        color: Colors
                            .white,
                      ),
                    )
                        : const Text(
                      'Redeem',
                      maxLines:
                      1,
                      style:
                      TextStyle(
                        fontSize:
                        10,
                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),
                  ),
                )
              else
              // ----------------------------------------------
              // HISTORY ICON
              // ----------------------------------------------

                Container(
                  padding:
                  const EdgeInsets
                      .all(
                    8,
                  ),
                  decoration:
                  BoxDecoration(
                    color: AppColors
                        .trailGreenSoft,
                    borderRadius:
                    BorderRadius
                        .circular(
                      10,
                    ),
                  ),
                  child:
                  const Icon(
                    Icons
                        .history_rounded,
                    color: AppColors
                        .trailGreen,
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}