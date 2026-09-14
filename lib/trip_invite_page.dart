import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../services/trip_collaboration_service.dart';

class TripInvitePage extends StatefulWidget {
  final String tripId;
  final String destination;

  const TripInvitePage({
    super.key,
    required this.tripId,
    required this.destination,
  });

  @override
  State<TripInvitePage> createState() => _TripInvitePageState();
}

class _TripInvitePageState extends State<TripInvitePage> {
  static const Color navy = Color(0xFF07195B);
  static const Color blue = Color(0xFF1478F2);
  static const Color green = Color(0xFF34B85E);
  static const Color textGrey = Color(0xFF74809D);
  static const Color border = Color(0xFFE4EAF3);

  final TripCollaborationService service =
  TripCollaborationService();

  final TextEditingController searchController =
  TextEditingController();

  bool loading = true;
  bool inviting = false;

  String? error;
  String inviteCode = '';
  String query = '';

  // 0 = Invite Code, 1 = QR Code
  int selectedShareMethod = 0;

  bool savingQr = false;
  bool sharingQr = false;

  final GlobalKey qrBoundaryKey =
  GlobalKey();

  List<TripInviteFriend> friends = [];

  final Set<String> selectedFriendIds =
  <String>{};

  @override
  void initState() {
    super.initState();

    searchController.addListener(() {
      setState(() {
        query =
            searchController.text
                .trim()
                .toLowerCase();
      });
    });

    _load();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final codeRow =
      await service.getOrCreateInviteCode(
        widget.tripId,
      );

      final friendRows =
      await service.loadFriendsForTrip(
        widget.tripId,
      );

      if (!mounted) return;

      setState(() {
        inviteCode =
            codeRow['invite_code']
                ?.toString() ??
                '';

        friends = friendRows;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  List<TripInviteFriend> get filteredFriends {
    if (query.isEmpty) {
      return friends;
    }

    return friends.where((friend) {
      final haystack =
      '${friend.displayName} ${friend.username}'
          .toLowerCase();

      return haystack.contains(query);
    }).toList();
  }

  // ============================================================
  // COPY / INVITE
  // ============================================================

  Future<void> _copyCode() async {
    if (inviteCode.isEmpty) return;

    await Clipboard.setData(
      ClipboardData(
        text: inviteCode,
      ),
    );

    if (!mounted) return;

    _message('Invite code copied.');
  }

  Future<void> _shareInviteCode() async {
    if (inviteCode.isEmpty) {
      return;
    }

    final String message =
        'Join my ${widget.destination} trip on Malaysia Go! '
        'Invite code: $inviteCode';

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          title: 'Malaysia Go Trip Invitation',
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _message(
        'Unable to share invite code: $e',
      );
    }
  }

  Future<Uint8List?> _captureQrImage() async {
    if (inviteCode.isEmpty) {
      return null;
    }

    try {
      final boundary =
      qrBoundaryKey.currentContext
          ?.findRenderObject()
      as RenderRepaintBoundary?;

      if (boundary == null) {
        return null;
      }

      final ui.Image image =
      await boundary.toImage(
        pixelRatio: 3,
      );

      final byteData =
      await image.toByteData(
        format:
        ui.ImageByteFormat.png,
      );

      image.dispose();

      return byteData
          ?.buffer
          .asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveQrToGallery() async {
    if (inviteCode.isEmpty ||
        savingQr) {
      return;
    }

    setState(() {
      savingQr = true;
    });

    try {
      final Uint8List? bytes =
      await _captureQrImage();

      if (bytes == null) {
        throw Exception(
          'Unable to generate QR image.',
        );
      }

      final result =
      await ImageGallerySaverPlus
          .saveImage(
        bytes,
        quality: 100,
        name:
        'malaysia_go_trip_${widget.tripId}_$inviteCode',
      );

      if (!mounted) return;

      final bool success =
          result is Map &&
              result['isSuccess'] ==
                  true;

      if (success) {
        _message(
          'QR code saved to gallery.',
        );
      } else {
        _message(
          'Unable to save QR code to gallery.',
        );
      }
    } catch (e) {
      if (!mounted) return;

      _message(
        'Unable to save QR code: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          savingQr = false;
        });
      }
    }
  }

  Future<void> _shareQrImage() async {
    if (inviteCode.isEmpty ||
        sharingQr) {
      return;
    }

    setState(() {
      sharingQr = true;
    });

    try {
      final Uint8List? bytes =
      await _captureQrImage();

      if (bytes == null) {
        throw Exception(
          'Unable to generate QR image.',
        );
      }

      final directory =
      await getTemporaryDirectory();

      final file =
      File(
        '${directory.path}/malaysia_go_trip_$inviteCode.png',
      );

      await file.writeAsBytes(
        bytes,
        flush: true,
      );

      await SharePlus.instance.share(
        ShareParams(
          text:
          'Join my ${widget.destination} trip on Malaysia Go! '
              'Scan this QR code or use invite code $inviteCode.',
          title:
          'Malaysia Go Trip Invitation',
          files: [
            XFile(
              file.path,
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _message(
        'Unable to share QR code: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          sharingQr = false;
        });
      }
    }
  }

  Future<void> _inviteSelected() async {
    if (selectedFriendIds.isEmpty ||
        inviting) {
      return;
    }

    setState(() {
      inviting = true;
    });

    try {
      await service.inviteFriends(
        tripId: widget.tripId,
        friendUserIds:
        selectedFriendIds,
      );

      if (!mounted) return;

      _message(
        '${selectedFriendIds.length} friend(s) invited.',
      );

      selectedFriendIds.clear();

      final updatedFriends =
      await service.loadFriendsForTrip(
        widget.tripId,
      );

      if (!mounted) return;

      setState(() {
        friends = updatedFriends;
      });
    } catch (e) {
      if (!mounted) return;

      _message(
        'Unable to invite friends: $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          inviting = false;
        });
      }
    }
  }

  void _toggleFriend(
      TripInviteFriend friend,
      ) {
    if (friend.isJoined ||
        friend.isPending) {
      return;
    }

    setState(() {
      if (selectedFriendIds
          .contains(friend.userId)) {
        selectedFriendIds
            .remove(friend.userId);
      } else {
        selectedFriendIds
            .add(friend.userId);
      }
    });
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(text),
      ),
    );
  }

