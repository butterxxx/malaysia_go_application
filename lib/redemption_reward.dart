import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'app_theme.dart';
import 'database/database_link.dart';
import 'storage_helper.dart';

class RewardRedemptionPage extends StatefulWidget {
  const RewardRedemptionPage({super.key});

  @override
  State<RewardRedemptionPage> createState() =>
      _RewardRedemptionPageState();
}

class _RewardRedemptionPageState extends State<RewardRedemptionPage>
    with TickerProviderStateMixin {
  final AppState state = AppState.instance;

  // =========================================================
  // REWARD PAGE COLOURS
  // =========================================================

  static const Color rewardBlue = AppColors.blueInfo;
  static const Color rewardBlueSoft = AppColors.blueInfoSoft;

  String selectedTab = 'All Rewards';

  bool _isLoading = true;
  bool _isRedeeming = false;

  List<Map<String, dynamic>> _vouchers = [];
  List<Map<String, dynamic>> _redemptionHistory = [];

  final TextEditingController _voucherCodeController =
  TextEditingController();

  final AudioPlayer _audioPlayer = AudioPlayer();

  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _loadData();
  }

  @override
  void dispose() {
    _voucherCodeController.dispose();
    _shakeController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  // =========================================================
  // ALREADY REDEEMED MESSAGE
  // =========================================================

  Future<void> _showAlreadyRedeemed() async {
    await _playErrorSound();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor: rewardBlue,
        duration: const Duration(seconds: 3),
        content: const Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: Colors.white,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'You have already redeemed this voucher.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CHECK WHETHER USER ALREADY REDEEMED THIS VOUCHER
  // =========================================================

  Future<bool> _hasAlreadyRedeemed(
      String userId,
      dynamic voucherId,
      ) async {
    try {
      final existingRedemption = await DatabaseLink.client
          .from('reward_redemptions')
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

      return existingRedemption != null;
    } catch (e) {
      debugPrint(
        'Failed to check previous redemption: $e',
      );

      // The database unique constraint remains
      // as the final protection.
      return false;
    }
  }

  // =========================================================
  // SOUND
  // =========================================================

  Future<void> _playSuccessSound() async {
    try {
      await _audioPlayer.stop();

      await _audioPlayer.play(
        AssetSource(
          'sound/success.mp3',
        ),
      );

      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint(
        'Success sound failed: $e',
      );
    }
  }

  Future<void> _playErrorSound() async {
    try {
      await _audioPlayer.stop();

      await _audioPlayer.play(
        AssetSource(
          'sound/fail.mp3',
        ),
      );

      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint(
        'Error sound failed: $e',
      );
    }
  }

  // =========================================================
  // RESTORE LOCAL POINTS
  //
  // This is used when the local points have already been
  // deducted but the Supabase redemption operation fails.
  // =========================================================

  void _restoreLocalPoints(int previousPoints) {
    state.setUserPoints(previousPoints);

    debugPrint(
      'Local points restored to $previousPoints.',
    );
  }

  // =========================================================
  // LOAD DATA
  // =========================================================

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    final currentUser =
        DatabaseLink.client.auth.currentUser;

    // =======================================================
    // LOAD USER XP
    // =======================================================

    try {
      if (currentUser != null) {
        final profileRes = await DatabaseLink.client
            .from('profiles')
            .select('xp')
            .eq(
          'id',
          currentUser.id,
        )
            .maybeSingle();

        if (profileRes != null &&
            profileRes['xp'] != null) {
          final int liveXp =
          (profileRes['xp'] as num).toInt();

          state.setUserPoints(liveXp);
        }
      }
    } catch (e) {
      debugPrint(
        'Failed to load user XP: $e',
      );
    }

    // =======================================================
    // LOAD CUSTOMER-VISIBLE VOUCHERS
    //
    // IMPORTANT:
    //
    // We intentionally DO NOT filter is_code_only in the
    // Supabase query.
    //
    // We first retrieve all active vouchers, then hide
    // code-only vouchers inside Flutter.
    //
    // This means:
    //
    // is_active = true
    // is_code_only = false
    //      -> shown in normal list
    //
    // is_active = true
    // is_code_only = true
    //      -> hidden from normal list
    //      -> still redeemable using voucher code
    // =======================================================

    List<Map<String, dynamic>> mappedVouchers = [];

    try {
      final vouchersResponse = await DatabaseLink.client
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
      List<Map<String, dynamic>>.from(
        vouchersResponse,
      );

      debugPrint(
        'Total active vouchers from Supabase: '
            '${allActiveVouchers.length}',
      );

      // -----------------------------------------------------
      // Hide code-only vouchers from normal customer list.
      // -----------------------------------------------------

      final customerVisibleVouchers =
      allActiveVouchers.where((voucher) {
        return voucher['is_code_only'] != true;
      }).toList();

      debugPrint(
        'Customer-visible vouchers: '
            '${customerVisibleVouchers.length}',
      );

      debugPrint(
        'Hidden code-only vouchers: '
            '${allActiveVouchers.length - customerVisibleVouchers.length}',
      );

      mappedVouchers =
          customerVisibleVouchers.map((v) {
            final int discount =
            v['discount_percent'] is num
                ? (v['discount_percent'] as num).toInt()
                : 10;

            final String builtUrl =
            StorageHelper.getVoucherUrl(
              v['image_url']?.toString() ?? '',
            );

            debugPrint(
              '=== VOUCHER ===',
            );

            debugPrint(
              'Title: ${v['title']}',
            );

            debugPrint(
              'Business: ${v['business_name']}',
            );

            debugPrint(
              'Category: ${v['category']}',
            );

            debugPrint(
              'Image: $builtUrl',
            );

            debugPrint(
              'Code: ${v['code']}',
            );

            debugPrint(
              'Code Only: ${v['is_code_only']}',
            );

            debugPrint(
              'Points: ${discount * 150}',
            );

            debugPrint(
              '================',
            );

            return {
              'id': v['id'],
              'type': 'voucher',
              'title':
              v['title']?.toString() ??
                  'Special Offer',
              'provider':
              v['business_name']?.toString() ??
                  'Local Merchant',
              'description':
              v['description']?.toString() ??
                  '',
              'category':
              v['category']?.toString() ??
                  'Vouchers',
              'discount_percent':
              discount,
              'points':
              discount * 150,
              'code':
              v['code']?.toString() ??
                  '',
              'expiry_date':
              v['expiry_date'],
              'image_url':
              builtUrl,
              'is_code_only':
              v['is_code_only'] ?? false,
            };
          }).toList();
    } catch (e) {
      debugPrint(
        'Voucher loading failed: $e',
      );
    }

    // =======================================================
    // LOAD REDEMPTION HISTORY
    // =======================================================

    List<Map<String, dynamic>> history = [];

    if (currentUser != null) {
      try {
        final historyResponse =
        await DatabaseLink.client
            .from('reward_redemptions')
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

        history =
            List<Map<String, dynamic>>.from(
              historyResponse,
            ).map((item) {
              final voucher =
              item['vouchers']
              is Map<String, dynamic>
                  ? item['vouchers']
              as Map<String, dynamic>
                  : <String, dynamic>{};

              final int discount =
              voucher['discount_percent']
              is num
                  ? (voucher[
              'discount_percent']
              as num)
                  .toInt()
                  : 10;

              return {
                'id': item['id'],
                'voucher_id': item['voucher_id'], // ADD THIS
                'type': 'voucher',
                'title':
                voucher['title']
                    ?.toString() ??
                    'Voucher Reward',
                'provider':
                voucher['business_name']
                    ?.toString() ??
                    'Local Partner',
                'description':
                voucher['description']
                    ?.toString() ??
                    '',
                'category':
                voucher['category']
                    ?.toString() ??
                    'Vouchers',
                'discount_percent':
                discount,
                'points':
                discount * 150,
                'code':
                voucher['code']
                    ?.toString() ??
                    'REDEEMED',
                'image_url':
                StorageHelper.getVoucherUrl(
                  voucher['image_url']
                      ?.toString() ??
                      '',
                ),
                'status':
                item['status']
                    ?.toString() ??
                    'redeemed',
                'redeemed_at':
                item['redeemed_at'],
              };
            }).toList();
      } catch (e) {
        debugPrint(
          'Redemption history loading failed: $e',
        );
      }
    }

    if (!mounted) return;

    setState(() {
      _vouchers = mappedVouchers;
      _redemptionHistory = history;
      _isLoading = false;
    });

    debugPrint(
      'Loaded ${_vouchers.length} customer-visible active vouchers.',
    );

    debugPrint(
      'Loaded ${_redemptionHistory.length} redemption records.',
    );
  }

  // =========================================================
  // INSUFFICIENT POINTS
  // =========================================================

  Future<void> _showInsufficientPoints(
      int pointsNeeded,
      ) async {
    await _playErrorSound();

    _shakeController.forward(
      from: 0,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor:
        AppColors.pinkStreak,
        duration:
        const Duration(seconds: 3),
        content: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Insufficient Points!\n'
                    'You need $pointsNeeded points '
                    'to redeem this voucher.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NORMAL REDEEM
  // =========================================================

  Future<void> _redeemReward(
      Map<String, dynamic> item,
      ) async {
    if (_isRedeeming) return;

    final int pointsNeeded =
    item['points'] is num
        ? (item['points'] as num).toInt()
        : 0;

    if (state.userPoints <
        pointsNeeded) {
      await _showInsufficientPoints(
        pointsNeeded,
      );
      return;
    }

    final currentUser =
        DatabaseLink.client.auth.currentUser;

    if (currentUser == null) {
      await _playErrorSound();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please log in before redeeming a voucher.',
          ),
        ),
      );

      return;
    }

    setState(() {
      _isRedeeming = true;
    });

    // Store the original balance before deduction.
    final int previousPoints =
        state.userPoints;

    bool pointsDeducted = false;

    try {
      // -----------------------------------------------------
      // CHECK DUPLICATE REDEMPTION FIRST
      // -----------------------------------------------------

      final alreadyRedeemed =
      await _hasAlreadyRedeemed(
        currentUser.id,
        item['id'],
      );

      if (alreadyRedeemed) {
        await _showAlreadyRedeemed();

        await _loadData();

        return;
      }

      // -----------------------------------------------------
      // DEDUCT POINTS LOCALLY
      // -----------------------------------------------------

      final success =
      state.redeemVoucher(
        pointsNeeded,
      );

      if (!success) {
        await _showInsufficientPoints(
          pointsNeeded,
        );

        return;
      }

      pointsDeducted = true;

      // -----------------------------------------------------
      // INSERT REDEMPTION
      // -----------------------------------------------------

      await DatabaseLink.client
          .from('reward_redemptions')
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

      // -----------------------------------------------------
      // UPDATE PROFILE XP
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

      // -----------------------------------------------------
      // SHOW SUCCESS ANIMATION
      // -----------------------------------------------------

      if (mounted) {
        await _showRedemptionAnimation(
          item,
        );
      }

      // -----------------------------------------------------
      // RELOAD DATA
      // -----------------------------------------------------

      await _loadData();

      // -----------------------------------------------------
      // SHOW CLAIM MODAL
      // -----------------------------------------------------

      if (mounted) {
        _showClaimModal(
          context,
          item,
        );
      }
    } catch (e) {
      debugPrint(
        'Normal voucher redemption failed: $e',
      );

      // -----------------------------------------------------
      // RESTORE LOCAL POINTS
      //
      // If points were deducted before the database
      // operation failed, restore them.
      // -----------------------------------------------------

      if (pointsDeducted) {
        _restoreLocalPoints(
          previousPoints,
        );
      }

      // -----------------------------------------------------
      // HANDLE DUPLICATE DATABASE CONSTRAINT
      // -----------------------------------------------------

      final errorText =
      e.toString();

      if (errorText.contains('23505') ||
          errorText.contains(
            'unique_user_voucher_redemption',
          )) {
        await _showAlreadyRedeemed();
      } else {
        await _playErrorSound();

        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(
            const SnackBar(
              content: Text(
                'Voucher redemption failed. '
                    'Your points have been restored.',
              ),
              backgroundColor:
              AppColors.pinkStreak,
            ),
          );
        }
      }

      await _loadData();
    } finally {
      if (mounted) {
        setState(() {
          _isRedeeming = false;
        });
      }
    }
  }

  // =========================================================
  // GIFT BOX ANIMATION
  // =========================================================

  Future<void> _showRedemptionAnimation(
      Map<String, dynamic> item,
      ) async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor:
      Colors.black.withOpacity(
        0.78,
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

  // =========================================================
  // VOUCHER CODE DIALOG
  // =========================================================

  void _showVoucherCodeDialog() {
    _voucherCodeController.clear();

    showDialog(
      context: context,
      builder: (dialogContext) {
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
          title: const Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                color: rewardBlue,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Enter Voucher Code',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize:
            MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the voucher code you received.',
                style: TextStyle(
                  fontSize: 12,
                  color:
                  AppColors.textGray,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller:
                _voucherCodeController,
                textCapitalization:
                TextCapitalization
                    .characters,
                decoration:
                InputDecoration(
                  hintText:
                  'e.g. MYGO2026',
                  hintStyle:
                  const TextStyle(
                    color:
                    AppColors.textFaint,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor:
                  AppColors.background,
                  prefixIcon:
                  const Icon(
                    Icons
                        .local_offer_outlined,
                    color:
                    rewardBlue,
                  ),
                  border:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    borderSide:
                    BorderSide.none,
                  ),
                  enabledBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    borderSide:
                    const BorderSide(
                      color:
                      AppColors.cardBorder,
                    ),
                  ),
                  focusedBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    borderSide:
                    const BorderSide(
                      color:
                      rewardBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actionsPadding:
          const EdgeInsets.fromLTRB(
            20,
            0,
            20,
            16,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                );
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color:
                  AppColors.textGray,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final code =
                _voucherCodeController
                    .text
                    .trim()
                    .toUpperCase();

                if (code.isEmpty) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please enter a voucher code.',
                      ),
                    ),
                  );

                  return;
                }

                Navigator.pop(
                  dialogContext,
                );

                _redeemVoucherByCode(
                  code,
                );
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                rewardBlue,
                foregroundColor:
                Colors.white,
                elevation: 0,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                ),
              ),
              child: const Text(
                'Redeem',
                style: TextStyle(
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // =========================================================
  // REDEEM BY CODE
  //
  // IMPORTANT:
  //
  // This query does NOT filter is_code_only.
  //
  // Therefore:
  //
  // normal vouchers
  //       +
  // code-only vouchers
  //
  // can both be redeemed using their code.
  // =========================================================

  Future<void> _redeemVoucherByCode(
      String code,
      ) async {
    if (_isRedeeming) return;

    final currentUser =
        DatabaseLink.client.auth.currentUser;

    if (currentUser == null) {
      await _playErrorSound();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Please log in before redeeming a voucher.',
          ),
        ),
      );

      return;
    }

    setState(() {
      _isRedeeming = true;
    });

    int? previousPoints;
    bool pointsDeducted = false;

    try {
      // -----------------------------------------------------
      // FIND VOUCHER BY CODE
      //
      // DO NOT ADD:
      //
      // .eq('is_code_only', false)
      //
      // because code-only vouchers must also be redeemable.
      // -----------------------------------------------------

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
        await _playErrorSound();

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            const SnackBar(
              content: Text(
                'Invalid or inactive voucher code.',
              ),
              backgroundColor:
              AppColors.pinkStreak,
            ),
          );
        }

        return;
      }

      // -----------------------------------------------------
      // CHECK DUPLICATE REDEMPTION FIRST
      // -----------------------------------------------------

      final alreadyRedeemed =
      await _hasAlreadyRedeemed(
        currentUser.id,
        voucher['id'],
      );

      if (alreadyRedeemed) {
        await _showAlreadyRedeemed();

        await _loadData();

        return;
      }

      // -----------------------------------------------------
      // CALCULATE REQUIRED POINTS
      // -----------------------------------------------------

      final int discount =
      voucher['discount_percent'] is num
          ? (voucher[
      'discount_percent']
      as num)
          .toInt()
          : 10;

      final int pointsNeeded =
          discount * 150;

      // -----------------------------------------------------
      // CHECK POINTS
      // -----------------------------------------------------

      if (state.userPoints <
          pointsNeeded) {
        await _showInsufficientPoints(
          pointsNeeded,
        );

        return;
      }

      // Store the original balance before deduction.
      previousPoints =
          state.userPoints;

      // -----------------------------------------------------
      // DEDUCT POINTS
      // -----------------------------------------------------

      final success =
      state.redeemVoucher(
        pointsNeeded,
      );

      if (!success) {
        await _showInsufficientPoints(
          pointsNeeded,
        );

        return;
      }

      pointsDeducted = true;

      // -----------------------------------------------------
      // INSERT REDEMPTION
      // -----------------------------------------------------

      await DatabaseLink.client
          .from('reward_redemptions')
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
      // UPDATE PROFILE XP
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

      // -----------------------------------------------------
      // BUILD REDEEMED ITEM
      // -----------------------------------------------------

      final item = {
        'id':
        voucher['id'],
        'type':
        'voucher',
        'title':
        voucher['title']
            ?.toString() ??
            'Special Offer',
        'provider':
        voucher['business_name']
            ?.toString() ??
            'Local Merchant',
        'description':
        voucher['description']
            ?.toString() ??
            '',
        'category':
        voucher['category']
            ?.toString() ??
            'Vouchers',
        'discount_percent':
        discount,
        'points':
        pointsNeeded,
        'code':
        voucher['code']
            ?.toString() ??
            code,
        'expiry_date':
        voucher['expiry_date'],
        'image_url':
        StorageHelper.getVoucherUrl(
          voucher['image_url']
              ?.toString() ??
              '',
        ),
        'is_code_only':
        voucher['is_code_only'] ??
            false,
      };

      // -----------------------------------------------------
      // SUCCESS ANIMATION
      // -----------------------------------------------------

      if (mounted) {
        await _showRedemptionAnimation(
          item,
        );
      }

      // -----------------------------------------------------
      // RELOAD
      // -----------------------------------------------------

      await _loadData();

      // -----------------------------------------------------
      // SHOW CLAIM MODAL
      // -----------------------------------------------------

      if (mounted) {
        _showClaimModal(
          context,
          item,
        );
      }
    } catch (e) {
      debugPrint(
        'Voucher code redemption failed: $e',
      );

      // -----------------------------------------------------
      // RESTORE LOCAL POINTS
      // -----------------------------------------------------

      if (pointsDeducted &&
          previousPoints != null) {
        _restoreLocalPoints(
          previousPoints!,
        );
      }

      // -----------------------------------------------------
      // DUPLICATE DATABASE CONSTRAINT
      // -----------------------------------------------------

      final errorText =
      e.toString();

      if (errorText.contains('23505') ||
          errorText.contains(
            'unique_user_voucher_redemption',
          )) {
        await _showAlreadyRedeemed();
      } else {
        await _playErrorSound();

        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(
            const SnackBar(
              content: Text(
                'Voucher redemption failed. '
                    'Your points have been restored.',
              ),
              backgroundColor:
              AppColors.pinkStreak,
            ),
          );
        }
      }

      await _loadData();
    } finally {
      if (mounted) {
        setState(() {
          _isRedeeming = false;
        });
      }
    }
  }

  // =========================================================
  // DISPLAY ITEMS
  // =========================================================
  List<Map<String, dynamic>> _getDisplayedItems() {
    // =========================================================
    // HISTORY TAB
    // =========================================================

    if (selectedTab == 'History') {
      return List<Map<String, dynamic>>.from(
        _redemptionHistory,
      );
    }

    // =========================================================
    // NORMAL REWARD LIST
    // =========================================================

    List<Map<String, dynamic>> items =
    List<Map<String, dynamic>>.from(
      _vouchers,
    );

    // =========================================================
    // GET VOUCHER IDS ALREADY REDEEMED BY THIS USER
    // =========================================================

    final Set<String> redeemedVoucherIds =
    _redemptionHistory
        .map(
          (history) =>
          history['voucher_id']?.toString(),
    )
        .where(
          (id) =>
      id != null &&
          id.isNotEmpty,
    )
        .cast<String>()
        .toSet();

    debugPrint(
      'Already redeemed voucher IDs: $redeemedVoucherIds',
    );

    // =========================================================
    // REMOVE ALREADY REDEEMED VOUCHERS
    // =========================================================

    items = items.where((voucher) {
      final String? voucherId =
      voucher['id']?.toString();

      if (voucherId == null ||
          voucherId.isEmpty) {
        return true;
      }

      final bool alreadyRedeemed =
      redeemedVoucherIds.contains(
        voucherId,
      );

      if (alreadyRedeemed) {
        debugPrint(
          'Hiding already redeemed voucher: '
              '$voucherId - ${voucher['title']}',
        );
      }

      return !alreadyRedeemed;
    }).toList();

    // =========================================================
    // CATEGORY FILTER
    // =========================================================

    if (selectedTab != 'All Rewards') {
      items = items.where((item) {
        final String category =
            item['category']
                ?.toString()
                .toLowerCase() ??
                '';

        return category ==
            selectedTab.toLowerCase();
      }).toList();
    }

    return items;
  }
  // =========================================================
  // CATEGORY ICON
  // =========================================================

  IconData _getCategoryIcon(
      String category,
      ) {
    switch (category) {
      case 'Food':
        return Icons.restaurant_rounded;

      case 'Attractions':
        return Icons.attractions_rounded;

      case 'Shopping':
        return Icons.shopping_bag_rounded;

      case 'History':
        return Icons.history_rounded;

      case 'Vouchers':
        return Icons.confirmation_number_rounded;

      default:
        return Icons.grid_view_rounded;
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final displayedItems =
        _getDisplayedItems();

        return Scaffold(
          backgroundColor:
          AppColors.background,

          // ===================================================
          // APP BAR
          // ===================================================

          appBar: buildAppHeader(
            'Redeem Rewards',
            trailing: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius:
                BorderRadius.circular(
                  12,
                ),
                onTap: () {
                  setState(() {
                    selectedTab =
                    'History';
                  });
                },
                child: Container(
                  padding:
                  const EdgeInsets.all(
                    9,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    selectedTab ==
                        'History'
                        ? rewardBlueSoft
                        : AppColors.card,
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    border:
                    Border.all(
                      color:
                      selectedTab ==
                          'History'
                          ? rewardBlue
                          : AppColors
                          .cardBorder,
                    ),
                  ),
                  child: Icon(
                    Icons.history_rounded,
                    size: 20,
                    color:
                    selectedTab ==
                        'History'
                        ? rewardBlue
                        : AppColors
                        .textDark,
                  ),
                ),
              ),
            ),
          ),

          body: Column(
            children: [
              // =================================================
              // BALANCE
              // =================================================

              AnimatedBuilder(
                animation:
                _shakeController,
                builder: (
                    context,
                    child,
                    ) {
                  final value =
                      math.sin(
                        _shakeController
                            .value *
                            math.pi *
                            8,
                      ) *
                          5 *
                          (1 -
                              _shakeController
                                  .value);

                  return Transform.translate(
                    offset: Offset(
                      value,
                      0,
                    ),
                    child: child,
                  );
                },
                child: Container(
                  margin:
                  const EdgeInsets.fromLTRB(
                    20,
                    4,
                    20,
                    0,
                  ),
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
                      20,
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
                        blurRadius:
                        16,
                        offset:
                        const Offset(
                          0,
                          6,
                        ),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          const Text(
                            'Your Balance',
                            style:
                            TextStyle(
                              color:
                              AppColors
                                  .textGray,
                              fontSize:
                              12,
                            ),
                          ),
                          const SizedBox(
                            height: 4,
                          ),
                          Text(
                            '${state.userPoints} Points',
                            style:
                            const TextStyle(
                              color:
                              AppColors
                                  .textDark,
                              fontSize:
                              24,
                              fontWeight:
                              FontWeight
                                  .w800,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding:
                        const EdgeInsets
                            .all(
                          12,
                        ),
                        decoration:
                        const BoxDecoration(
                          color:
                          rewardBlueSoft,
                          shape:
                          BoxShape.circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .card_giftcard_rounded,
                          color:
                          rewardBlue,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(
                height: 16,
              ),

              // =================================================
              // CATEGORY TABS
              // =================================================

              SingleChildScrollView(
                scrollDirection:
                Axis.horizontal,
                padding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 20,
                ),
                child: Row(
                  children: [
                    'All Rewards',
                    'Vouchers',
                    'Food',
                    'Attractions',
                    'Shopping',
                  ].map((tab) {
                    final selected =
                        selectedTab ==
                            tab;

                    return Padding(
                      padding:
                      const EdgeInsets
                          .only(
                        right: 8,
                      ),
                      child:
                      _CategoryChip(
                        label:
                        tab,
                        icon:
                        _getCategoryIcon(
                          tab,
                        ),
                        selected:
                        selected,
                        onTap: () {
                          setState(() {
                            selectedTab =
                                tab;
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // HISTORY HEADER
              // =================================================

              if (selectedTab ==
                  'History')
                Padding(
                  padding:
                  const EdgeInsets
                      .fromLTRB(
                    20,
                    0,
                    20,
                    4,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding:
                        const EdgeInsets
                            .all(
                          8,
                        ),
                        decoration:
                        BoxDecoration(
                          color:
                          rewardBlueSoft,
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
                          color:
                          rewardBlue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(
                        width: 10,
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
                        '${_redemptionHistory.length} records',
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

              // =================================================
              // VOUCHER CODE
              // =================================================

              if (selectedTab !=
                  'History')
                Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 20,
                  ),
                  child: Container(
                    padding:
                    const EdgeInsets
                        .all(
                      14,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      AppColors.card,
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
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withOpacity(
                            0.04,
                          ),
                          blurRadius:
                          10,
                          offset:
                          const Offset(
                            0,
                            4,
                          ),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding:
                          const EdgeInsets
                              .all(
                            10,
                          ),
                          decoration:
                          BoxDecoration(
                            color:
                            rewardBlueSoft,
                            borderRadius:
                            BorderRadius
                                .circular(
                              10,
                            ),
                          ),
                          child:
                          const Icon(
                            Icons
                                .confirmation_number_outlined,
                            color:
                            rewardBlue,
                            size: 22,
                          ),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                            children: [
                              Text(
                                'Have a voucher code?',
                                style:
                                TextStyle(
                                  fontSize:
                                  13,
                                  fontWeight:
                                  FontWeight
                                      .w700,
                                  color:
                                  AppColors
                                      .textDark,
                                ),
                              ),
                              SizedBox(
                                height: 2,
                              ),
                              Text(
                                'Enter your code to redeem a voucher',
                                style:
                                TextStyle(
                                  fontSize:
                                  10,
                                  color:
                                  AppColors
                                      .textGray,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(
                          width: 6,
                        ),
                        SizedBox(
                          width: 82,
                          height: 38,
                          child:
                          ElevatedButton(
                            onPressed:
                            _isRedeeming
                                ? null
                                : _showVoucherCodeDialog,
                            style:
                            ElevatedButton
                                .styleFrom(
                              backgroundColor:
                              rewardBlue,
                              foregroundColor:
                              Colors.white,
                              disabledBackgroundColor:
                              rewardBlue
                                  .withOpacity(
                                0.5,
                              ),
                              elevation: 0,
                              padding:
                              EdgeInsets
                                  .zero,
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  10,
                                ),
                              ),
                            ),
                            child:
                            const Text(
                              'Enter Code',
                              textAlign:
                              TextAlign
                                  .center,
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
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(
                height: 12,
              ),

              // =================================================
              // REWARD LIST
              // =================================================

              Expanded(
                child: _isLoading
                    ? const Center(
                  child:
                  CircularProgressIndicator(
                    color:
                    rewardBlue,
                  ),
                )
                    : displayedItems
                    .isEmpty
                    ? Center(
                  child: Column(
                    mainAxisSize:
                    MainAxisSize
                        .min,
                    children: [
                      Container(
                        padding:
                        const EdgeInsets
                            .all(
                          18,
                        ),
                        decoration:
                        const BoxDecoration(
                          color:
                          rewardBlueSoft,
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
                              : _getCategoryIcon(
                            selectedTab,
                          ),
                          color:
                          rewardBlue,
                          size:
                          32,
                        ),
                      ),
                      const SizedBox(
                        height: 12,
                      ),
                      Text(
                        selectedTab ==
                            'History'
                            ? 'No redeemed rewards yet.'
                            : 'No rewards available.',
                        style:
                        const TextStyle(
                          color:
                          AppColors
                              .textGray,
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                      if (selectedTab !=
                          'History' &&
                          _vouchers
                              .isEmpty)
                        const Padding(
                          padding:
                          EdgeInsets
                              .only(
                            top: 6,
                          ),
                          child:
                          Text(
                            'Please check that your vouchers are active.',
                            style:
                            TextStyle(
                              color:
                              AppColors
                                  .textFaint,
                              fontSize:
                              10,
                            ),
                          ),
                        ),
                    ],
                  ),
                )
                    : RefreshIndicator(
                  color:
                  rewardBlue,
                  onRefresh:
                  _loadData,
                  child:
                  ListView.builder(
                    padding:
                    const EdgeInsets
                        .fromLTRB(
                      20,
                      0,
                      20,
                      20,
                    ),
                    itemCount:
                    displayedItems
                        .length,
                    itemBuilder:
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
                      imgUrl =
                          item['image_url']
                              ?.toString() ??
                              '';

                      final String
                      category =
                          item['category']
                              ?.toString() ??
                              'Vouchers';

                      return Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          bottom: 12,
                        ),
                        child:
                        _RewardCard(
                          item:
                          item,
                          imgUrl:
                          imgUrl,
                          category:
                          category,
                          isHistory:
                          isHistory,
                          isRedeeming:
                          _isRedeeming,
                          onRedeem:
                              () =>
                              _redeemReward(
                                item,
                              ),
                          onHistoryTap:
                          isHistory
                              ? () =>
                              _showClaimModal(
                                context,
                                item,
                              )
                              : null,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================
  // CLAIM MODAL
  // =========================================================

  void _showClaimModal(
      BuildContext context,
      Map<String, dynamic> item,
      ) {
    final String imageUrl =
        item['image_url']?.toString() ??
            '';

    final String code =
        item['code']?.toString() ??
            'REDEEMED';

    final String title =
        item['title']?.toString() ??
            'Voucher';

    final String provider =
        item['provider']?.toString() ??
            'Local Partner';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor:
      Colors.transparent,
      shape:
      const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (_) {
        return Container(
          decoration:
          const BoxDecoration(
            color:
            AppColors.card,
            borderRadius:
            BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          child: Padding(
            padding:
            const EdgeInsets.all(24),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                TweenAnimationBuilder<
                    double>(
                  tween: Tween(
                    begin: 0,
                    end: 1,
                  ),
                  duration:
                  const Duration(
                    milliseconds: 600,
                  ),
                  curve:
                  Curves.elasticOut,
                  builder: (
                      context,
                      scale,
                      child,
                      ) {
                    return Transform.scale(
                      scale: scale,
                      child: child,
                    );
                  },
                  child: Container(
                    padding:
                    const EdgeInsets.all(
                      12,
                    ),
                    decoration:
                    const BoxDecoration(
                      color:
                      AppColors
                          .trailGreenSoft,
                      shape:
                      BoxShape.circle,
                    ),
                    child:
                    const Icon(
                      Icons
                          .check_circle_rounded,
                      color:
                      AppColors
                          .trailGreen,
                      size: 40,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 12,
                ),
                const Text(
                  'Voucher Claimed!',
                  style:
                  TextStyle(
                    fontSize: 18,
                    fontWeight:
                    FontWeight.w800,
                    color:
                    AppColors
                        .textDark,
                  ),
                ),
                const SizedBox(
                  height: 4,
                ),
                Text(
                  '$title ($provider)',
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color:
                    AppColors
                        .textGray,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(
                  height: 16,
                ),
                Container(
                  padding:
                  const EdgeInsets.all(
                    16,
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
                      AppColors
                          .cardBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      if (imageUrl
                          .isNotEmpty)
                        ClipRRect(
                          borderRadius:
                          BorderRadius
                              .circular(
                            12,
                          ),
                          child:
                          Image.network(
                            imageUrl,
                            height: 160,
                            width:
                            double.infinity,
                            fit:
                            BoxFit.cover,
                            errorBuilder:
                                (
                                _,
                                error,
                                __,
                                ) {
                              return Container(
                                height: 160,
                                width:
                                double.infinity,
                                decoration:
                                BoxDecoration(
                                  color:
                                  rewardBlueSoft,
                                  borderRadius:
                                  BorderRadius
                                      .circular(
                                    12,
                                  ),
                                ),
                                child:
                                const Icon(
                                  Icons
                                      .confirmation_number_rounded,
                                  color:
                                  rewardBlue,
                                  size:
                                  48,
                                ),
                              );
                            },
                          ),
                        ),
                      if (imageUrl
                          .isNotEmpty)
                        const SizedBox(
                          height: 16,
                        ),
                      SizedBox(
                        width: 140,
                        height: 140,
                        child:
                        CustomPaint(
                          painter:
                          QrCodePainter(
                            code:
                            code,
                            color:
                            rewardBlue,
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 12,
                      ),
                      const Text(
                        'Present QR to cashier or use code:',
                        textAlign:
                        TextAlign.center,
                        style:
                        TextStyle(
                          fontSize: 10,
                          color:
                          AppColors
                              .textGray,
                        ),
                      ),
                      const SizedBox(
                        height: 6,
                      ),
                      Container(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal:
                          16,
                          vertical: 8,
                        ),
                        decoration:
                        BoxDecoration(
                          color:
                          rewardBlueSoft,
                          borderRadius:
                          BorderRadius
                              .circular(
                            8,
                          ),
                        ),
                        child:
                        SelectableText(
                          code,
                          textAlign:
                          TextAlign.center,
                          style:
                          const TextStyle(
                            fontSize:
                            18,
                            fontWeight:
                            FontWeight
                                .w800,
                            color:
                            rewardBlue,
                            letterSpacing:
                            2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 20,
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
                      rewardBlue,
                      foregroundColor:
                      Colors.white,
                      padding:
                      const EdgeInsets
                          .symmetric(
                        vertical: 12,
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
                    onPressed: () =>
                        Navigator.pop(
                          context,
                        ),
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
                SizedBox(
                  height:
                  MediaQuery.of(
                    context,
                  ).padding.bottom,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================
// GIFT REDEMPTION ANIMATION
// =============================================================

class _GiftRedemptionAnimation
    extends StatefulWidget {
  final Map<String, dynamic> item;

  final Future<void> Function()
  onSuccess;

  const _GiftRedemptionAnimation({
    required this.item,
    required this.onSuccess,
  });

  @override
  State<_GiftRedemptionAnimation>
  createState() =>
      _GiftRedemptionAnimationState();
}

class _GiftRedemptionAnimationState
    extends State<_GiftRedemptionAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController
  _controller;

  bool _hasOpened = false;
  bool _hasClosed = false;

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

    _controller.addListener(() {
      if (!mounted) return;

      if (_controller.value >=
          0.30 &&
          !_hasOpened) {
        _hasOpened = true;

        HapticFeedback
            .heavyImpact();

        widget.onSuccess();
      }
    });

    _controller.addStatusListener(
          (status) {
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // =========================================================
  // PARTICLES
  // =========================================================

  List<Widget> _buildParticles() {
    final double progress =
    ((_controller.value - 0.32) /
        0.55)
        .clamp(
      0.0,
      1.0,
    );

    if (progress <= 0) {
      return [];
    }

    final List<Widget> particles =
    [];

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
      (1 - progress).clamp(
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
          child: Opacity(
            opacity: opacity,
            child:
            Transform.rotate(
              angle: rotation,
              child: Icon(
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

  // =========================================================
  // BUILD
  // =========================================================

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

            double lidY = 0;

            if (value >= 0.28) {
              final double progress =
              ((value - 0.28) /
                  0.22)
                  .clamp(
                0.0,
                1.0,
              );

              lidY = -100 *
                  Curves
                      .easeOutBack
                      .transform(
                    progress,
                  );
            }

            double voucherY = 65;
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
              child: Stack(
                clipBehavior:
                Clip.none,
                alignment:
                Alignment.center,
                children: [
                  ..._buildParticles(),

                  // =================================================
                  // VOUCHER
                  // =================================================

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
                          width:
                          230,
                          height:
                          105,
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
                          child: Row(
                            children: [
                              Container(
                                width:
                                68,
                                height:
                                68,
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
                                  size:
                                  34,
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
                                      widget
                                          .item[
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
                                      '${widget.item['points']} pts',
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

                  // =================================================
                  // GIFT BOX
                  // =================================================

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
                        child: Stack(
                          alignment:
                          Alignment
                              .bottomCenter,
                          children: [
                            Positioned(
                              bottom: 0,
                              child:
                              Container(
                                width:
                                155,
                                height:
                                105,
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
                                      left:
                                      63,
                                      top:
                                      0,
                                      bottom:
                                      0,
                                      child:
                                      Container(
                                        width:
                                        28,
                                        color:
                                        AppColors
                                            .xpOrange,
                                      ),
                                    ),
                                    Positioned(
                                      left:
                                      0,
                                      right:
                                      0,
                                      top:
                                      40,
                                      child:
                                      Container(
                                        height:
                                        25,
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
                                        Colors
                                            .white,
                                        size:
                                        48,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              bottom:
                              98,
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
                                  width:
                                  175,
                                  height:
                                  40,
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
                                        left:
                                        73,
                                        top:
                                        0,
                                        bottom:
                                        0,
                                        child:
                                        Container(
                                          width:
                                          28,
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
                                      width:
                                      42,
                                      height:
                                      30,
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
                                    width:
                                    22,
                                    height:
                                    22,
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
                                      width:
                                      42,
                                      height:
                                      30,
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

                  // =================================================
                  // SUCCESS CHECK
                  // =================================================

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
                          Icons.check_rounded,
                          color:
                          Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                  ),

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
                        TextAlign.center,
                        style:
                        TextStyle(
                          color:
                          Colors.white,
                          fontSize:
                          20,
                          fontWeight:
                          FontWeight
                              .w800,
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
      child: Material(
        color:
        Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          child: Container(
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
              boxShadow: selected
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
            child: Row(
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
                    fontWeight:
                    selected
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

  IconData _categoryIcon() {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant_rounded;

      case 'attractions':
        return Icons.attractions_rounded;

      case 'shopping':
        return Icons.shopping_bag_rounded;

      default:
        return Icons.local_offer_rounded;
    }
  }

  String _formatDate() {
    final raw =
    item['redeemed_at'];

    if (raw == null) {
      return 'Recently redeemed';
    }

    try {
      final date =
      DateTime.parse(
        raw.toString(),
      );

      final local =
      date.toLocal();

      return '${local.day.toString().padLeft(2, '0')}/'
          '${local.month.toString().padLeft(2, '0')}/'
          '${local.year}';
    } catch (_) {
      return 'Recently redeemed';
    }
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color:
      Colors.transparent,
      child: InkWell(
        onTap: isHistory
            ? onHistoryTap
            : null,
        borderRadius:
        BorderRadius.circular(
          16,
        ),
        child: Container(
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
                blurRadius:
                12,
                offset:
                const Offset(
                  0,
                  4,
                ),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment
                .center,
            children: [
              // =================================================
              // IMAGE
              // =================================================

              SizedBox(
                width: 58,
                height: 58,
                child: Container(
                  decoration:
                  BoxDecoration(
                    color:
                    AppColors
                        .blueInfo,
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
                      fit:
                      BoxFit.cover,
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
                          size:
                          26,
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

              // =================================================
              // DETAILS
              // =================================================

              Expanded(
                child: Column(
                  mainAxisSize:
                  MainAxisSize.min,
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
                        FontWeight.w700,
                        fontSize:
                        13,
                        color:
                        AppColors
                            .textDark,
                      ),
                    ),
                    Text(
                      'at ${item['provider']?.toString() ?? 'Local Partner'}',
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        AppColors
                            .textGray,
                        fontSize:
                        11,
                      ),
                    ),
                    if (isHistory)
                      Padding(
                        padding:
                        const EdgeInsets
                            .only(
                          top: 3,
                        ),
                        child: Row(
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
                              '${item['points']} pts',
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
                              category,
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

              // =================================================
              // RIGHT SIDE
              // =================================================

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
                        color:
                        Colors.white,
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

// =============================================================
// QR CODE MATRIX PAINTER
// =============================================================

class QrCodePainter
    extends CustomPainter {
  final String code;
  final Color color;

  QrCodePainter({
    required this.code,
    required this.color,
  });

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final paint = Paint()
      ..color = color
      ..style =
          PaintingStyle.fill;

    final double tileSize =
        size.width / 15;

    _drawFinderPattern(
      canvas,
      paint,
      const Offset(
        0,
        0,
      ),
      tileSize * 5,
    );

    _drawFinderPattern(
      canvas,
      paint,
      Offset(
        size.width -
            tileSize * 5,
        0,
      ),
      tileSize * 5,
    );

    _drawFinderPattern(
      canvas,
      paint,
      Offset(
        0,
        size.height -
            tileSize * 5,
      ),
      tileSize * 5,
    );

    final bytes =
    code.isEmpty
        ? [0]
        : code.codeUnits;

    for (int r = 0;
    r < 15;
    r++) {
      for (int c = 0;
      c < 15;
      c++) {
        if ((r < 5 &&
            c < 5) ||
            (r < 5 &&
                c >= 10) ||
            (r >= 10 &&
                c < 5)) {
          continue;
        }

        final int hashVal =
            r * 15 +
                c +
                bytes[
                r %
                    bytes.length] +
                bytes[
                c %
                    bytes.length];

        if (hashVal % 2 ==
            0) {
          canvas.drawRect(
            Rect.fromLTWH(
              c * tileSize,
              r * tileSize,
              tileSize * 0.9,
              tileSize * 0.9,
            ),
            paint,
          );
        }
      }
    }
  }

  void _drawFinderPattern(
      Canvas canvas,
      Paint paint,
      Offset offset,
      double size,
      ) {
    canvas.drawRect(
      Rect.fromLTWH(
        offset.dx,
        offset.dy,
        size,
        size,
      ),
      paint,
    );

    final whitePaint = Paint()
      ..color =
          Colors.white;

    final double innerMargin =
        size * 0.2;

    canvas.drawRect(
      Rect.fromLTWH(
        offset.dx +
            innerMargin,
        offset.dy +
            innerMargin,
        size -
            innerMargin * 2,
        size -
            innerMargin * 2,
      ),
      whitePaint,
    );

    final double centerMargin =
        size * 0.35;

    canvas.drawRect(
      Rect.fromLTWH(
        offset.dx +
            centerMargin,
        offset.dy +
            centerMargin,
        size -
            centerMargin * 2,
        size -
            centerMargin * 2,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter
      oldDelegate,
      ) {
    return false;
  }
}