  // ============================================================
  // PAGE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      const Color(0xFFFBFCFF),

      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,

        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),

        title: const Text(
          'Invite Friends',
          style: TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),

      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics:
          const BouncingScrollPhysics(),

          padding:
          const EdgeInsets.fromLTRB(
            18,
            10,
            18,
            32,
          ),

          children: [
            // ====================================================
            // HERO IMAGE
            // ====================================================

            _buildHero(),

            const SizedBox(height: 12),

            // ====================================================
            // INVITE CODE
            // ====================================================

            _buildInviteCodeCard(),

            const SizedBox(height: 24),

            // ====================================================
            // FRIENDS HEADER
            // ====================================================

            _buildFriendsHeader(),

            const SizedBox(height: 12),

            _buildSearchField(),

            const SizedBox(height: 12),

            // ====================================================
            // FRIENDS CONTENT
            // ====================================================

            if (loading)
              const Padding(
                padding:
                EdgeInsets.all(34),
                child: Center(
                  child:
                  CircularProgressIndicator(),
                ),
              )
            else if (error != null)
              _buildErrorCard()
            else
              _buildFriendsCard(),

            if (!loading &&
                error == null &&
                selectedFriendIds
                    .isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildInviteSelectedButton(),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HERO
  // ============================================================

  Widget _buildHero() {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: double.infinity,
            height: 205,
            child: Image.asset(
              'assets/images/invite_tiger.png',
              width: double.infinity,
              height: 205,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.25),
              errorBuilder: (
                  context,
                  error,
                  stackTrace,
                  ) {
                return Container(
                  alignment: Alignment.center,
                  color: const Color(0xFFF4F8FF),
                  child: const Icon(
                    Icons.group_rounded,
                    size: 50,
                    color: Color(0xFFB7C6E3),
                  ),
                );
              },
            ),
          ),
        ),

        const SizedBox(height: 12),

        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
          ),
          child: Text(
            'Plan your ${widget.destination} trip together ✨',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: navy,
              fontSize: 19,
              height: 1.16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),

        const SizedBox(height: 6),

        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 24,
          ),
          child: Text(
            'Invite friends to plan, edit, and enjoy the trip together.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textGrey,
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // INVITE CODE CARD
  // ============================================================

  Widget _buildInviteCodeCard() {
    return Container(
      padding:
      const EdgeInsets.all(
        17,
      ),
      decoration:
      BoxDecoration(
        color:
        Colors.white,
        borderRadius:
        BorderRadius.circular(
          22,
        ),
        border:
        Border.all(
          color: border,
        ),
        boxShadow: [
          BoxShadow(
            color:
            navy.withOpacity(
              .035,
            ),
            blurRadius: 14,
            offset:
            const Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child:
      Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons
                    .share_rounded,
                color: blue,
              ),
              SizedBox(
                width: 8,
              ),
              Text(
                'Share Trip Invitation',
                style:
                TextStyle(
                  color: navy,
                  fontSize: 16,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 13,
          ),

          const Text(
            'Let your friends join using an invite code or QR code.',
            style:
            TextStyle(
              color: textGrey,
              fontSize: 11.2,
              height: 1.35,
            ),
          ),

          const SizedBox(
            height: 15,
          ),

          // =====================================================
          // CODE / QR TABS
          // =====================================================

          Container(
            height: 44,
            padding:
            const EdgeInsets.all(
              4,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(
                0xFFF1F5FB,
              ),
              borderRadius:
              BorderRadius.circular(
                14,
              ),
            ),
            child:
            Row(
              children: [
                Expanded(
                  child:
                  _buildShareMethodTab(
                    index: 0,
                    icon:
                    Icons
                        .confirmation_number_outlined,
                    label:
                    'Invite Code',
                  ),
                ),

                const SizedBox(
                  width: 4,
                ),

                Expanded(
                  child:
                  _buildShareMethodTab(
                    index: 1,
                    icon:
                    Icons
                        .qr_code_2_rounded,
                    label:
                    'QR Code',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 15,
          ),

          AnimatedSwitcher(
            duration:
            const Duration(
              milliseconds: 200,
            ),
            child:
            selectedShareMethod == 0
                ? _buildInviteCodeContent()
                : _buildQrShareContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildShareMethodTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected =
        selectedShareMethod ==
            index;

    return InkWell(
      onTap:
      loading
          ? null
          : () {
        if (selectedShareMethod ==
            index) {
          return;
        }

        setState(() {
          selectedShareMethod =
              index;
        });
      },
      borderRadius:
      BorderRadius.circular(
        11,
      ),
      child:
      AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 170,
        ),
        alignment:
        Alignment.center,
        decoration:
        BoxDecoration(
          color:
          selected
              ? Colors.white
              : Colors.transparent,
          borderRadius:
          BorderRadius.circular(
            11,
          ),
          boxShadow:
          selected
              ? [
            BoxShadow(
              color:
              navy.withOpacity(
                .055,
              ),
              blurRadius: 7,
              offset:
              const Offset(
                0,
                2,
              ),
            ),
          ]
              : const [],
        ),
        child:
        Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color:
              selected
                  ? blue
                  : textGrey,
            ),
            const SizedBox(
              width: 6,
            ),
            Text(
              label,
              style:
              TextStyle(
                color:
                selected
                    ? navy
                    : textGrey,
                fontSize: 11.2,
                fontWeight:
                selected
                    ? FontWeight.w900
                    : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInviteCodeContent() {
    return Column(
      key:
      const ValueKey(
        'invite-code-content',
      ),
      children: [
        Container(
          width:
          double.infinity,
          padding:
          const EdgeInsets.symmetric(
            vertical: 16,
          ),
          decoration:
          BoxDecoration(
            gradient:
            const LinearGradient(
              colors: [
                Color(
                  0xFFF4F7FF,
                ),
                Color(
                  0xFFF8FBFF,
                ),
              ],
            ),
            borderRadius:
            BorderRadius.circular(
              16,
            ),
          ),
          child:
          Text(
            inviteCode.isEmpty
                ? '------'
                : inviteCode,
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              color: navy,
              fontSize: 28,
              letterSpacing: 6,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ),

        const SizedBox(
          height: 13,
        ),

        Row(
          children: [
            Expanded(
              child:
              OutlinedButton.icon(
                onPressed:
                inviteCode.isEmpty
                    ? null
                    : _copyCode,
                icon:
                const Icon(
                  Icons.copy_rounded,
                  size: 18,
                ),
                label:
                const Text(
                  'Copy Code',
                ),
                style:
                OutlinedButton.styleFrom(
                  foregroundColor:
                  navy,
                  side:
                  const BorderSide(
                    color: navy,
                    width: 1,
                  ),
                  minimumSize:
                  const Size.fromHeight(
                    48,
                  ),
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                  textStyle:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ),

            const SizedBox(
              width: 10,
            ),

            Expanded(
              child:
              ElevatedButton.icon(
                onPressed:
                inviteCode.isEmpty
                    ? null
                    : _shareInviteCode,
                icon:
                const Icon(
                  Icons
                      .ios_share_rounded,
                  size: 18,
                ),
                label:
                const Text(
                  'Share Code',
                ),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  blue,
                  foregroundColor:
                  Colors.white,
                  elevation: 0,
                  minimumSize:
                  const Size.fromHeight(
                    48,
                  ),
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                  textStyle:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQrShareContent() {
    return Column(
      key:
      const ValueKey(
        'qr-share-content',
      ),
      children: [
        RepaintBoundary(
          key:
          qrBoundaryKey,
          child:
          Container(
            width:
            double.infinity,
            padding:
            const EdgeInsets.fromLTRB(
              20,
              22,
              20,
              18,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              borderRadius:
              BorderRadius.circular(
                20,
              ),
              border:
              Border.all(
                color:
                const Color(
                  0xFFE4EAF3,
                ),
              ),
            ),
            child:
            Column(
              children: [
                Container(
                  padding:
                  const EdgeInsets.all(
                    13,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    Colors.white,
                    borderRadius:
                    BorderRadius.circular(
                      18,
                    ),
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFFDDE6F6,
                      ),
                    ),
                  ),
                  child:
                  inviteCode.isEmpty
                      ? const SizedBox(
                    width: 190,
                    height: 190,
                    child:
                    Center(
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2.2,
                      ),
                    ),
                  )
                      : QrImageView(
                    data:
                    inviteCode,
                    version:
                    QrVersions.auto,
                    size: 190,
                    gapless: true,
                    backgroundColor:
                    Colors.white,
                  ),
                ),

                const SizedBox(
                  height: 14,
                ),

                Text(
                  'Malaysia Go Trip Invitation',
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  'Join the ${widget.destination} trip',
                  textAlign:
                  TextAlign.center,
                  maxLines: 2,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    color: textGrey,
                    fontSize: 10.8,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFF2F6FF,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                  child:
                  Text(
                    inviteCode.isEmpty
                        ? '------'
                        : inviteCode,
                    style:
                    const TextStyle(
                      color: blue,
                      fontSize: 13,
                      letterSpacing: 2.5,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                const Text(
                  'Scan this QR code in Malaysia Go to join the trip.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    color:
                    Color(
                      0xFF8A95AA,
                    ),
                    fontSize: 9.6,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(
          height: 13,
        ),

        Row(
          children: [
            Expanded(
              child:
              OutlinedButton.icon(
                onPressed:
                inviteCode.isEmpty ||
                    savingQr
                    ? null
                    : _saveQrToGallery,
                icon:
                savingQr
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color: navy,
                  ),
                )
                    : const Icon(
                  Icons
                      .download_rounded,
                  size: 18,
                ),
                label:
                Text(
                  savingQr
                      ? 'Saving...'
                      : 'Save QR',
                ),
                style:
                OutlinedButton.styleFrom(
                  foregroundColor:
                  navy,
                  side:
                  const BorderSide(
                    color: navy,
                    width: 1,
                  ),
                  minimumSize:
                  const Size.fromHeight(
                    48,
                  ),
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                  textStyle:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ),
            ),

            const SizedBox(
              width: 10,
            ),

            Expanded(
              child:
              ElevatedButton.icon(
                onPressed:
                inviteCode.isEmpty ||
                    sharingQr
                    ? null
                    : _shareQrImage,
                icon:
                sharingQr
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color:
                    Colors.white,
                  ),
                )
                    : const Icon(
                  Icons
                      .ios_share_rounded,
                  size: 18,
                ),
                label:
                Text(
                  sharingQr
                      ? 'Sharing...'
                      : 'Share QR',
                ),
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  blue,
                  foregroundColor:
                  Colors.white,
                  elevation: 0,
                  minimumSize:
                  const Size.fromHeight(
                    48,
                  ),
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(
                      20,
                    ),
                  ),
                  textStyle:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // FRIENDS HEADER
  // ============================================================

  Widget _buildFriendsHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Friends in Malaysia Go',
            style: TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight:
              FontWeight.w900,
            ),
          ),
        ),

        Text(
          '${friends.length} friend'
              '${friends.length == 1 ? '' : 's'}',
          style: const TextStyle(
            color: textGrey,
            fontSize: 11,
            fontWeight:
            FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Widget _buildSearchField() {
    return TextField(
      controller:
      searchController,
      decoration: InputDecoration(
        hintText:
        'Search friends',
        hintStyle:
        const TextStyle(
          color: textGrey,
        ),
        prefixIcon:
        const Icon(
          Icons.search_rounded,
          color: textGrey,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
        const EdgeInsets.symmetric(
          vertical: 14,
        ),
        border:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          borderSide:
          const BorderSide(
            color: border,
          ),
        ),
        enabledBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          borderSide:
          const BorderSide(
            color: border,
          ),
        ),
        focusedBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          borderSide:
          const BorderSide(
            color: blue,
            width: 1.2,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // FRIENDS CARD
  // ============================================================

  Widget _buildFriendsCard() {
    final data =
        filteredFriends;

    if (friends.isEmpty) {
      return Container(
        padding:
        const EdgeInsets.all(
          24,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(
            20,
          ),
          border:
          Border.all(
            color: border,
          ),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.group_outlined,
              size: 42,
              color:
              Color(0xFFAAB6CC),
            ),

            SizedBox(height: 10),

            Text(
              'No in-app friends yet',
              style: TextStyle(
                color: navy,
                fontSize: 14,
                fontWeight:
                FontWeight.w800,
              ),
            ),

            SizedBox(height: 5),

            Text(
              'You can still share the invite code or QR code above.',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                color: textGrey,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    if (data.isEmpty) {
      return const Padding(
        padding:
        EdgeInsets.all(20),
        child: Center(
          child: Text(
            'No matching friends.',
            style: TextStyle(
              color: textGrey,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(
          20,
        ),
        border:
        Border.all(
          color: border,
        ),
      ),
      child: Column(
        children:
        List.generate(
          data.length,
              (index) {
            final friend =
            data[index];

            return Column(
              children: [
                _buildFriendTile(
                  friend,
                ),

                if (index !=
                    data.length - 1)
                  const Divider(
                    height: 1,
                    indent: 72,
                    color:
                    Color(
                      0xFFF0F3F7,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFriendTile(
      TripInviteFriend friend,
      ) {
    final bool selected =
    selectedFriendIds
        .contains(
      friend.userId,
    );

    return InkWell(
      onTap: () =>
          _toggleFriend(friend),
      child: Padding(
        padding:
        const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        child: Row(
          children: [
            _buildAvatar(friend),

            const SizedBox(width: 11),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
                  Text(
                    friend.displayName,
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      color: navy,
                      fontSize: 14,
                      fontWeight:
                      FontWeight
                          .w800,
                    ),
                  ),

                  if (friend.username
                      .isNotEmpty) ...[
                    const SizedBox(
                      height: 2,
                    ),
                    Text(
                      '@${friend.username}',
                      maxLines: 1,
                      overflow:
                      TextOverflow
                          .ellipsis,
                      style:
                      const TextStyle(
                        color:
                        textGrey,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 8),

            if (friend.isJoined)
              _buildStatusChip(
                'Joined',
                green,
                const Color(
                  0xFFE9F8EC,
                ),
              )
            else if (friend.isPending)
              _buildStatusChip(
                'Invited',
                const Color(
                  0xFFFFA000,
                ),
                const Color(
                  0xFFFFF5D9,
                ),
              )
            else
              Checkbox(
                value: selected,
                activeColor: blue,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    5,
                  ),
                ),
                onChanged: (_) {
                  _toggleFriend(friend);
                },
              ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // AVATAR
  // ============================================================

  Widget _buildAvatar(
      TripInviteFriend friend,
      ) {
    if (friend.avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 23,
        backgroundColor:
        const Color(
          0xFFEAF2FF,
        ),
        backgroundImage:
        NetworkImage(
          friend.avatarUrl,
        ),
      );
    }

    final String letter =
    friend.displayName
        .trim()
        .isNotEmpty
        ? friend.displayName
        .trim()[0]
        .toUpperCase()
        : '?';

    return CircleAvatar(
      radius: 23,
      backgroundColor:
      const Color(
        0xFFEAF2FF,
      ),
      child: Text(
        letter,
        style:
        const TextStyle(
          color: blue,
          fontWeight:
          FontWeight.w900,
        ),
      ),
    );
  }

  // ============================================================
  // STATUS CHIP
  // ============================================================

  Widget _buildStatusChip(
      String label,
      Color foreground,
      Color background,
      ) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration:
      BoxDecoration(
        color: background,
        borderRadius:
        BorderRadius.circular(
          14,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight:
          FontWeight.w800,
        ),
      ),
    );
  }

  // ============================================================
  // INVITE SELECTED
  // ============================================================

  Widget _buildInviteSelectedButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child:
      ElevatedButton.icon(
        onPressed:
        inviting
            ? null
            : _inviteSelected,

        icon: inviting
            ? const SizedBox(
          width: 18,
          height: 18,
          child:
          CircularProgressIndicator(
            strokeWidth: 2,
            color:
            Colors.white,
          ),
        )
            : const Icon(
          Icons.group_add_rounded,
        ),

        label: Text(
          inviting
              ? 'Inviting...'
              : 'Invite Selected '
              '(${selectedFriendIds.length})',
        ),

        style:
        ElevatedButton.styleFrom(
          backgroundColor: blue,
          foregroundColor:
          Colors.white,
          elevation: 0,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              24,
            ),
          ),
          textStyle:
          const TextStyle(
            fontSize: 15,
            fontWeight:
            FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildErrorCard() {
    return Container(
      padding:
      const EdgeInsets.all(
        18,
      ),
      decoration: BoxDecoration(
        color:
        const Color(
          0xFFFFF3F3,
        ),
        borderRadius:
        BorderRadius.circular(
          18,
        ),
      ),
      child: Column(
        children: [
          Text(
            error ??
                'Unable to load friends.',
            textAlign:
            TextAlign.center,
            style:
            const TextStyle(
              color:
              Colors.redAccent,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 8),

          TextButton(
            onPressed: _load,
            child:
            const Text(
              'Try Again',
            ),
          ),
        ],
      ),
    );
  }
}
